import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from crop_art_border import border_box  # noqa: E402


def test_border_is_cut_and_proportions_kept():
    im = Image.new("RGB", (900, 1200), (243, 243, 243))
    im.paste((90, 60, 40), (30, 40, 870, 1165))
    left, top, right, bottom = border_box(im)
    assert left >= 38 and top >= 48 and right <= 862 and bottom <= 1157
    assert abs((right - left) / (bottom - top) - 0.75) < 0.005


def test_full_scene_is_left_alone():
    im = Image.new("RGB", (900, 1200), (90, 60, 40))
    im.paste((250, 250, 250), (0, 0, 900, 200))  # a pale sky is not a border
    assert border_box(im) is None
