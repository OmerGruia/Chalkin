"""Pole-of-inaccessibility label placement for segmented regions."""

from __future__ import annotations

from dataclasses import dataclass
import cv2
import numpy as np


@dataclass(frozen=True)
class RegionGeometry:
    """Geometric properties for a single segmented region."""

    region_id: int
    centroid_uv: list[float]
    inscribed_radius_px: float
    area_px: int


def compute_region_geometry(
    id_map: np.ndarray,
    region_id: int,
    bbox: tuple[int, int, int, int] | None = None,
) -> RegionGeometry:
    """Compute pole-of-inaccessibility centroid_uv and inscribed_radius_px.

    Args:
        id_map: 2D integer array of region IDs (0 = ink/exterior).
        region_id: Target region ID (>= 1).
        bbox: Optional (x, y, w, h) bounding box to speed up distance transform.

    Returns:
        RegionGeometry with centroid_uv in [0, 1]^2, inscribed_radius_px > 0, and area_px.
    """
    h, w = id_map.shape
    if bbox is None:
        ys, xs = np.where(id_map == region_id)
        if ys.size == 0:
            raise ValueError(f"Region {region_id} has 0 pixels")
        x0, y0 = int(xs.min()), int(ys.min())
        x1, y1 = int(xs.max()) + 1, int(ys.max()) + 1
    else:
        bx, by, bw, bh = bbox
        x0, y0 = bx, by
        x1, y1 = bx + bw, by + bh

    sub_mask = (id_map[y0:y1, x0:x1] == region_id).astype(np.uint8)
    area_px = int(np.count_nonzero(sub_mask))
    if area_px == 0:
        raise ValueError(f"Region {region_id} has 0 pixels in bbox")

    # Pad by 1px of zeros so image boundaries also act as region boundaries.
    padded = np.pad(sub_mask, pad_width=1, mode="constant", constant_values=0)
    dist = cv2.distanceTransform(padded, cv2.DIST_L2, 5)
    max_val = float(dist.max())
    py, px = np.unravel_index(int(np.argmax(dist)), dist.shape)

    cx = x0 + (int(px) - 1)
    cy = y0 + (int(py) - 1)

    centroid_u = float(np.clip((cx + 0.5) / w, 0.0, 1.0))
    centroid_v = float(np.clip((cy + 0.5) / h, 0.0, 1.0))

    return RegionGeometry(
        region_id=region_id,
        centroid_uv=[centroid_u, centroid_v],
        inscribed_radius_px=max_val,
        area_px=area_px,
    )
