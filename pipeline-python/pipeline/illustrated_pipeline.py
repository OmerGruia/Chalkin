"""Full-color studio illustration -> segmented Paint-by-Number reveal pipeline (v2).

Takes a full-color 3:4 editorial illustration (inked, painterly, or hybrid) and produces:
  - lineart.png: 2x supersampled AA smooth-contour espresso lineart
  - id_map.png: watertight 16-bit RG-encoded region IDs (zero id == 0 pixels)
  - art_color.webp: pristine full-color master artwork (unmutated)
  - thumb.webp: full-color 3:4 gallery thumbnail
  - meta.json + seeds.json: Oklab/CIEDE2000 curated palette with studio pigment names
    and full schema-compliant region metadata (including neighbors & pipeline_version: 2)
"""

from __future__ import annotations

import hashlib
import heapq
import json
import math
from dataclasses import dataclass
from pathlib import Path
from typing import Any

import cv2
import numpy as np
from PIL import Image

from .color_engine import (
    build_palette_entries,
    ciede2000,
    cluster_palette_oklab,
    rgb_to_lab_f32,
    rgb_to_oklab,
)
from .segmenter import encode_id_map_rgba

PIPELINE_VERSION = 2
INK_RGB = np.array([34, 28, 24], dtype=np.uint8)  # Warm dark espresso #221C18

DIFFICULTY_TO_TIER: dict[str, int] = {
    "Breeze": 1,
    "Relaxing": 2,
    "Challenge": 3,
    "Masterpiece": 3,
}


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
    min_palette_delta_e: float = 4.5
    ink_l_thresh: int = 135
    ink_adaptive_c: int = 11
    # Aged / tan paper borders exceed the default white-to-cream detection range.
    tan_paper_border: bool = False


def _odd(n: float) -> int:
    val = max(3, int(round(n)))
    return val if val % 2 == 1 else val + 1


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


# ---------------------------------------------------------------------------
# Wave 2.1: Continuous Edge-Strength & Ink Confidence Map
# ---------------------------------------------------------------------------


def extract_edge_and_ink(
    rgb: np.ndarray,
    ink_l_thresh: int = 135,
    ink_adaptive_c: int = 11,
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Compute continuous edge-strength map, sealed ink barrier, and clean ink mask.

    Combines multi-scale dark-ridge / DoG with Oklab luminance & chroma gradients
    using resolution-scaled kernels so colored outlines (sepia, indigo, burgundy)
    are detected without consuming wide solid dark fills or hair.

    Returns:
      - edge_strength: float32 (H, W) in [0, 1]
      - ink_barrier: bool (H, W) sealed barrier mask for connected components
      - clean_ink: bool (H, W) un-dilated artist ink mask for contour anchoring
    """
    h, w = rgb.shape[:2]
    scale = max(0.6, min(h, w) / 900.0)
    ok = rgb_to_oklab(rgb)
    L = ok[:, :, 0]  # [0, 1]
    a = ok[:, :, 1]
    b = ok[:, :, 2]

    # 1. Multi-scale dark-ridge / Difference-of-Gaussians on Oklab L
    # Positive where a pixel is darker than its local surround (ridge/outline).
    g0 = cv2.GaussianBlur(L, (0, 0), max(0.6, 0.7 * scale))
    g1 = cv2.GaussianBlur(L, (0, 0), max(1.6, 2.2 * scale))
    g2 = cv2.GaussianBlur(L, (0, 0), max(3.0, 4.4 * scale))
    dog_fine = np.clip((g1 - g0) * 14.0, 0.0, 1.0)
    dog_mid = np.clip((g2 - g0) * 10.0, 0.0, 1.0)
    dark_ridge = np.maximum(dog_fine, dog_mid * 0.9)

    # 2. Oklab luminance + chroma gradient magnitude (catches colored outlines!)
    ksize = 3
    dLx = cv2.Sobel(L, cv2.CV_32F, 1, 0, ksize=ksize)
    dLy = cv2.Sobel(L, cv2.CV_32F, 0, 1, ksize=ksize)
    grad_L = np.hypot(dLx, dLy)

    dax = cv2.Sobel(a, cv2.CV_32F, 1, 0, ksize=ksize)
    day = cv2.Sobel(a, cv2.CV_32F, 0, 1, ksize=ksize)
    dbx = cv2.Sobel(b, cv2.CV_32F, 1, 0, ksize=ksize)
    dby = cv2.Sobel(b, cv2.CV_32F, 0, 1, ksize=ksize)
    grad_C = np.sqrt(dax * dax + day * day + dbx * dbx + dby * dby)

    # Combine luminance & chroma gradients (Sobel 3x3 sums over 4 weights -> normalize)
    grad_mag = np.clip((grad_L * 1.15 + grad_C * 1.45) * 1.35, 0.0, 1.0)

    # Continuous edge-confidence map [0, 1]
    edge_strength = np.clip(np.maximum(grad_mag, dark_ridge * 0.95), 0.0, 1.0).astype(np.float32)

    # 3. Suppress interiors of wide solid dark fills (night sky, dark hair) using scaled kernel
    l_u8 = np.clip(np.round(L * 255.0), 0, 255).astype(np.uint8)
    dark_thresh_f = float(ink_l_thresh) / 255.0
    very_dark = (L < min(0.28, dark_thresh_f * 0.55)).astype(np.uint8)
    interior_k = _odd(11.0 * scale)
    dark_interior = (
        cv2.erode(very_dark, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (interior_k, interior_k)))
        > 0
    )

    # Combine dark-ridge confidence with chroma-aware darkness (catches sepia/indigo/burgundy ink)
    adaptive_win = _odd(21.0 * scale)
    local_dark = (
        cv2.adaptiveThreshold(
            l_u8,
            255,
            cv2.ADAPTIVE_THRESH_GAUSSIAN_C,
            cv2.THRESH_BINARY_INV,
            adaptive_win,
            max(4, int(ink_adaptive_c)),
        )
        > 0
    )
    ink_dark_enough = L < max(0.32, dark_thresh_f * 0.92)
    ink_cand = (
        ((very_dark > 0) & (~dark_interior))
        | ((dark_ridge > 0.42) & ink_dark_enough & (~dark_interior))
        | (local_dark & (grad_mag > 0.34) & (L < min(0.62, dark_thresh_f + 0.14)))
    )

    # Remove tiny dust speckles (area scaled by resolution) via vectorized LUT
    min_speck_area = max(5, int(round(6 * scale * scale)))
    num_l, cc_l, stats_l, _ = cv2.connectedComponentsWithStats(
        ink_cand.astype(np.uint8), connectivity=8
    )
    keep = stats_l[:, cv2.CC_STAT_AREA] >= min_speck_area
    keep[0] = False
    clean_ink = keep[cc_l]

    # Slightly seal hairline gaps (plus subtle sepia/watercolor ridges) in the segmentation barrier ONLY
    ridge_outline = (
        (dark_ridge > 0.34)
        & (grad_mag > 0.28)
        & (L < max(0.46, dark_thresh_f + 0.08))
        & (~dark_interior)
    )
    barrier_seed = clean_ink | ridge_outline
    seal_k = _odd(3.0 * min(scale, 1.35))
    seal_kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (seal_k, seal_k))
    ink_barrier = cv2.morphologyEx(barrier_seed.astype(np.uint8), cv2.MORPH_CLOSE, seal_kernel) > 0

    return edge_strength, ink_barrier, clean_ink


def extract_ink_and_art(
    rgb: np.ndarray,
    ink_l_thresh: int = 88,
    ink_adaptive_c: int = 15,
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Backward-compatible wrapper returning (ink_barrier, lineart_rgba, raw_rgb).

    Note: Telea inpainting is intentionally removed in pipeline v2; raw `rgb` is
    returned unmutated.
    """
    edge_strength, ink_barrier, clean_ink = extract_edge_and_ink(
        rgb, ink_l_thresh=ink_l_thresh, ink_adaptive_c=ink_adaptive_c
    )
    h, w = rgb.shape[:2]
    alpha_f = np.where(clean_ink, np.maximum(edge_strength, 0.85), 0.0).astype(np.float32)
    alpha_f = cv2.GaussianBlur(alpha_f, (3, 3), 0.6)
    lineart_rgba = np.zeros((h, w, 4), dtype=np.uint8)
    lineart_rgba[:, :, :3] = INK_RGB
    lineart_rgba[:, :, 3] = np.clip(np.round(alpha_f * 255.0), 0, 255).astype(np.uint8)
    return ink_barrier, lineart_rgba, rgb


# ---------------------------------------------------------------------------
# Watertight Initial Partition Helper
# ---------------------------------------------------------------------------


def _detect_outer_paper_border(
    rgb: np.ndarray, edge_strength: np.ndarray, tan_paper: bool = False
) -> np.ndarray:
    """Detect outer white/cream paper vignette border without touching interior highlights.

    Candidate pixels have Oklab L > 0.895, C < 0.032, and edge_strength < 0.22
    (L > 0.86, C < 0.055 with tan_paper).
    Only 4-connected components touching >= 2 image corners OR > 35% of the image
    perimeter are kept, and the combined mask is gated to 2%..45% of image area.
    """
    h, w = rgb.shape[:2]
    total_px = h * w
    ok = rgb_to_oklab(rgb)
    L = ok[:, :, 0]
    C = np.hypot(ok[:, :, 1], ok[:, :, 2])
    min_l, max_c = (0.86, 0.055) if tan_paper else (0.895, 0.032)
    cand = (L > min_l) & (C < max_c) & (edge_strength < 0.22)
    if not np.any(cand):
        return np.zeros((h, w), dtype=bool)

    num_cc, cc_labels = cv2.connectedComponents(cand.astype(np.uint8), connectivity=4)
    if num_cc <= 1:
        return np.zeros((h, w), dtype=bool)

    border_mask = np.zeros((h, w), dtype=bool)
    border_mask[0, :] = True
    border_mask[h - 1, :] = True
    border_mask[:, 0] = True
    border_mask[:, w - 1] = True
    total_perim = float(int(np.count_nonzero(border_mask)))

    perim_counts = np.bincount(cc_labels[border_mask], minlength=num_cc)
    corners = [
        int(cc_labels[0, 0]),
        int(cc_labels[0, w - 1]),
        int(cc_labels[h - 1, 0]),
        int(cc_labels[h - 1, w - 1]),
    ]
    corner_counts = np.bincount([c for c in corners if c > 0], minlength=num_cc)

    keep = np.zeros(num_cc, dtype=bool)
    for lbl in range(1, num_cc):
        if corner_counts[lbl] >= 2 or (perim_counts[lbl] / max(total_perim, 1.0)) > 0.35:
            keep[lbl] = True

    outer_mask = keep[cc_labels]
    # Absorb tiny feathered specks strictly trapped inside the outer paper margin
    if np.any(outer_mask):
        inv_u8 = (~outer_mask).astype(np.uint8)
        n_holes, hole_cc, hole_stats, _ = cv2.connectedComponentsWithStats(inv_u8, connectivity=4)
        if n_holes > 1:
            hole_keep = hole_stats[:, cv2.CC_STAT_AREA] < 200
            hole_keep[0] = False
            outer_mask = outer_mask | hole_keep[hole_cc]
    area = int(np.count_nonzero(outer_mask))
    if area < int(0.02 * total_px) or area > int(0.45 * total_px):
        return np.zeros((h, w), dtype=bool)
    return outer_mask


def _fill_zero_pixels_nearest(id_map: np.ndarray) -> np.ndarray:
    """Assign id == 0 barrier pixels to their closest adjacent valid region ID."""
    out = id_map.astype(np.int32, copy=True)
    if not np.any(out == 0):
        return out
    if not np.any(out > 0):
        out[:] = 1
        return out
    from scipy import ndimage

    _, indices = ndimage.distance_transform_edt(out == 0, return_indices=True)
    filled = out[indices[0], indices[1]]
    return filled.astype(np.int32)


# ---------------------------------------------------------------------------
# Wave 2.2: Hybrid Superpixel / Watershed + Edge-Aware Ward RAG Subdivision
# ---------------------------------------------------------------------------


def _subdivide_single_region_watershed_rag(
    mask: np.ndarray,
    work_oklab: np.ndarray,
    edge_strength: np.ndarray,
    min_area: int,
    target_sub: int,
) -> np.ndarray:
    """Split a large multi-tone region using grid-seeded watershed + edge-aware Ward RAG."""
    ys, xs = np.where(mask)
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    local_mask = mask[y0:y1, x0:x1]
    lh, lw = local_mask.shape
    area = int(ys.size)

    # Seed spacing yields ~12..56 superpixels inside the region
    desired_seeds = max(target_sub * 4, min(56, max(12, area // max(min_area * 3, 900))))
    step = max(8, int(math.sqrt(area / float(desired_seeds))))

    markers = np.zeros((lh, lw), dtype=np.int32)
    next_seed = 1
    local_edge = edge_strength[y0:y1, x0:x1]
    local_ok = work_oklab[y0:y1, x0:x1]

    for sy in range(step // 2, lh, step):
        for sx in range(step // 2, lw, step):
            # Snap seed inside a small window to the lowest edge_strength pixel inside mask
            wy0, wy1 = max(0, sy - 3), min(lh, sy + 4)
            wx0, wx1 = max(0, sx - 3), min(lw, sx + 4)
            win_mask = local_mask[wy0:wy1, wx0:wx1]
            if not np.any(win_mask):
                continue
            win_edge = np.where(win_mask, local_edge[wy0:wy1, wx0:wx1], np.inf)
            best_flat = int(np.argmin(win_edge))
            by, bx = divmod(best_flat, wx1 - wx0)
            markers[wy0 + by, wx0 + bx] = next_seed
            next_seed += 1

    n_seeds = next_seed - 1
    if n_seeds <= target_sub:
        return np.zeros((lh, lw), dtype=np.int32)

    # Build 3-channel edge-enhanced image for OpenCV watershed
    # Scale Oklab to uint8-like range where luminance & chroma gradients match smoothly
    ws_src = np.stack(
        [
            np.clip(local_ok[:, :, 0] * 255.0, 0, 255),
            np.clip((local_ok[:, :, 1] + 0.4) * 320.0, 0, 255),
            np.clip((local_ok[:, :, 2] + 0.4) * 320.0, 0, 255),
        ],
        axis=-1,
    ).astype(np.uint8)
    ws_bgr = cv2.cvtColor(ws_src, cv2.COLOR_RGB2BGR)

    # Run watershed (only pixels inside local_mask matter)
    ws_markers = markers.copy()
    ws_markers[~local_mask] = next_seed  # background marker
    cv2.watershed(ws_bgr, ws_markers)

    # Keep only seed labels 1..n_seeds inside local_mask; reassign watershed ridge (-1) to nearest valid
    sp_map = np.where((local_mask) & (ws_markers >= 1) & (ws_markers <= n_seeds), ws_markers, 0)
    if not np.any(sp_map > 0):
        return np.zeros((lh, lw), dtype=np.int32)
    if np.any(local_mask & (sp_map == 0)):
        from scipy import ndimage

        _, idxs = ndimage.distance_transform_edt(sp_map == 0, return_indices=True)
        sp_map = np.where(local_mask, sp_map[idxs[0], idxs[1]], 0)

    # Compute per-superpixel area and Oklab sum
    max_lbl = int(sp_map.max())
    sp_area = np.bincount(sp_map.ravel(), minlength=max_lbl + 1).astype(np.float64)
    sp_sum = np.zeros((max_lbl + 1, 3), dtype=np.float64)
    flat_sp = sp_map.ravel()
    flat_ok = local_ok.reshape(-1, 3)
    for ch in range(3):
        sp_sum[:, ch] = np.bincount(flat_sp, weights=flat_ok[:, ch], minlength=max_lbl + 1)

    alive = [i for i in range(1, max_lbl + 1) if sp_area[i] > 0]
    if len(alive) <= target_sub:
        return sp_map

    # Build RAG adjacency with boundary edge_strength sum and count
    adj_cnt: dict[tuple[int, int], int] = {}
    adj_edge: dict[tuple[int, int], float] = {}

    def _accum_edges(a_arr: np.ndarray, b_arr: np.ndarray, e_arr: np.ndarray) -> None:
        valid = (a_arr != b_arr) & (a_arr > 0) & (b_arr > 0)
        if not np.any(valid):
            return
        av = a_arr[valid]
        bv = b_arr[valid]
        ev = e_arr[valid]
        lo = np.minimum(av, bv)
        hi = np.maximum(av, bv)
        keys = lo.astype(np.int64) * (max_lbl + 1) + hi.astype(np.int64)
        uniq, inv = np.unique(keys, return_inverse=True)
        cnts = np.bincount(inv)
        esums = np.bincount(inv, weights=ev)
        for k_val, c_val, es_val in zip(uniq.tolist(), cnts.tolist(), esums.tolist()):
            u, v = divmod(int(k_val), max_lbl + 1)
            pair = (u, v)
            adj_cnt[pair] = adj_cnt.get(pair, 0) + int(c_val)
            adj_edge[pair] = adj_edge.get(pair, 0.0) + float(es_val)

    _accum_edges(sp_map[:-1, :], sp_map[1:, :], 0.5 * (local_edge[:-1, :] + local_edge[1:, :]))
    _accum_edges(sp_map[:, :-1], sp_map[:, 1:], 0.5 * (local_edge[:, :-1] + local_edge[:, 1:]))

    parent = list(range(max_lbl + 1))

    def find(x: int) -> int:
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x

    nbrs: dict[int, dict[int, list[float]]] = {i: {} for i in alive}
    for (u, v), cnt in adj_cnt.items():
        es = adj_edge[(u, v)]
        nbrs[u][v] = [float(cnt), float(es)]
        nbrs[v][u] = [float(cnt), float(es)]

    def merge_cost(u: int, v: int) -> float:
        au, av = sp_area[u], sp_area[v]
        mu = sp_sum[u] / max(au, 1.0)
        mv = sp_sum[v] / max(av, 1.0)
        d2 = float(np.sum((mu - mv) ** 2))
        ward = (au * av / max(au + av, 1.0)) * d2
        cnt, es = nbrs[u][v]
        mean_e = es / max(cnt, 1.0)
        # Penalize merges across strong continuous edges
        return ward * (1.0 + 3.5 * mean_e)

    heap: list[tuple[float, int, int, int, int]] = []
    ver = [0] * (max_lbl + 1)
    for (u, v) in adj_cnt:
        heapq.heappush(heap, (merge_cost(u, v), u, v, 0, 0))

    n_alive = len(alive)
    while n_alive > target_sub and heap:
        _, u, v, vu, vv = heapq.heappop(heap)
        ru, rv = find(u), find(v)
        if ru == rv or vu != ver[ru] or vv != ver[rv]:
            continue
        if rv not in nbrs[ru]:
            continue

        # Merge smaller into larger for balanced tree
        if sp_area[ru] < sp_area[rv]:
            ru, rv = rv, ru
        sp_area[ru] += sp_area[rv]
        sp_sum[ru] += sp_sum[rv]
        parent[rv] = ru
        ver[ru] += 1

        # Transfer neighbors from rv to ru
        del nbrs[ru][rv]
        for w_id, (c_vw, e_vw) in list(nbrs[rv].items()):
            rw = find(w_id)
            if rw == ru:
                continue
            nbrs[rw].pop(rv, None)
            if rw in nbrs[ru]:
                nbrs[ru][rw][0] += c_vw
                nbrs[ru][rw][1] += e_vw
                nbrs[rw][ru][0] = nbrs[ru][rw][0]
                nbrs[rw][ru][1] = nbrs[ru][rw][1]
            else:
                nbrs[ru][rw] = [c_vw, e_vw]
                nbrs[rw][ru] = [c_vw, e_vw]
        nbrs[rv].clear()
        n_alive -= 1

        for rw in nbrs[ru]:
            heapq.heappush(heap, (merge_cost(ru, rw), ru, rw, ver[ru], ver[rw]))

    # Relabel surviving superpixels inside mask
    lut = np.zeros(max_lbl + 1, dtype=np.int32)
    next_local = 1
    root_to_new: dict[int, int] = {}
    for i in range(1, max_lbl + 1):
        if sp_area[i] <= 0:
            continue
        r = find(i)
        if r not in root_to_new:
            root_to_new[r] = next_local
            next_local += 1
        lut[i] = root_to_new[r]

    result = lut[sp_map]
    result[~local_mask] = 0
    return result


def _subdivide_large_multitone_regions(
    id_map: np.ndarray,
    work_oklab: np.ndarray,
    edge_strength: np.ndarray,
    min_area: int,
    locked_ids: set[int] | None = None,
) -> np.ndarray:
    """Split huge multi-color open regions using edge-respecting watershed + Ward RAG."""
    h, w = id_map.shape
    total_px = h * w
    out = id_map.astype(np.int32, copy=True)
    next_id = int(out.max()) + 1
    locked = locked_ids or set()

    unique_ids, counts = np.unique(out, return_counts=True)
    min_focal_px = max(min_area * 4, int(total_px * 0.002))
    for rid, cnt in zip(unique_ids.tolist(), counts.tolist()):
        if rid == 0 or rid in locked or cnt < min_focal_px:
            continue
        area_frac = cnt / float(total_px)
        mask = out == rid
        pix_ok = work_oklab[mask]
        std_ok = float(np.linalg.norm(np.std(pix_ok, axis=0)))
        # Higher variance bar for smaller focal regions so solid shapes stay intact,
        # while multi-color subjects (e.g. robin breast + brown body, eyes, flower centers) split cleanly.
        if area_frac >= 0.018:
            if std_ok < 0.055:
                continue
            var_scale = max(0.75, min(2.0, std_ok / 0.085))
            target_sub = max(3, min(80, int(round(area_frac * 165.0 * var_scale))))
        elif area_frac >= 0.005:
            if std_ok < 0.075:
                continue
            target_sub = 3 if std_ok >= 0.10 else 2
        else:
            if std_ok < 0.095:
                continue
            target_sub = 2

        ys, xs = np.where(mask)
        y0, y1 = int(ys.min()), int(ys.max()) + 1
        x0, x1 = int(xs.min()), int(xs.max()) + 1
        sub_labels = _subdivide_single_region_watershed_rag(
            mask, work_oklab, edge_strength, min_area=min_area, target_sub=target_sub
        )
        max_sub = int(sub_labels.max())
        if max_sub <= 1:
            continue

        sub_view = out[y0:y1, x0:x1]
        for s_lbl in range(1, max_sub + 1):
            smask = sub_labels == s_lbl
            if not np.any(smask):
                continue
            n_cc, cc_map, _, _ = cv2.connectedComponentsWithStats(
                smask.astype(np.uint8), connectivity=4
            )
            for j in range(1, n_cc):
                sub_view[cc_map == j] = next_id
                next_id += 1

    return out


# ---------------------------------------------------------------------------
# Wave 1.3: Min-Heap Live-RAG Sliver & Small-Region Merger
# ---------------------------------------------------------------------------


def _build_region_adjacency(
    id_map: np.ndarray,
    edge_strength: np.ndarray | None = None,
) -> tuple[dict[int, dict[int, list[float]]], int]:
    """Build undirected adjacency map: adj[u][v] = [shared_border_px, edge_sum]."""
    max_id = int(id_map.max())
    adj: dict[int, dict[int, list[float]]] = {}

    def _add(a_arr: np.ndarray, b_arr: np.ndarray, e_arr: np.ndarray | None) -> None:
        valid = (a_arr != b_arr) & (a_arr > 0) & (b_arr > 0)
        if not np.any(valid):
            return
        av = a_arr[valid].astype(np.int64)
        bv = b_arr[valid].astype(np.int64)
        lo = np.minimum(av, bv)
        hi = np.maximum(av, bv)
        stride = max_id + 1
        keys = lo * stride + hi
        uniq, inv = np.unique(keys, return_inverse=True)
        cnts = np.bincount(inv)
        esums = (
            np.bincount(inv, weights=e_arr[valid])
            if e_arr is not None
            else np.zeros(len(uniq), dtype=np.float64)
        )
        for k_val, c_val, es_val in zip(uniq.tolist(), cnts.tolist(), esums.tolist()):
            u, v = divmod(int(k_val), stride)
            d_u = adj.setdefault(u, {})
            d_v = adj.setdefault(v, {})
            if v in d_u:
                d_u[v][0] += float(c_val)
                d_u[v][1] += float(es_val)
                d_v[u][0] = d_u[v][0]
                d_v[u][1] = d_u[v][1]
            else:
                d_u[v] = [float(c_val), float(es_val)]
                d_v[u] = [float(c_val), float(es_val)]

    e_h = 0.5 * (edge_strength[:-1, :] + edge_strength[1:, :]) if edge_strength is not None else None
    e_w = 0.5 * (edge_strength[:, :-1] + edge_strength[:, 1:]) if edge_strength is not None else None
    _add(id_map[:-1, :], id_map[1:, :], e_h)
    _add(id_map[:, :-1], id_map[:, 1:], e_w)
    return adj, max_id


def _merge_regions_live_rag(
    id_map: np.ndarray,
    ok_map: np.ndarray,
    edge_strength: np.ndarray,
    min_area: int,
    min_inscribed_r: float,
    max_regions: int,
    locked_ids: set[int] | None = None,
) -> np.ndarray:
    """Min-heap priority-queue live-RAG merger for small/sliver regions and max_regions cap.

    Merges smallest/thinnest regions first into the neighbor minimizing
    (Oklab distance - shared-border bonus + strong-edge penalty), updating live
    adjacency and region color stats after every merge. Never drops regions to 0.
    """
    out = id_map.astype(np.int32, copy=True)
    max_id = int(out.max())
    if max_id == 0:
        return out
    locked = locked_ids or set()

    flat_id = out.ravel()
    areas = np.bincount(flat_id, minlength=max_id + 1).astype(np.int64)
    ok_sum = np.zeros((max_id + 1, 3), dtype=np.float64)
    flat_ok = ok_map.reshape(-1, 3)
    for ch in range(3):
        ok_sum[:, ch] = np.bincount(flat_id, weights=flat_ok[:, ch], minlength=max_id + 1)

    alive_ids = [i for i in range(1, max_id + 1) if areas[i] > 0]
    if len(alive_ids) <= 1:
        return np.where(out > 0, 1, 0).astype(np.uint16)

    # Precompute inscribed radius for initial sliver prioritization
    from scipy import ndimage

    slices = ndimage.find_objects(out, max_label=max_id)
    inscr_r = np.zeros(max_id + 1, dtype=np.float32)
    for rid in alive_ids:
        sl = slices[rid - 1]
        if sl is None:
            continue
        crop = (out[sl] == rid).astype(np.uint8)
        pad = cv2.copyMakeBorder(crop, 1, 1, 1, 1, cv2.BORDER_CONSTANT, value=0)
        dt = cv2.distanceTransform(pad, cv2.DIST_L2, 3)
        inscr_r[rid] = float(dt.max())

    adj, _ = _build_region_adjacency(out, edge_strength=edge_strength)

    parent = list(range(max_id + 1))

    def find(x: int) -> int:
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x

    # Priority heap: (priority_tier, area, inscribed_r, rid, version)
    # tier 0: area < min_area or inscribed_r < min_inscribed_r (always merge first)
    # tier 1: valid region (only merge if alive_count > max_regions)
    ver = [0] * (max_id + 1)
    heap: list[tuple[int, int, float, int, int]] = []
    for rid in alive_ids:
        if rid in locked:
            continue
        is_small = areas[rid] < min_area or inscr_r[rid] < min_inscribed_r
        tier = 0 if is_small else 1
        heapq.heappush(heap, (tier, int(areas[rid]), float(inscr_r[rid]), rid, 0))

    alive_count = len(alive_ids)
    while heap and alive_count > 1:
        tier, a_pop, r_pop, rid, v_pop = heapq.heappop(heap)
        r = find(rid)
        if r != rid or r in locked or v_pop != ver[r]:
            continue
        still_small = areas[r] < min_area or inscr_r[r] < min_inscribed_r
        if not still_small and alive_count <= max_regions:
            break

        nbr_map = adj.get(r)
        if not nbr_map:
            continue

        # Choose neighbor minimizing Oklab distance - shared-border bonus + edge penalty
        my_ok = ok_sum[r] / max(float(areas[r]), 1.0)
        best_nb = -1
        best_score = float("inf")
        for nb_raw, (border_px, edge_s) in nbr_map.items():
            nb = find(nb_raw)
            if nb == r or nb in locked:
                continue
            nb_ok = ok_sum[nb] / max(float(areas[nb]), 1.0)
            ok_dist = float(np.linalg.norm(my_ok - nb_ok))
            mean_edge = edge_s / max(border_px, 1.0)
            border_bonus = min(0.06, border_px * 0.00045)
            score = ok_dist - border_bonus + 0.08 * mean_edge
            if score < best_score:
                best_score = score
                best_nb = nb

        if best_nb < 0:
            # Tiny sliver completely trapped inside the locked outer paper border -> absorb into border
            if still_small:
                locked_nbr = next((find(nb_raw) for nb_raw in nbr_map if find(nb_raw) in locked), -1)
                if locked_nbr >= 0:
                    parent[r] = locked_nbr
                    areas[locked_nbr] += areas[r]
                    ok_sum[locked_nbr] += ok_sum[r]
                    alive_count -= 1
                    adj[locked_nbr].pop(r, None)
                    adj[r].clear()
            continue

        # Merge r into best_nb (live stats & adjacency update)
        parent[r] = best_nb
        areas[best_nb] += areas[r]
        ok_sum[best_nb] += ok_sum[r]
        inscr_r[best_nb] = max(inscr_r[best_nb], inscr_r[r])
        ver[best_nb] += 1
        alive_count -= 1

        dest_nbrs = adj.setdefault(best_nb, {})
        dest_nbrs.pop(r, None)
        for w_raw, (b_rw, e_rw) in list(nbr_map.items()):
            rw = find(w_raw)
            if rw == best_nb:
                continue
            w_map = adj.setdefault(rw, {})
            w_map.pop(r, None)
            if rw in dest_nbrs:
                dest_nbrs[rw][0] += b_rw
                dest_nbrs[rw][1] += e_rw
                w_map[best_nb][0] = dest_nbrs[rw][0]
                w_map[best_nb][1] = dest_nbrs[rw][1]
            else:
                dest_nbrs[rw] = [b_rw, e_rw]
                w_map[best_nb] = [b_rw, e_rw]
        adj[r].clear()

        nb_small = areas[best_nb] < min_area or inscr_r[best_nb] < min_inscribed_r
        heapq.heappush(
            heap,
            (0 if nb_small else 1, int(areas[best_nb]), float(inscr_r[best_nb]), best_nb, ver[best_nb]),
        )

    # Apply union-find mapping and compact IDs contiguously 1..N
    lut = np.zeros(max_id + 1, dtype=np.int32)
    root_to_new: dict[int, int] = {}
    next_new = 1
    for i in alive_ids:
        rt = find(i)
        if rt not in root_to_new:
            root_to_new[rt] = next_new
            next_new += 1
        lut[i] = root_to_new[rt]
    return lut[out].astype(np.uint16)


# ---------------------------------------------------------------------------
# Wave 1.3: Interior-Eroded Trimmed-Median Color Sampling
# ---------------------------------------------------------------------------


def _sample_region_colors(
    id_map: np.ndarray,
    raw_rgb: np.ndarray,
    clean_ink: np.ndarray | None = None,
) -> tuple[list[int], np.ndarray, np.ndarray]:
    """Sample each region's true RGB from interior-eroded masks on raw RGB via trimmed median.

    Returns (region_ids, reg_rgb_float32, reg_areas_int64).
    """
    from scipy import ndimage

    max_id = int(id_map.max())
    slices = ndimage.find_objects(id_map, max_label=max_id)
    k_erode = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3))

    region_ids: list[int] = []
    rgb_list: list[np.ndarray] = []
    area_list: list[int] = []

    for rid in range(1, max_id + 1):
        sl = slices[rid - 1]
        if sl is None:
            continue
        local_mask = (id_map[sl] == rid).astype(np.uint8)
        area = int(local_mask.sum())
        if area == 0:
            continue

        # 1px erosion for smaller regions, 2px for larger ones; fall back if empty
        iters = 2 if area >= 1500 else 1
        eroded = cv2.erode(local_mask, k_erode, iterations=iters)
        sample_mask = eroded > 0 if np.any(eroded > 0) else (local_mask > 0)
        if clean_ink is not None:
            sample_count = int(np.count_nonzero(sample_mask))
            non_ink = sample_mask & (~clean_ink[sl])
            if int(np.count_nonzero(non_ink)) >= max(4, int(0.25 * sample_count)):
                sample_mask = non_ink
            else:
                full_non_ink = (local_mask > 0) & (~clean_ink[sl])
                if int(np.count_nonzero(full_non_ink)) >= 4:
                    sample_mask = full_non_ink

        pix = raw_rgb[sl][sample_mask].astype(np.float32)
        if pix.shape[0] >= 12:
            luma = 0.299 * pix[:, 0] + 0.587 * pix[:, 1] + 0.114 * pix[:, 2]
            lo, hi = np.percentile(luma, [10.0, 90.0])
            kept = (luma >= lo) & (luma <= hi)
            if np.any(kept):
                pix = pix[kept]
        med_rgb = np.median(pix, axis=0).astype(np.float32)
        region_ids.append(rid)
        rgb_list.append(med_rgb)
        area_list.append(area)

    if not region_ids:
        raise ValueError("Segmentation produced 0 paintable regions")

    return region_ids, np.stack(rgb_list, axis=0), np.array(area_list, dtype=np.int64)


# ---------------------------------------------------------------------------
# Wave 1.3: Post-Assignment Same-Color Neighbor Consolidation
# ---------------------------------------------------------------------------


def _consolidate_same_color_neighbors(
    id_map: np.ndarray,
    reg_rgb: np.ndarray,
    reg_areas: np.ndarray,
    centers_rgb: np.ndarray,
    centers_lab: np.ndarray,
    assignments: np.ndarray,
    edge_strength: np.ndarray,
    strong_edge_thresh: float = 0.46,
    reassign_de_budget: float = 7.5,
    locked_ids: set[int] | None = None,
) -> tuple[np.ndarray, np.ndarray]:
    """Consolidate adjacent regions sharing the same target palette swatch.

    - If shared border mean edge_strength < strong_edge_thresh: merge them in id_map.
    - If separated by a strong structural outline: optionally reassign the smaller
      region to its 2nd-closest swatch ONLY if within `reassign_de_budget` CIEDE2000
      AND it strictly reduces same-color neighbor conflicts.
    """
    out = id_map.astype(np.int32, copy=True)
    n_reg = len(assignments)
    if n_reg <= 1:
        return out.astype(np.uint16), assignments.copy()
    locked = locked_ids or set()

    # Map region_id (1..n_reg) -> assignment index (0..K-1)
    pal = np.zeros(n_reg + 1, dtype=np.int32)
    areas = np.zeros(n_reg + 1, dtype=np.int64)
    for i in range(n_reg):
        pal[i + 1] = int(assignments[i])
        areas[i + 1] = int(reg_areas[i])

    reg_labs = rgb_to_lab_f32(reg_rgb)
    adj, max_id = _build_region_adjacency(out, edge_strength=edge_strength)

    # Phase A: Merge same-color pairs NOT separated by a strong ink contour
    parent = list(range(max_id + 1))

    def find(x: int) -> int:
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x

    to_merge: list[tuple[int, int]] = []
    for u, nbr_map in adj.items():
        if u > n_reg or u in locked:
            continue
        for v, (border_px, edge_s) in nbr_map.items():
            if v <= u or v > n_reg or v in locked:
                continue
            if pal[u] != pal[v]:
                continue
            mean_e = edge_s / max(border_px, 1.0)
            if mean_e < strong_edge_thresh:
                to_merge.append((u, v))

    for u, v in to_merge:
        ru, rv = find(u), find(v)
        if ru == rv:
            continue
        if areas[ru] < areas[rv]:
            ru, rv = rv, ru
        parent[rv] = ru
        areas[ru] += areas[rv]

    if to_merge:
        lut = np.zeros(max_id + 1, dtype=np.int32)
        root_to_new: dict[int, int] = {}
        new_assign_list: list[int] = []
        new_areas_list: list[int] = []
        new_labs_list: list[np.ndarray] = []
        new_locked: set[int] = set()
        next_new = 1
        for rid in range(1, max_id + 1):
            rt = find(rid)
            if rt not in root_to_new:
                root_to_new[rt] = next_new
                if rt in locked:
                    new_locked.add(next_new)
                new_assign_list.append(int(pal[rt]))
                new_areas_list.append(int(areas[rt]))
                new_labs_list.append(reg_labs[rt - 1])
                next_new += 1
            lut[rid] = root_to_new[rt]
        out = lut[out]
        new_assign = np.array(new_assign_list, dtype=np.int32)
        new_areas = np.array(new_areas_list, dtype=np.int64)
        new_labs = np.stack(new_labs_list, axis=0)
    else:
        new_assign = assignments.copy().astype(np.int32)
        new_areas = reg_areas.copy().astype(np.int64)
        new_labs = reg_labs
        new_locked = locked

    # Phase B: For remaining strong-outline same-color pairs, test 2nd-closest swatch
    n_pal = centers_lab.shape[0]
    if n_pal >= 2:
        adj2, _ = _build_region_adjacency(out, edge_strength=None)
        n_cur = len(new_assign)
        # Precompute per-region conflict count
        def _conflicts(r_idx: int, p_val: int) -> int:
            rid = r_idx + 1
            nbrs = adj2.get(rid)
            if not nbrs:
                return 0
            return sum(1 for nb in nbrs if 1 <= nb <= n_cur and int(new_assign[nb - 1]) == p_val)

        # Process smaller regions first
        order = np.argsort(new_areas)
        for r_idx in order.tolist():
            if (r_idx + 1) in new_locked:
                continue
            cur_p = int(new_assign[r_idx])
            cur_conf = _conflicts(r_idx, cur_p)
            if cur_conf == 0:
                continue
            des = ciede2000(new_labs[r_idx][None, :], centers_lab)
            cur_de = float(des[cur_p])
            # Consider 2nd-closest swatch within tight ΔE00 budget
            rank = np.argsort(des)
            alt_p = int(rank[1]) if int(rank[0]) == cur_p else int(rank[0])
            if float(des[alt_p]) - cur_de <= reassign_de_budget:
                alt_conf = _conflicts(r_idx, alt_p)
                if alt_conf < cur_conf:
                    new_assign[r_idx] = alt_p

    return out.astype(np.uint16), new_assign


# ---------------------------------------------------------------------------
# Wave 2.3: Planar Boundary Graph + Corner-Preserving Chaikin + 2x AA Lineart
# ---------------------------------------------------------------------------


def _extract_boundary_chains(
    id_map: np.ndarray,
) -> list[tuple[np.ndarray, bool]]:
    """Extract maximal boundary polylines (vertex coords [N, 2] as (x, y)) and is_closed flag.

    Operates on the exact crack grid (H+1, W+1) separating distinct region IDs.
    """
    h, w = id_map.shape
    # Horizontal crack edges separating (y-1, x) and (y, x)
    edges_h = id_map[:-1, :] != id_map[1:, :]  # (H-1, W), vertex row y+1, cols x -> x+1
    # Vertical crack edges separating (y, x-1) and (y, x)
    edges_v = id_map[:, :-1] != id_map[:, 1:]  # (H, W-1), vertex col x+1, rows y -> y+1

    hy, hx = np.where(edges_h)
    vy, vx = np.where(edges_v)
    if hy.size == 0 and vy.size == 0:
        return []

    adj: dict[int, list[int]] = {}
    stride = w + 1

    def _link(u: int, v: int) -> None:
        adj.setdefault(u, []).append(v)
        adj.setdefault(v, []).append(u)

    for y, x in zip(hy.tolist(), hx.tolist()):
        u = (y + 1) * stride + x
        v = (y + 1) * stride + (x + 1)
        _link(u, v)
    for y, x in zip(vy.tolist(), vx.tolist()):
        u = y * stride + (x + 1)
        v = (y + 1) * stride + (x + 1)
        _link(u, v)

    visited_edges: set[tuple[int, int]] = set()

    def _edge_key(u: int, v: int) -> tuple[int, int]:
        return (u, v) if u < v else (v, u)

    def _walk(start: int, nxt: int) -> tuple[list[int], bool]:
        chain = [start, nxt]
        visited_edges.add(_edge_key(start, nxt))
        prev, cur = start, nxt
        while len(adj[cur]) == 2:
            n0, n1 = adj[cur]
            cand = n1 if n0 == prev else n0
            ek = _edge_key(cur, cand)
            if ek in visited_edges:
                return chain, (cand == start)
            visited_edges.add(ek)
            chain.append(cand)
            prev, cur = cur, cand
        return chain, False

    chains: list[tuple[np.ndarray, bool]] = []
    # First trace open chains starting at junctions / border endpoints (degree != 2)
    for node, nbrs in adj.items():
        if len(nbrs) == 2:
            continue
        for nb in nbrs:
            if _edge_key(node, nb) not in visited_edges:
                seq, closed = _walk(node, nb)
                if len(seq) >= 2:
                    pts = np.array([[v % stride, v // stride] for v in seq], dtype=np.float32)
                    chains.append((pts, closed))

    # Then trace any remaining pure closed loops (all degree 2)
    for node, nbrs in adj.items():
        for nb in nbrs:
            if _edge_key(node, nb) not in visited_edges:
                seq, closed = _walk(node, nb)
                if len(seq) >= 3:
                    pts = np.array([[v % stride, v // stride] for v in seq], dtype=np.float32)
                    chains.append((pts, True))

    return chains


def _chaikin_smooth_chain(
    pts: np.ndarray,
    closed: bool,
    iterations: int = 2,
    corner_deg: float = 65.0,
    simplify_eps: float = 0.95,
) -> np.ndarray:
    """Simplify pixel staircases then apply corner-preserving Chaikin subdivision."""
    cur = pts.astype(np.float32, copy=False)
    if cur.shape[0] < 3:
        return cur

    # Pre-simplify 4-connected crack staircases so diagonal contours aren't trapped as 90° corners
    if simplify_eps > 0.0 and cur.shape[0] >= 4:
        work = cur[:-1] if (closed and np.allclose(cur[0], cur[-1])) else cur
        if work.shape[0] >= 3:
            approx = cv2.approxPolyDP(
                work.reshape(-1, 1, 2), epsilon=simplify_eps, closed=closed
            ).reshape(-1, 2)
            if approx.shape[0] >= (3 if closed else 2):
                if closed:
                    cur = np.vstack([approx, approx[0:1]]).astype(np.float32)
                else:
                    # Keep exact pinned endpoints
                    approx[0] = cur[0]
                    approx[-1] = cur[-1]
                    cur = approx.astype(np.float32)

    if cur.shape[0] < 3:
        return cur
    cos_thresh = math.cos(math.radians(corner_deg))

    for _ in range(iterations):
        n = cur.shape[0]
        if n < 3:
            break
        if closed:
            # Drop duplicate closing vertex if present
            if n > 3 and np.allclose(cur[0], cur[-1]):
                cur = cur[:-1]
                n = cur.shape[0]
            out_pts: list[np.ndarray] = []
            for i in range(n):
                p0 = cur[(i - 1) % n]
                p1 = cur[i]
                p2 = cur[(i + 1) % n]
                v1 = p1 - p0
                v2 = p2 - p1
                l1 = float(np.linalg.norm(v1))
                l2 = float(np.linalg.norm(v2))
                is_corner = False
                if l1 > 1e-4 and l2 > 1e-4:
                    cos_a = float(np.dot(v1, v2) / (l1 * l2))
                    is_corner = cos_a < cos_thresh
                if is_corner:
                    out_pts.append(p1)
                    out_pts.append(0.25 * p1 + 0.75 * p2)
                else:
                    out_pts.append(0.75 * p1 + 0.25 * p2)
                    out_pts.append(0.25 * p1 + 0.75 * p2)
            out_pts.append(out_pts[0])
            cur = np.stack(out_pts, axis=0).astype(np.float32)
        else:
            out_pts = [cur[0]]  # pin start
            for i in range(n - 1):
                p_a = cur[i]
                p_b = cur[i + 1]
                if i > 0:
                    v1 = p_a - cur[i - 1]
                    v2 = p_b - p_a
                    l1 = float(np.linalg.norm(v1))
                    l2 = float(np.linalg.norm(v2))
                    if l1 > 1e-4 and l2 > 1e-4 and float(np.dot(v1, v2) / (l1 * l2)) < cos_thresh:
                        out_pts.append(p_a)
                        out_pts.append(0.25 * p_a + 0.75 * p_b)
                        continue
                out_pts.append(0.75 * p_a + 0.25 * p_b)
                out_pts.append(0.25 * p_a + 0.75 * p_b)
            out_pts.append(cur[-1])  # pin end
            cur = np.stack(out_pts, axis=0).astype(np.float32)
    return cur


def _render_smooth_lineart(
    id_map: np.ndarray,
    edge_strength: np.ndarray,
    clean_ink: np.ndarray,
) -> np.ndarray:
    """Render 2x supersampled anti-aliased lineart.png from the planar boundary graph.

    - Chains anchored on artist ink are pinned (no double-lining ghosting) and drawn ~2.0px.
    - Un-inked tonal splits are staircase-simplified + Chaikin-smoothed and drawn ~1.5px.
    - Rendered at 2x supersampling then box-downsampled with cv2.INTER_AREA.
    """
    h, w = id_map.shape
    chains = _extract_boundary_chains(id_map)

    alpha_hi = np.zeros((h * 2, w * 2), dtype=np.uint8)
    ink_f = clean_ink.astype(np.float32)

    for pts, closed in chains:
        # Sample ink/edge confidence at vertices for 3-tier visual hierarchy
        xs = np.clip(np.round(pts[:, 0] - 0.5).astype(np.int32), 0, w - 1)
        ys = np.clip(np.round(pts[:, 1] - 0.5).astype(np.int32), 0, h - 1)
        mean_ink = float(np.mean(ink_f[ys, xs]))
        mean_edge = float(np.mean(edge_strength[ys, xs]))

        if mean_ink >= 0.25:
            # Tier 1a: Artist ink outline (pinned, crisp dark espresso)
            draw_pts = pts
            thickness_hi = 3
            intensity = 240
        elif mean_edge >= 0.46:
            # Tier 1b: Strong structural edge (Chaikin-smoothed, medium espresso)
            draw_pts = _chaikin_smooth_chain(pts, closed=closed, iterations=2)
            thickness_hi = 2
            intensity = 170
        else:
            # Tier 1c: Soft un-inked tonal split (Chaikin-smoothed, subtle guide)
            draw_pts = _chaikin_smooth_chain(pts, closed=closed, iterations=2)
            thickness_hi = 2
            intensity = 82

        # Center crack coordinates between adjacent pixel centers before 2x scaling
        poly = np.round((draw_pts - 0.5) * 2.0).astype(np.int32).reshape(-1, 1, 2)
        cv2.polylines(
            alpha_hi,
            [poly],
            isClosed=closed,
            color=intensity,
            thickness=thickness_hi,
            lineType=cv2.LINE_AA,
        )

    # Box-downsample 2x -> 1x for silky AA and crisp mipmap stability
    alpha_1x = cv2.resize(alpha_hi, (w, h), interpolation=cv2.INTER_AREA)

    # Tier 1: Reinforce genuine artist ink tightly along final region boundaries
    bnd_mask = np.zeros((h, w), dtype=np.uint8)
    bnd_mask[:-1, :] |= (id_map[:-1, :] != id_map[1:, :]).astype(np.uint8)
    bnd_mask[1:, :] |= (id_map[:-1, :] != id_map[1:, :]).astype(np.uint8)
    bnd_mask[:, :-1] |= (id_map[:, :-1] != id_map[:, 1:]).astype(np.uint8)
    bnd_mask[:, 1:] |= (id_map[:, :-1] != id_map[:, 1:]).astype(np.uint8)
    bnd_band = cv2.dilate(bnd_mask, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3))) > 0

    ink_soft = np.where(
        clean_ink & bnd_band,
        np.clip(edge_strength * 1.1, 0.72, 0.96),
        0.0,
    ).astype(np.float32)
    ink_soft = cv2.GaussianBlur(ink_soft, (3, 3), 0.55)
    bnd_ink_u8 = np.clip(np.round(ink_soft * 232.0), 0, 232).astype(np.uint8)

    # Tier 2: Delicate interior illustration detail (lower opacity than region borders)
    interior_ink = clean_ink & (~bnd_band)
    scale = max(0.6, min(h, w) / 900.0)
    min_interior_area = max(14, int(round(14 * scale * scale)))
    num_cc, cc_labels, stats, _ = cv2.connectedComponentsWithStats(
        interior_ink.astype(np.uint8), connectivity=8
    )
    if num_cc > 1:
        cc_areas = stats[:, cv2.CC_STAT_AREA]
        edge_sums = np.bincount(
            cc_labels.ravel(),
            weights=edge_strength.ravel(),
            minlength=num_cc,
        )
        cc_mean_edge = np.divide(
            edge_sums,
            np.maximum(cc_areas, 1),
            out=np.zeros(num_cc, dtype=np.float64),
            where=cc_areas > 0,
        )
        keep_lut = (cc_areas >= min_interior_area) | ((cc_areas >= 4) & (cc_mean_edge >= 0.55))
        keep_lut[0] = False
        interior_keep = keep_lut[cc_labels]
    else:
        interior_keep = np.zeros((h, w), dtype=bool)

    interior_soft = np.where(
        interior_keep,
        np.clip(edge_strength * 0.68, 0.36, 0.62),
        0.0,
    ).astype(np.float32)
    interior_soft = cv2.GaussianBlur(interior_soft, (3, 3), 0.45)
    interior_u8 = np.clip(np.round(interior_soft * 255.0), 0, 158).astype(np.uint8)

    alpha_final = np.maximum(np.maximum(alpha_1x, bnd_ink_u8), interior_u8)

    lineart_rgba = np.zeros((h, w, 4), dtype=np.uint8)
    lineart_rgba[:, :, 0] = INK_RGB[0]
    lineart_rgba[:, :, 1] = INK_RGB[1]
    lineart_rgba[:, :, 2] = INK_RGB[2]
    lineart_rgba[:, :, 3] = alpha_final
    return lineart_rgba


# ---------------------------------------------------------------------------
# Region Metadata & Palette Extraction
# ---------------------------------------------------------------------------


def _build_region_records_and_seeds(
    id_map: np.ndarray,
    raw_rgb: np.ndarray,
    assignments: np.ndarray,
) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    """Build schema-compliant region metadata (including neighbors & layer_idx) and seeds."""
    from scipy import ndimage

    h, w = id_map.shape
    max_id = int(id_map.max())
    adj, _ = _build_region_adjacency(id_map, edge_strength=None)
    slices = ndimage.find_objects(id_map, max_label=max_id)

    reg_records: list[dict[str, Any]] = []
    seeds: list[dict[str, Any]] = []

    for rid in range(1, max_id + 1):
        sl = slices[rid - 1]
        if sl is None:
            continue
        ys_local, xs_local = np.where(id_map[sl] == rid)
        area = int(ys_local.size)
        if area == 0:
            continue
        y0, x0 = int(sl[0].start), int(sl[1].start)
        y1, x1 = int(sl[0].stop), int(sl[1].stop)

        # Exact Pole of Inaccessibility via Euclidean distance transform
        crop = (id_map[sl] == rid).astype(np.uint8)
        pad = cv2.copyMakeBorder(crop, 1, 1, 1, 1, cv2.BORDER_CONSTANT, value=0)
        dt = cv2.distanceTransform(pad, cv2.DIST_L2, 5)[1:-1, 1:-1]
        _, max_val, _, max_loc = cv2.minMaxLoc(dt)
        cx = x0 + int(max_loc[0])
        cy = y0 + int(max_loc[1])

        pix_rgb = raw_rgb[sl][ys_local, xs_local].astype(np.float32) / 255.0
        mean_luma = float(
            np.mean(0.299 * pix_rgb[:, 0] + 0.587 * pix_rgb[:, 1] + 0.114 * pix_rgb[:, 2])
        )
        neighbors = sorted(int(nb) for nb in adj.get(rid, {}).keys() if nb != rid and nb >= 1)
        target_idx = int(assignments[rid - 1]) + 1

        reg_records.append(
            {
                "id": rid,
                "target_palette_idx": target_idx,
                "layer": 0,
                "layer_idx": 0,
                "area_px": area,
                "centroid_uv": [
                    round(float(np.clip(cx / float(w), 0.0, 1.0)), 5),
                    round(float(np.clip(cy / float(h), 0.0, 1.0)), 5),
                ],
                "bbox_uv": [
                    round(x0 / float(w), 5),
                    round(y0 / float(h), 5),
                    round(x1 / float(w), 5),
                    round(y1 / float(h), 5),
                ],
                "inscribed_radius_px": round(max(0.5, float(max_val)), 2),
                "canonical_luma": round(mean_luma, 4),
                "neighbors": neighbors,
                "echo_config": None,
            }
        )
        seeds.append({"id": rid, "layer": 0, "x": cx, "y": cy})

    return reg_records, seeds


def _run_illustrated_pipeline_arrays(
    rgb: np.ndarray,
    cfg: IllustratedCanvasConfig,
) -> tuple[np.ndarray, np.ndarray, dict[str, Any], list[dict[str, Any]], np.ndarray]:
    """Run the full v2 pipeline in memory and return arrays + metadata for reuse by inspector/QA."""
    # Wave 2.1: Continuous edge-strength & ink confidence map
    edge_strength, ink_barrier, clean_ink = extract_edge_and_ink(
        rgb, ink_l_thresh=cfg.ink_l_thresh, ink_adaptive_c=cfg.ink_adaptive_c
    )

    # Wave 2.2: 2-pass edge-preserving smoothing on a WORKING copy only (never mutate master rgb)
    work_rgb = cv2.bilateralFilter(rgb, d=9, sigmaColor=42, sigmaSpace=42)
    work_rgb = cv2.bilateralFilter(work_rgb, d=7, sigmaColor=28, sigmaSpace=28)
    work_oklab = rgb_to_oklab(work_rgb)

    # Detect outer white/cream paper vignette border and isolate it with its own locked ID
    outer_border_mask = _detect_outer_paper_border(rgb, edge_strength, cfg.tan_paper_border)

    # Initial connected components on non-ink pixels, immediately sealed watertight
    _, cc_map = cv2.connectedComponents((~ink_barrier).astype(np.uint8), connectivity=4)
    id_map = _fill_zero_pixels_nearest(cc_map.astype(np.int32))
    locked_ids: set[int] = set()
    if np.any(outer_border_mask):
        locked_border_id = int(id_map.max()) + 1
        id_map[outer_border_mask] = locked_border_id
        locked_ids.add(locked_border_id)

    # Hybrid superpixel/watershed + edge-aware Ward RAG subdivision of large multi-tone regions
    id_map = _subdivide_large_multitone_regions(
        id_map,
        work_oklab,
        edge_strength,
        min_area=cfg.min_region_area,
        locked_ids=locked_ids,
    )
    id_map = _fill_zero_pixels_nearest(id_map)

    # Wave 1.3: Min-heap live-RAG merger for small/sliver regions and max_regions cap
    id_map_u16 = _merge_regions_live_rag(
        id_map,
        work_oklab,
        edge_strength,
        min_area=cfg.min_region_area,
        min_inscribed_r=cfg.min_inscribed_radius,
        max_regions=cfg.max_regions,
        locked_ids=locked_ids,
    )
    locked_ids_u16: set[int] = set()
    if np.any(outer_border_mask):
        locked_ids_u16.add(int(id_map_u16[outer_border_mask][0]))

    # Wave 1.3: Interior-eroded trimmed-median color sampling on RAW rgb (no Telea inpainting!)
    _, reg_rgb, reg_areas = _sample_region_colors(id_map_u16, rgb, clean_ink=clean_ink)

    # Wave 1.1: Deterministic weighted K-Means++ in Oklab + hierarchical CIEDE2000 dedup + OKLCH sort
    centers_rgb, _, centers_lab, assignments = cluster_palette_oklab(
        reg_rgb,
        reg_areas,
        target_colors=cfg.target_colors,
        min_delta_e=cfg.min_palette_delta_e,
        seed=42,
    )

    # Wave 1.3: Post-assignment same-color neighbor consolidation
    id_map_u16, assignments = _consolidate_same_color_neighbors(
        id_map_u16,
        reg_rgb,
        reg_areas,
        centers_rgb,
        centers_lab,
        assignments,
        edge_strength=edge_strength,
        locked_ids=locked_ids_u16,
    )

    # Compact unused palette swatches if consolidation eliminated any
    used = sorted(set(int(v) for v in assignments))
    if len(used) < centers_rgb.shape[0]:
        centers_rgb = centers_rgb[used]
        remap_p = {old: new for new, old in enumerate(used)}
        assignments = np.array([remap_p[int(v)] for v in assignments], dtype=np.int32)

    palette = build_palette_entries(centers_rgb)
    regions, seeds = _build_region_records_and_seeds(id_map_u16, rgb, assignments)

    # Wave 2.3: 2x supersampled smooth-contour anti-aliased lineart
    lineart_rgba = _render_smooth_lineart(id_map_u16, edge_strength, clean_ink)

    difficulty_tier = DIFFICULTY_TO_TIER.get(cfg.difficulty, 2)
    meta: dict[str, Any] = {
        "schema_version": 1,
        "pipeline_version": PIPELINE_VERSION,
        "canvas_id": cfg.canvas_id,
        "title": cfg.title,
        "subtitle": cfg.subtitle,
        "pack_id": cfg.pack_id,
        "category": cfg.category,
        "difficulty": cfg.difficulty,
        "difficulty_tier": difficulty_tier,
        "is_ftue": False,
        "has_art_color": True,
        "tier": 1,
        "width": int(rgb.shape[1]),
        "height": int(rgb.shape[0]),
        "layer_count": 1,
        "region_count": len(regions),
        "palette": palette,
        "regions": regions,
    }
    return id_map_u16, lineart_rgba, meta, seeds, edge_strength


def process_illustrated_canvas(
    image_path: Path,
    out_dir: Path,
    cfg: IllustratedCanvasConfig,
) -> dict[str, Any]:
    """Run the full-color illustrated pipeline v2 and write a complete canvas bundle."""
    img = Image.open(image_path).convert("RGB")
    rgb = _resize_portrait_cover(np.array(img, dtype=np.uint8), cfg.target_width, cfg.target_height)

    id_map_u16, lineart_rgba, meta, seeds, _ = _run_illustrated_pipeline_arrays(rgb, cfg)

    out_dir.mkdir(parents=True, exist_ok=True)

    # 1. lineart.png (2x supersampled AA smooth-contour dark espresso ink)
    Image.fromarray(lineart_rgba, mode="RGBA").save(out_dir / "lineart.png", format="PNG")

    # 2. id_map.png (watertight 16-bit RG-encoded region IDs)
    Image.fromarray(encode_id_map_rgba(id_map_u16), mode="RGBA").save(
        out_dir / "id_map.png", format="PNG"
    )

    # 3. art_color.webp (pristine full-color master artwork)
    Image.fromarray(rgb, mode="RGB").save(
        out_dir / "art_color.webp", format="WEBP", quality=92
    )

    # 4. thumb.webp (pristine full-color 3:4 portrait gallery thumbnail)
    thumb_resized = Image.fromarray(rgb, mode="RGB").resize((512, 682), Image.Resampling.LANCZOS)
    thumb_resized.save(out_dir / "thumb.webp", format="WEBP", quality=90)

    # 5. meta.json + seeds.json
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
        "region_count": len(meta["regions"]),
        "color_count": len(meta["palette"]),
        "pipeline_version": PIPELINE_VERSION,
        "meta_sha256": sha256,
    }
