"""CV segmentation, morphological closing, speck absorption, and Voronoi adjacency."""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
from typing import Any, Literal

import cv2
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt

from .label_placer import compute_region_geometry

INK_RGB = (43, 37, 33)  # #2B2521
MIN_AREA_PX = 180
MIN_INSCRIBED_RADIUS_PX = 6.0
VORONOI_BRIDGE_PX = 12.0
ANTI_HALO_MAX_PX = 4.0


@dataclass
class LayerResult:
    """Segmentation output for a single layer."""

    layer_idx: int
    id_map: np.ndarray  # (H, W) int32
    lineart_rgba: np.ndarray  # (H, W, 4) uint8
    exterior_mask: np.ndarray  # (H, W) bool
    ink_inflation_ratio: float
    region_geometries: dict[int, dict[str, Any]]
    neighbors: dict[int, list[int]]


@dataclass
class CanvasSegmentationResult:
    """Complete segmentation output across all layers of a canvas."""

    width: int
    height: int
    layer_count: int
    layers: list[LayerResult]
    ink_inflation_ratio: float
    regions: list[dict[str, Any]]
    unresolved_echo_errors: list[str]
    exterior_leak_count: int


def _load_image_rgba(source: str | Path | np.ndarray) -> np.ndarray:
    """Load an image path or numpy array into an RGBA uint8 array."""
    if isinstance(source, np.ndarray):
        arr = source
    else:
        with Image.open(source) as img:
            arr = np.array(img.convert("RGBA"), dtype=np.uint8)

    if arr.ndim == 2:
        rgb = np.stack([arr, arr, arr], axis=-1)
        alpha = np.full(arr.shape, 255, dtype=np.uint8)
        return np.dstack([rgb, alpha])
    if arr.shape[2] == 3:
        alpha = np.full(arr.shape[:2], 255, dtype=np.uint8)
        return np.dstack([arr, alpha])
    if arr.shape[2] == 4:
        return arr.astype(np.uint8, copy=False)
    raise ValueError(f"Unsupported image shape: {arr.shape}")


def encode_id_map_rgba(id_map: np.ndarray) -> np.ndarray:
    """Encode 16-bit region IDs into lossless RGBA8 (R=low, G=high, B=0, A=255)."""
    h, w = id_map.shape
    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    ids = id_map.astype(np.uint16)
    rgba[..., 0] = (ids & 0xFF).astype(np.uint8)
    rgba[..., 1] = ((ids >> 8) & 0xFF).astype(np.uint8)
    rgba[..., 2] = 0
    rgba[..., 3] = 255
    return rgba


def decode_id_map_rgba(rgba: np.ndarray) -> np.ndarray:
    """Decode lossless RGBA8 id_map back into int32 region IDs."""
    low = rgba[..., 0].astype(np.int32)
    high = rgba[..., 1].astype(np.int32)
    return low | (high << 8)


def _zero_vignette_background(labels: np.ndarray) -> np.ndarray:
    """Zero out connected components touching all 4 corners or >50% of perimeter."""
    h, w = labels.shape
    out = labels.copy()
    perimeter_total = 2 * h + 2 * w - 4

    corner_ids = {
        int(out[0, 0]),
        int(out[0, w - 1]),
        int(out[h - 1, 0]),
        int(out[h - 1, w - 1]),
    }

    # Collect unique perimeter pixels without double-counting corners.
    perim_pixels = np.concatenate(
        [
            out[0, :],
            out[h - 1, :],
            out[1 : h - 1, 0],
            out[1 : h - 1, w - 1],
        ]
    )
    unique_ids, counts = np.unique(perim_pixels, return_counts=True)
    for cid, cnt in zip(unique_ids, counts):
        cid_int = int(cid)
        if cid_int == 0:
            continue
        touches_all_4_corners = (
            len(corner_ids) == 1 and cid_int in corner_ids
        )
        exceeds_half_perimeter = cnt > 0.5 * perimeter_total
        if touches_all_4_corners or exceeds_half_perimeter:
            out[out == cid_int] = 0
    return out


def _compute_voronoi_adjacency(
    id_map: np.ndarray,
    exterior_mask: np.ndarray,
) -> dict[int, list[int]]:
    """Bridge ink gaps up to VORONOI_BRIDGE_PX and find 4-connected region pairs."""
    unique_ids = [int(x) for x in np.unique(id_map) if x > 0]
    adj: dict[int, set[int]] = {rid: set() for rid in unique_ids}
    if not unique_ids:
        return {}

    dist, indices = distance_transform_edt(
        id_map == 0, return_distances=True, return_indices=True
    )
    bridge_mask = (dist <= VORONOI_BRIDGE_PX) & (~exterior_mask)
    voronoi_ids = id_map.copy()
    voronoi_ids[bridge_mask] = id_map[indices[0][bridge_mask], indices[1][bridge_mask]]

    # Horizontal 4-connected distinct non-zero pairs
    a_h = voronoi_ids[:, :-1]
    b_h = voronoi_ids[:, 1:]
    mask_h = (a_h > 0) & (b_h > 0) & (a_h != b_h)
    for ra, rb in zip(a_h[mask_h], b_h[mask_h]):
        ia, ib = int(ra), int(rb)
        adj[ia].add(ib)
        adj[ib].add(ia)

    # Vertical 4-connected distinct non-zero pairs
    a_v = voronoi_ids[:-1, :]
    b_v = voronoi_ids[1:, :]
    mask_v = (a_v > 0) & (b_v > 0) & (a_v != b_v)
    for ra, rb in zip(a_v[mask_v], b_v[mask_v]):
        ia, ib = int(ra), int(rb)
        adj[ia].add(ib)
        adj[ib].add(ia)

    return {rid: sorted(nbrs) for rid, nbrs in adj.items()}


def _segment_single_layer(
    rgba: np.ndarray,
    layer_idx: int,
    border_mode: Literal["full_bleed", "vignette"],
    next_global_id: int,
) -> tuple[LayerResult, int]:
    """Segment a single layer and assign global IDs starting at next_global_id."""
    h, w, _ = rgba.shape
    rgb = rgba[..., :3]
    alpha = rgba[..., 3]

    # Upper layers extract exterior_mask BEFORE grayscale conversion.
    if layer_idx > 0:
        exterior_mask = alpha < 128
        gray = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY)
        raw_ink_mask = (alpha >= 128) & (gray < 200)
    else:
        exterior_mask = np.zeros((h, w), dtype=bool)
        # Composite layer 0 over white paper so transparent-BG black-lineart PNGs work cleanly.
        if np.any(alpha < 255):
            a_f = alpha.astype(np.float32)[..., None] / 255.0
            composited = (rgb.astype(np.float32) * a_f + 255.0 * (1.0 - a_f)).clip(0, 255).astype(np.uint8)
            gray = cv2.cvtColor(composited, cv2.COLOR_RGB2GRAY)
        else:
            gray = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY)
        raw_ink_mask = gray < 200

    # 5x5 elliptical morphological closing masked by ~exterior_mask.
    kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5))
    closed = cv2.morphologyEx(
        raw_ink_mask.astype(np.uint8), cv2.MORPH_CLOSE, kernel
    ) > 0
    ink_mask = closed & (~exterior_mask)

    raw_ink_count = int(np.count_nonzero(raw_ink_mask))
    closed_ink_count = int(np.count_nonzero(ink_mask))
    if raw_ink_count > 0:
        ink_inflation_ratio = max(
            0.0, (closed_ink_count - raw_ink_count) / float(raw_ink_count)
        )
    else:
        ink_inflation_ratio = 0.0

    # Build lineart RGBA with constant RGB #2B2521 across the entire image.
    # Smooth lineart_a with a 5x5 Gaussian anti-aliasing pass so it acts as a crisp
    # distance-field-like alpha ramp for fwidth/smoothstep rendering at high zoom.
    lineart_rgba = np.empty((h, w, 4), dtype=np.uint8)
    lineart_rgba[..., 0] = INK_RGB[0]
    lineart_rgba[..., 1] = INK_RGB[1]
    lineart_rgba[..., 2] = INK_RGB[2]
    aa_alpha = cv2.GaussianBlur(ink_mask.astype(np.float32) * 255.0, (5, 5), 1.1)
    lineart_a = np.clip(np.round(aa_alpha), 0, 255).astype(np.uint8)
    # Pixels sealed by morphological closing are treated as opaque ink so no unpaintable white gap remains.
    lineart_a[ink_mask & (~raw_ink_mask)] = 255
    lineart_a[exterior_mask] = 0

    # 4-connected components on fillable mask.
    if layer_idx == 0:
        fillable_mask = ~ink_mask
    else:
        fillable_mask = (~exterior_mask) & (~ink_mask)

    num_labels, labels, stats, _ = cv2.connectedComponentsWithStats(
        fillable_mask.astype(np.uint8), connectivity=4
    )
    labels = labels.astype(np.int32)

    if layer_idx == 0 and border_mode == "vignette":
        before_vignette = labels
        labels = _zero_vignette_background(labels)
        vignette_bg_mask = (before_vignette > 0) & (labels == 0)
        exterior_mask = exterior_mask | vignette_bg_mask

    # Speck absorption & global re-indexing.
    reindexed = np.zeros((h, w), dtype=np.int32)
    geometries: dict[int, dict[str, Any]] = {}
    current_id = next_global_id

    for cid in range(1, num_labels):
        area_stat = int(stats[cid, cv2.CC_STAT_AREA])
        if area_stat == 0:
            continue
        # Quick check if zeroed out by vignette mode.
        bx = int(stats[cid, cv2.CC_STAT_LEFT])
        by = int(stats[cid, cv2.CC_STAT_TOP])
        bw = int(stats[cid, cv2.CC_STAT_WIDTH])
        bh = int(stats[cid, cv2.CC_STAT_HEIGHT])
        sub = labels[by : by + bh, bx : bx + bw]
        if not np.any(sub == cid):
            continue

        geom = compute_region_geometry(labels, cid, bbox=(bx, by, bw, bh))
        if geom.area_px < MIN_AREA_PX or geom.inscribed_radius_px < MIN_INSCRIBED_RADIUS_PX:
            # Absorb speck into 0 (ink) and paint opaque #2B2521 (A=255) in lineart.
            speck_mask = labels == cid
            lineart_a[speck_mask] = 255
            continue

        reindexed[labels == cid] = current_id
        geometries[current_id] = {
            "id": current_id,
            "layer_idx": layer_idx,
            "centroid_uv": geom.centroid_uv,
            "inscribed_radius_px": geom.inscribed_radius_px,
            "area_px": geom.area_px,
        }
        current_id += 1

    # Voronoi anti-halo for all id==0 pixels within ANTI_HALO_MAX_PX of a region (inside ~exterior_mask)
    # so acute leaf/petal corners never expose id==0 white-paper specks under the ink.
    if current_id > next_global_id:
        dist, indices = distance_transform_edt(
            reindexed == 0, return_distances=True, return_indices=True
        )
        anti_halo_mask = (
            (reindexed == 0) & (dist <= ANTI_HALO_MAX_PX) & (~exterior_mask)
        )
        reindexed[anti_halo_mask] = reindexed[
            indices[0][anti_halo_mask], indices[1][anti_halo_mask]
        ]

    # Enforce exterior_mask invariant.
    reindexed[exterior_mask] = 0
    lineart_a[exterior_mask] = 0
    lineart_rgba[..., 3] = lineart_a

    # Recompute exact area_px after anti-halo so meta.json matches id_map.png.
    u_ids, u_counts = np.unique(reindexed, return_counts=True)
    for uid, cnt in zip(u_ids, u_counts):
        uid_int = int(uid)
        if uid_int in geometries:
            geometries[uid_int]["area_px"] = int(cnt)

    neighbors = _compute_voronoi_adjacency(reindexed, exterior_mask)

    layer_result = LayerResult(
        layer_idx=layer_idx,
        id_map=reindexed,
        lineart_rgba=lineart_rgba,
        exterior_mask=exterior_mask,
        ink_inflation_ratio=ink_inflation_ratio,
        region_geometries=geometries,
        neighbors=neighbors,
    )
    return layer_result, current_id


def segment_canvas(
    layer_sources: list[str | Path | np.ndarray],
    border_mode: Literal["full_bleed", "vignette"] = "full_bleed",
    echo_annotations: list[dict[str, Any]] | None = None,
) -> CanvasSegmentationResult:
    """Segment 1..4 layer images of a canvas into globally indexed regions."""
    if not (1 <= len(layer_sources) <= 4):
        raise ValueError(f"layer_count must be 1..4, got {len(layer_sources)}")

    layers: list[LayerResult] = []
    next_id = 1
    width, height = 0, 0

    for layer_idx, src in enumerate(layer_sources):
        rgba = _load_image_rgba(src)
        h, w, _ = rgba.shape
        if layer_idx == 0:
            width, height = w, h
        elif (w, h) != (width, height):
            raise ValueError(
                f"Layer {layer_idx} dimensions {(w, h)} do not match base {(width, height)}"
            )

        layer_res, next_id = _segment_single_layer(
            rgba=rgba,
            layer_idx=layer_idx,
            border_mode=border_mode,
            next_global_id=next_id,
        )
        layers.append(layer_res)

    max_inflation = max((lr.ink_inflation_ratio for lr in layers), default=0.0)
    exterior_leak_count = sum(
        int(np.count_nonzero(lr.id_map[lr.exterior_mask] != 0)) for lr in layers
    )

    regions: list[dict[str, Any]] = []
    region_by_id: dict[int, dict[str, Any]] = {}
    for lr in layers:
        for rid, geom in sorted(lr.region_geometries.items()):
            entry = {
                "id": rid,
                "target_palette_idx": 1,  # Populated by palette_assigner
                "layer_idx": geom["layer_idx"],
                "centroid_uv": geom["centroid_uv"],
                "inscribed_radius_px": geom["inscribed_radius_px"],
                "area_px": geom["area_px"],
                "neighbors": lr.neighbors.get(rid, []),
                "echo_config": None,
            }
            regions.append(entry)
            region_by_id[rid] = entry

    unresolved_echo_errors: list[str] = []
    if echo_annotations:
        def _sample_uv(uv: list[float]) -> tuple[int, bool]:
            u, v = float(uv[0]), float(uv[1])
            if not (0.0 <= u <= 1.0 and 0.0 <= v <= 1.0):
                return 0, True
            px = min(width - 1, int(u * width))
            py = min(height - 1, int(v * height))
            for lr in reversed(layers):
                # Only transparent exterior cutouts fall through to lower layers;
                # opaque upper-layer ink (id == 0 and ~exterior_mask) occludes lower layers.
                if lr.exterior_mask[py, px]:
                    continue
                return int(lr.id_map[py, px]), False
            return 0, False

        seen_sources: set[int] = set()
        for idx, ann in enumerate(echo_annotations):
            src_uv = ann["source_uv"]
            tgt_uvs = ann.get("target_uvs", [])
            tint = float(ann.get("tint_strength", 0.5))
            src_id, src_oob = _sample_uv(src_uv)
            if src_oob:
                unresolved_echo_errors.append(
                    f"echo_annotations[{idx}]: source_uv {src_uv} out of [0, 1] bounds"
                )
                continue
            if src_id == 0:
                unresolved_echo_errors.append(
                    f"echo_annotations[{idx}]: source_uv {src_uv} resolved to id=0"
                )
                continue
            if src_id in seen_sources:
                unresolved_echo_errors.append(
                    f"echo_annotations[{idx}]: duplicate source region id={src_id}"
                )
                continue
            seen_sources.add(src_id)

            resolved_targets: list[int] = []
            seen_targets: set[int] = set()
            for t_idx, tuv in enumerate(tgt_uvs):
                tid, tgt_oob = _sample_uv(tuv)
                if tgt_oob:
                    unresolved_echo_errors.append(
                        f"echo_annotations[{idx}].target_uvs[{t_idx}] {tuv} out of [0, 1] bounds"
                    )
                elif tid == 0:
                    unresolved_echo_errors.append(
                        f"echo_annotations[{idx}].target_uvs[{t_idx}] {tuv} resolved to id=0"
                    )
                elif tid == src_id:
                    unresolved_echo_errors.append(
                        f"echo_annotations[{idx}].target_uvs[{t_idx}] {tuv} resolves to self (id={src_id})"
                    )
                elif tid not in seen_targets:
                    seen_targets.add(tid)
                    resolved_targets.append(tid)

            if not resolved_targets:
                unresolved_echo_errors.append(
                    f"echo_annotations[{idx}]: no valid target_ids resolved"
                )
                continue

            if src_id in region_by_id:
                region_by_id[src_id]["echo_config"] = {
                    "targets": resolved_targets,
                    "tint_strength": tint,
                }

    return CanvasSegmentationResult(
        width=width,
        height=height,
        layer_count=len(layers),
        layers=layers,
        ink_inflation_ratio=max_inflation,
        regions=regions,
        unresolved_echo_errors=unresolved_echo_errors,
        exterior_leak_count=exterior_leak_count,
    )
