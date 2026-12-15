"""Full-color studio illustration -> segmented Paint-by-Number reveal pipeline.

Takes a full-color 3:4 editorial illustration (with dark ink outlines and rich
painterly shading inside regions) and produces:
  - lineart.png: crisp variable-weight anti-aliased ink overlay
  - id_map.png: 16-bit RG-encoded region IDs (0 = ink, 1..N = paintable regions)
  - art_color.webp: ink-inpainted full-color shaded master artwork
  - thumb.webp: full-color 3:4 gallery thumbnail
  - meta.json + seeds.json: true CIELAB-clustered palette (14..28 colors) and region metadata
"""

from __future__ import annotations

import hashlib
import json
import math
from dataclasses import dataclass
from pathlib import Path
from typing import Any

import cv2
import numpy as np
from PIL import Image

from .segmenter import encode_id_map_rgba

INK_RGB = np.array([34, 28, 24], dtype=np.uint8)  # Warm dark espresso #221C18


@dataclass
class IllustratedCanvasConfig:
    canvas_id: str
    title: str
    subtitle: str
    pack_id: str
    category: str = "Botanical"
    difficulty: str = "Relaxing"
    target_width: int = 1200
    target_height: int = 1600
    target_colors: int = 20
    min_region_area: int = 320
    min_inscribed_radius: float = 7.0
    max_regions: int = 200
    min_palette_delta_e: float = 14.0
    ink_l_thresh: int = 135
    ink_adaptive_c: int = 11


def _rgb_to_hex(rgb: np.ndarray) -> str:
    r, g, b = [int(np.clip(round(float(v)), 0, 255)) for v in rgb]
    return f"#{r:02X}{g:02X}{b:02X}"


def _resize_portrait_cover(img_rgb: np.ndarray, target_w: int, target_h: int) -> np.ndarray:
    """Center-crop and resize RGB image to exact (target_h, target_w) with Lanczos."""
    h, w = img_rgb.shape[:2]
    target_aspect = target_w / float(target_h)
    src_aspect = w / float(h)
    if src_aspect > target_aspect:
        new_w = int(round(h * target_aspect))
        x0 = (w - new_w) // 2
        cropped = img_rgb[:, x0 : x0 + new_w]
    else:
        new_h = int(round(w / target_aspect))
        y0 = (h - new_h) // 2
        cropped = img_rgb[y0 : y0 + new_h, :]
    pil = Image.fromarray(cropped, mode="RGB").resize(
        (target_w, target_h), Image.Resampling.LANCZOS
    )
    return np.array(pil, dtype=np.uint8)


def extract_ink_and_art(
    rgb: np.ndarray,
    ink_l_thresh: int = 88,
    ink_adaptive_c: int = 15,
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Extract crisp variable-weight ink mask, anti-aliased lineart RGBA, and inpainted art RGB.

    Returns:
      - ink_barrier: bool (H, W) sealed ink mask for connected-component segmentation
      - lineart_rgba: uint8 (H, W, 4) anti-aliased dark-espresso lineart
      - art_color: uint8 (H, W, 3) ink-inpainted master artwork (zero dark fringing)
    """
    lab = cv2.cvtColor(rgb, cv2.COLOR_RGB2LAB)
    l_ch = lab[:, :, 0]  # 0..255
    hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV)
    s_ch = hsv[:, :, 1]

    # Adaptive local darkness catches thin variable-weight strokes even in shaded areas.
    # Avoid eating wide solid dark fills (like a midnight sky) by eroding dark interiors out.
    local_dark = (
        cv2.adaptiveThreshold(
            l_ch,
            255,
            cv2.ADAPTIVE_THRESH_GAUSSIAN_C,
            cv2.THRESH_BINARY_INV,
            21,
            ink_adaptive_c,
        )
        > 0
    )
    very_dark = (l_ch < 56).astype(np.uint8)
    # Any 9x9 solid interior of dark pixels is a dark painted fill (e.g. night sky), not an ink line
    dark_interior = cv2.erode(very_dark, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9))) > 0
    dark_strokes = (very_dark > 0) & (~dark_interior)
    dark_low_sat = (l_ch < ink_l_thresh) & (s_ch < 175)
    raw_ink = dark_strokes | (local_dark & dark_low_sat)

    # Remove isolated 1-4px dust speckles while preserving delicate thin ink strokes
    num_l, cc_l, stats_l, _ = cv2.connectedComponentsWithStats(
        raw_ink.astype(np.uint8), connectivity=8
    )
    clean_ink = np.zeros_like(raw_ink, dtype=bool)
    for idx in range(1, num_l):
        if int(stats_l[idx, cv2.CC_STAT_AREA]) >= 6:
            clean_ink[cc_l == idx] = True

    # Build soft anti-aliased alpha for visual lineart (delicate, hand-inked look)
    ink_soft = np.clip((float(ink_l_thresh + 18) - l_ch.astype(np.float32)) / 62.0, 0.0, 1.0)
    near_ink = cv2.dilate(clean_ink.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    alpha_f = np.where(clean_ink, np.maximum(ink_soft, 0.85), np.where(near_ink, ink_soft * 0.65, 0.0))
    alpha_f = cv2.GaussianBlur(alpha_f.astype(np.float32), (3, 3), 0.65)
    alpha_u8 = np.clip(np.round(alpha_f * 255.0), 0, 255).astype(np.uint8)

    h, w = rgb.shape[:2]
    lineart_rgba = np.zeros((h, w, 4), dtype=np.uint8)
    lineart_rgba[:, :, 0] = INK_RGB[0]
    lineart_rgba[:, :, 1] = INK_RGB[1]
    lineart_rgba[:, :, 2] = INK_RGB[2]
    lineart_rgba[:, :, 3] = alpha_u8

    # Inpaint ink out of master color art so shaded fills have zero dark halo under AA ink
    inpaint_mask = cv2.dilate(clean_ink.astype(np.uint8), np.ones((3, 3), np.uint8)) * 255
    bgr = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)
    inpainted_bgr = cv2.inpaint(bgr, inpaint_mask, inpaintRadius=3, flags=cv2.INPAINT_TELEA)
    art_color = cv2.cvtColor(inpainted_bgr, cv2.COLOR_BGR2RGB)

    # Slightly seal 1px hairline gaps in the segmentation barrier (without bloating visual ink)
    seal_kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3))
    ink_barrier = cv2.morphologyEx(clean_ink.astype(np.uint8), cv2.MORPH_CLOSE, seal_kernel) > 0

    return ink_barrier, lineart_rgba, art_color


def _subdivide_large_multitone_regions(
    id_map: np.ndarray,
    art_lab: np.ndarray,
    min_area: int,
) -> np.ndarray:
    """Split huge multi-color open regions (e.g. unlined sky/foliage/background) along tonal contours."""
    h, w = id_map.shape
    total_px = h * w
    out = id_map.copy()
    next_id = int(out.max()) + 1

    unique_ids, counts = np.unique(out, return_counts=True)
    for rid, cnt in zip(unique_ids, counts):
        if rid == 0 or cnt < int(total_px * 0.035):
            continue
        mask = out == rid
        pix_lab = art_lab[mask].astype(np.float32)
        std_lab = float(np.linalg.norm(np.std(pix_lab, axis=0)))
        if std_lab < 16.0:
            continue

        # Choose 2..4 tonal sub-clusters based on area and variance
        k = 2 if cnt < int(total_px * 0.08) else 3
        if std_lab > 28.0 and cnt > int(total_px * 0.12):
            k = 4

        # Subsample for fast K-Means
        step = max(1, pix_lab.shape[0] // 8000)
        sample = pix_lab[::step]
        criteria = (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 20, 1.0)
        _, _, centers = cv2.kmeans(
            sample, k, None, criteria, 3, cv2.KMEANS_PP_CENTERS
        )
        # Assign every pixel in mask to nearest center
        dists = np.sum((pix_lab[:, None, :] - centers[None, :, :]) ** 2, axis=2)
        labels = np.argmin(dists, axis=1)

        sub_img = np.zeros((h, w), dtype=np.uint8)
        sub_img[mask] = (labels + 1).astype(np.uint8)
        # Smooth noisy tonal boundaries with a 5x5 median filter inside mask
        sub_smooth = cv2.medianBlur(sub_img, 5)
        sub_smooth[~mask] = 0

        for c_idx in range(1, k + 1):
            cmask = (sub_smooth == c_idx) & mask
            if int(cmask.sum()) < min_area:
                continue
            n_cc, cc_map, stats, _ = cv2.connectedComponentsWithStats(
                cmask.astype(np.uint8), connectivity=4
            )
            for j in range(1, n_cc):
                if int(stats[j, cv2.CC_STAT_AREA]) >= min_area:
                    out[cc_map == j] = next_id
                    next_id += 1

    return out


def _absorb_small_regions_by_color(
    id_map: np.ndarray,
    art_lab: np.ndarray,
    min_area: int,
    min_inscribed_r: float,
    max_regions: int,
) -> np.ndarray:
    """Merge tiny/sliver regions into their most Lab-similar adjacent valid region (NEVER black ink)."""
    out = id_map.copy()
    unique_ids, counts = np.unique(out, return_counts=True)
    region_areas = {int(r): int(c) for r, c in zip(unique_ids, counts) if int(r) > 0}
    if not region_areas:
        return out

    # Compute Lab mean and inscribed radius for each region
    region_lab: dict[int, np.ndarray] = {}
    small_ids: list[int] = []

    # Fast bounding boxes via find_objects-like approach using cv2.connectedComponentsWithStats isn't needed;
    # compute per-region stats cleanly
    for rid, area in region_areas.items():
        ys, xs = np.where(out == rid)
        region_lab[rid] = np.mean(art_lab[ys, xs].astype(np.float32), axis=0)
        if area < min_area:
            small_ids.append(rid)
            continue
        y0, y1 = int(ys.min()), int(ys.max()) + 1
        x0, x1 = int(xs.min()), int(xs.max()) + 1
        crop = (out[y0:y1, x0:x1] == rid).astype(np.uint8)
        pad = cv2.copyMakeBorder(crop, 1, 1, 1, 1, cv2.BORDER_CONSTANT, value=0)
        dt = cv2.distanceTransform(pad, cv2.DIST_L2, 3)
        if float(dt.max()) < min_inscribed_r:
            small_ids.append(rid)

    valid_set = set(region_areas.keys()) - set(small_ids)
    # If we still exceed max_regions, mark the smallest remaining regions for color-based merge
    if len(valid_set) > max_regions:
        sorted_valid = sorted(valid_set, key=lambda r: region_areas[r])
        overflow = sorted_valid[: len(valid_set) - max_regions]
        small_ids.extend(overflow)
        valid_set -= set(overflow)

    if not valid_set:
        # Keep the single largest region
        largest = max(region_areas.items(), key=lambda kv: kv[1])[0]
        valid_set = {largest}
        small_ids = [r for r in small_ids if r != largest]

    # Sort small regions largest-first or smallest-first and absorb into nearest Lab-matching valid neighbor
    small_set = set(small_ids)
    for rid in small_ids:
        ys, xs = np.where(out == rid)
        if ys.size == 0:
            continue
        y0 = max(0, int(ys.min()) - 4)
        y1 = min(out.shape[0], int(ys.max()) + 5)
        x0 = max(0, int(xs.min()) - 4)
        x1 = min(out.shape[1], int(xs.max()) + 5)
        patch = out[y0:y1, x0:x1]
        mask_local = (patch == rid).astype(np.uint8)
        dil = cv2.dilate(mask_local, np.ones((7, 7), np.uint8)) > 0
        nbr_vals = np.unique(patch[dil & (mask_local == 0)])
        candidates = [int(n) for n in nbr_vals if int(n) in valid_set]
        if candidates:
            my_lab = region_lab[rid]
            best_nbr = min(
                candidates,
                key=lambda n: float(np.linalg.norm(my_lab - region_lab[n])),
            )
            out[ys, xs] = best_nbr
        else:
            # Isolated speck surrounded only by ink -> set to 0 so anti-halo/nearest fill cleans it
            out[ys, xs] = 0

    # Exact Voronoi nearest-valid-region fill for ALL remaining id == 0 pixels
    # (lineart_tex is composited on top in the shader, so zero unpaintable white holes can ever exist).
    nz_y, nz_x = np.where(out > 0)
    if nz_y.size > 0 and np.any(out == 0):
        zero_mask = (out == 0).astype(np.uint8)
        _, labels_idx = cv2.distanceTransformWithLabels(
            zero_mask, cv2.DIST_L2, 3, labelType=cv2.DIST_LABEL_PIXEL
        )
        src_ids = out[nz_y, nz_x]
        nearest_ids = src_ids[np.clip(labels_idx - 1, 0, src_ids.size - 1)]
        out = np.where(out == 0, nearest_ids, out)

    # Reindex contiguously 1..N
    final_ids = sorted(int(v) for v in np.unique(out) if int(v) > 0)
    remap = np.zeros(int(out.max()) + 1, dtype=np.int32)
    for new_idx, old_id in enumerate(final_ids, start=1):
        remap[old_id] = new_idx
    return remap[out].astype(np.uint16)


def _sort_palette_harmoniously(centers_rgb: np.ndarray) -> np.ndarray:
    """Sort palette swatches smoothly by hue + luminance (neutrals at end)."""
    keys = []
    for i, rgb in enumerate(centers_rgb):
        pixel = np.uint8([[np.clip(np.round(rgb), 0, 255)]])
        hsv = cv2.cvtColor(pixel, cv2.COLOR_RGB2HSV)[0, 0]
        h_val, s_val, v_val = int(hsv[0]), int(hsv[1]), int(hsv[2])
        is_neutral = 1 if s_val < 36 else 0
        # Bucket hue into 12 gentle bands so similar hues stay grouped by brightness
        hue_band = h_val // 15 if not is_neutral else 99
        keys.append((is_neutral, hue_band, -v_val, i))
    keys.sort()
    return np.array([k[3] for k in keys], dtype=np.int32)


def _extract_regions_and_palette(
    id_map: np.ndarray,
    art_color: np.ndarray,
    target_colors: int,
    min_delta_e: float = 14.0,
) -> tuple[list[dict[str, Any]], list[dict[str, Any]], list[dict[str, Any]]]:
    """Compute region metadata, true CIELAB-clustered palette, and flood seeds."""
    h, w = id_map.shape
    art_lab = cv2.cvtColor(art_color, cv2.COLOR_RGB2LAB).astype(np.float32)

    region_ids = [int(v) for v in np.unique(id_map) if int(v) > 0]
    n_regions = len(region_ids)
    if n_regions == 0:
        raise ValueError("Segmentation produced 0 paintable regions")

    reg_labs = np.zeros((n_regions, 3), dtype=np.float32)
    reg_weights = np.zeros(n_regions, dtype=np.float32)
    reg_records: list[dict[str, Any]] = []
    seeds: list[dict[str, Any]] = []

    for idx, rid in enumerate(region_ids):
        ys, xs = np.where(id_map == rid)
        area = int(ys.size)
        y0, y1 = int(ys.min()), int(ys.max()) + 1
        x0, x1 = int(xs.min()), int(xs.max()) + 1

        # Exact Pole of Inaccessibility via distance transform
        crop = (id_map[y0:y1, x0:x1] == rid).astype(np.uint8)
        pad = cv2.copyMakeBorder(crop, 1, 1, 1, 1, cv2.BORDER_CONSTANT, value=0)
        dt = cv2.distanceTransform(pad, cv2.DIST_L2, 5)[1:-1, 1:-1]
        _, max_val, _, max_loc = cv2.minMaxLoc(dt)
        cx = x0 + int(max_loc[0])
        cy = y0 + int(max_loc[1])

        # Median Lab color & mean sRGB luminance of this region
        pix_lab = art_lab[ys, xs]
        med_lab = np.median(pix_lab, axis=0)
        pix_rgb = art_color[ys, xs].astype(np.float32) / 255.0
        mean_luma = float(
            np.mean(0.299 * pix_rgb[:, 0] + 0.587 * pix_rgb[:, 1] + 0.114 * pix_rgb[:, 2])
        )
        reg_labs[idx] = med_lab
        reg_weights[idx] = math.sqrt(float(area))

        reg_records.append(
            {
                "id": rid,
                "layer": 0,
                "area_px": area,
                "centroid_uv": [round(cx / float(w), 5), round(cy / float(h), 5)],
                "bbox_uv": [
                    round(x0 / float(w), 5),
                    round(y0 / float(h), 5),
                    round(x1 / float(w), 5),
                    round(y1 / float(h), 5),
                ],
                "inscribed_radius_px": round(float(max_val), 2),
                "canonical_luma": round(mean_luma, 4),
            }
        )
        seeds.append({"id": rid, "layer": 0, "x": cx, "y": cy})

    # Cluster region Lab colors into K curated swatches (replicate by sqrt(area) weight)
    k = min(target_colors, max(4, n_regions))
    expanded_rows = []
    for idx in range(n_regions):
        reps = max(1, min(12, int(round(reg_weights[idx] / 12.0))))
        expanded_rows.append(np.repeat(reg_labs[idx : idx + 1], reps, axis=0))
    samples = np.vstack(expanded_rows).astype(np.float32)

    criteria = (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 40, 0.5)
    _, _, centers_lab = cv2.kmeans(samples, k, None, criteria, 6, cv2.KMEANS_PP_CENTERS)

    # Merge near-duplicate swatches (CIELAB Euclidean distance < min_delta_e) so the palette
    # never contains muddy duplicate browns/beiges.
    merged_labs: list[np.ndarray] = [c.copy() for c in centers_lab]
    while len(merged_labs) > 8:
        best_d = 1e9
        best_pair = (-1, -1)
        for i in range(len(merged_labs)):
            for j in range(i + 1, len(merged_labs)):
                # OpenCV 8-bit Lab scale: L is 0..255 (2.55x standard 0..100), a/b are 0..255 (1x)
                diff = merged_labs[i] - merged_labs[j]
                de = math.sqrt((diff[0] / 2.55) ** 2 + diff[1] ** 2 + diff[2] ** 2)
                if de < best_d:
                    best_d = de
                    best_pair = (i, j)
        if best_d >= min_delta_e or best_pair[0] < 0:
            break
        i, j = best_pair
        merged_labs[i] = 0.5 * (merged_labs[i] + merged_labs[j])
        merged_labs.pop(j)
    centers_lab = np.array(merged_labs, dtype=np.float32)
    k = centers_lab.shape[0]

    # Convert Lab centers back to RGB for palette hexes
    centers_lab_u8 = np.clip(np.round(centers_lab), 0, 255).astype(np.uint8).reshape(1, k, 3)
    centers_rgb = cv2.cvtColor(centers_lab_u8, cv2.COLOR_LAB2RGB).reshape(k, 3)

    order = _sort_palette_harmoniously(centers_rgb)
    sorted_lab = centers_lab[order]
    sorted_rgb = centers_rgb[order]

    # Assign each region to its closest palette swatch in CIELAB
    used_indices: set[int] = set()
    raw_assignments: list[int] = []
    for idx in range(n_regions):
        dists = np.sum((sorted_lab - reg_labs[idx]) ** 2, axis=1)
        best_p = int(np.argmin(dists))
        raw_assignments.append(best_p)
        used_indices.add(best_p)

    # Compact unused swatches so every swatch 1..M has at least 1 region
    used_sorted = sorted(used_indices)
    p_remap = {old_p: new_p + 1 for new_p, old_p in enumerate(used_sorted)}

    palette: list[dict[str, Any]] = []
    for new_p, old_p in enumerate(used_sorted, start=1):
        hex_col = _rgb_to_hex(sorted_rgb[old_p])
        palette.append(
            {
                "idx": new_p,
                "name": f"Tone {new_p}",
                "hex": hex_col,
                "is_mix": False,
                "recipe": None,
            }
        )

    for rec, old_p in zip(reg_records, raw_assignments):
        rec["target_palette_idx"] = p_remap[old_p]

    return reg_records, palette, seeds


def process_illustrated_canvas(
    image_path: Path,
    out_dir: Path,
    cfg: IllustratedCanvasConfig,
) -> dict[str, Any]:
    """Run the full-color illustrated pipeline and write a complete canvas bundle."""
    img = Image.open(image_path).convert("RGB")
    rgb = _resize_portrait_cover(np.array(img, dtype=np.uint8), cfg.target_width, cfg.target_height)

    ink_barrier, lineart_rgba, art_color = extract_ink_and_art(
        rgb, ink_l_thresh=cfg.ink_l_thresh, ink_adaptive_c=cfg.ink_adaptive_c
    )

    # Connected components on non-ink pixels
    n_cc, cc_map = cv2.connectedComponents((~ink_barrier).astype(np.uint8), connectivity=4)
    id_map = cc_map.astype(np.int32)

    art_lab = cv2.cvtColor(art_color, cv2.COLOR_RGB2LAB)
    id_map = _subdivide_large_multitone_regions(id_map, art_lab, min_area=cfg.min_region_area)
    id_map_u16 = _absorb_small_regions_by_color(
        id_map,
        art_lab,
        min_area=cfg.min_region_area,
        min_inscribed_r=cfg.min_inscribed_radius,
        max_regions=cfg.max_regions,
    )

    regions, palette, seeds = _extract_regions_and_palette(
        id_map_u16,
        art_color,
        target_colors=cfg.target_colors,
        min_delta_e=cfg.min_palette_delta_e,
    )

    # Guarantee crisp, unbroken delicate outlines on 100% of paintable region boundaries
    # (just like top App Store PBN apps where every numbered cell has a clean boundary).
    bnd = np.zeros(id_map_u16.shape, dtype=bool)
    bnd[:-1, :] |= (id_map_u16[:-1, :] != id_map_u16[1:, :]) & (id_map_u16[:-1, :] > 0) & (id_map_u16[1:, :] > 0)
    bnd[:, :-1] |= (id_map_u16[:, :-1] != id_map_u16[:, 1:]) & (id_map_u16[:, :-1] > 0) & (id_map_u16[:, 1:] > 0)
    bnd_soft = cv2.GaussianBlur(bnd.astype(np.float32), (3, 3), 0.7)
    bnd_alpha = np.clip(np.round(bnd_soft * 255.0 * 1.45), 0, 230).astype(np.uint8)
    lineart_rgba[:, :, 3] = np.maximum(lineart_rgba[:, :, 3], bnd_alpha)

    out_dir.mkdir(parents=True, exist_ok=True)

    # 1. lineart.png (crisp variable-weight dark espresso ink)
    Image.fromarray(lineart_rgba, mode="RGBA").save(out_dir / "lineart.png", format="PNG")

    # 2. id_map.png (16-bit RG-encoded region IDs)
    Image.fromarray(encode_id_map_rgba(id_map_u16), mode="RGBA").save(
        out_dir / "id_map.png", format="PNG"
    )

    # 3. art_color.webp (full-color ink-inpainted shaded master artwork)
    Image.fromarray(art_color, mode="RGB").save(
        out_dir / "art_color.webp", format="WEBP", quality=90
    )

    # 4. thumb.webp (GORGEOUS full-color 3:4 portrait thumbnail: art_color + crisp lineart!)
    thumb_base = Image.fromarray(art_color, mode="RGB").convert("RGBA")
    thumb_ink = Image.fromarray(lineart_rgba, mode="RGBA")
    thumb_comp = Image.alpha_composite(thumb_base, thumb_ink).convert("RGB")
    thumb_resized = thumb_comp.resize((512, 682), Image.Resampling.LANCZOS)
    thumb_resized.save(out_dir / "thumb.webp", format="WEBP", quality=88)

    # 5. meta.json + seeds.json
    meta: dict[str, Any] = {
        "schema_version": 1,
        "canvas_id": cfg.canvas_id,
        "title": cfg.title,
        "subtitle": cfg.subtitle,
        "pack_id": cfg.pack_id,
        "category": cfg.category,
        "difficulty": cfg.difficulty,
        "has_art_color": True,
        "tier": 1,
        "width": cfg.target_width,
        "height": cfg.target_height,
        "layer_count": 1,
        "region_count": len(regions),
        "palette": palette,
        "regions": regions,
    }
    meta_path = out_dir / "meta.json"
    meta_path.write_text(
        json.dumps(meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    (out_dir / "seeds.json").write_text(
        json.dumps(seeds, separators=(",", ":"), ensure_ascii=False), encoding="utf-8"
    )

    sha256 = hashlib.sha256(meta_path.read_bytes()).hexdigest()
    return {
        "canvas_id": cfg.canvas_id,
        "title": cfg.title,
        "subtitle": cfg.subtitle,
        "category": cfg.category,
        "difficulty": cfg.difficulty,
        "region_count": len(regions),
        "color_count": len(palette),
        "meta_sha256": sha256,
    }
