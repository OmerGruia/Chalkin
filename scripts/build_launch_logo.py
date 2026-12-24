"""The launch picture without its paper, so the splash can also be dark at night."""
from pathlib import Path
import numpy as np
from PIL import Image

D = Path(__file__).resolve().parent.parent / "client-godot/assets/splash"
a = np.asarray(Image.open(D / "launch_splash.png").convert("RGB")).astype(float)
dist = np.abs(a - a[4, 4]).max(axis=2)
t = np.clip((dist - 5) / 22, 0, 1)
alpha = t * t * (3 - 2 * t)
# Only the drawing: transition_manager.gd (LOGO_CROP) knows where it sits in the 512 px square.
Image.fromarray(np.dstack([a, alpha * 255]).round().astype("uint8"), "RGBA").crop((166, 144, 350, 328)).save(D / "launch_logo.png", optimize=True)
