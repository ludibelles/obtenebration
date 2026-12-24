#!/usr/bin/env python3
"""Draw the smoke textures the resource paints its shadows with (textures/*.png).

    python3 tools/make_textures.py        (needs numpy and Pillow)

All pictures are made from code, so they belong to this resource. They are white with an
alpha channel: the colour comes from the draw call (client/core/draw.lua).

  wisp.png   a soft strip: full in the middle, fading to nothing at both edges and both ends.
             Used for halos, thin strands and the long rising wisps.
  smoke.png  the same strip with billowing edges and churning density inside.
             Used for a column of darkness.
  limb.png   smoke.png with a dense spine laid over its middle and flattened into one picture:
             the body of a tentacle. The game draws one strip where it used to draw two.
  puff.png   a round cloud: solid in the middle, with a billowing edge that fades out.
             Drawn facing the camera to give the Shroud of Night a heart nothing shows through.

u runs across the strip, v along it. The strip looks the same whichever end is up, so it does
not matter which way a renderer counts v.
"""
import os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'textures')


def smooth(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3.0 - 2.0 * x)


def value_noise(w, h, fx, fy, rng):
    """Smooth random values: fx cells across, fy cells along."""
    grid = rng.random((fy + 2, fx + 2))
    ys = np.linspace(0, fy, h, endpoint=False)
    xs = np.linspace(0, fx, w, endpoint=False)
    yi, xi = ys.astype(int), xs.astype(int)
    yf, xf = smooth(ys - yi)[:, None], smooth(xs - xi)[None, :]
    a, b = grid[yi][:, xi], grid[yi][:, xi + 1]
    c, d = grid[yi + 1][:, xi], grid[yi + 1][:, xi + 1]
    return (a * (1 - xf) + b * xf) * (1 - yf) + (c * (1 - xf) + d * xf) * yf


def fbm(w, h, fx, fy, octaves, rng):
    total, amp, norm = np.zeros((h, w)), 1.0, 0.0
    for _ in range(octaves):
        total += amp * value_noise(w, h, fx, fy, rng)
        norm += amp
        amp *= 0.5
        fx, fy = fx * 2, fy * 2
    return total / norm


def ends(h, part):
    v = np.linspace(0.0, 1.0, h)
    return (smooth(v / part) * smooth((1.0 - v) / part))[:, None]


def save(alpha, name):
    h, w = alpha.shape
    img = np.zeros((h, w, 4), dtype=np.uint8)
    img[..., :3] = 255
    img[..., 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(img, 'RGBA').save(os.path.join(OUT, name), optimize=True)
    print('%-10s %dx%d' % (name, w, h))


def wisp():
    w, h = 64, 256
    u = np.abs(np.linspace(-1.0, 1.0, w))[None, :]
    a = ((1.0 - u) ** 1.7) * ends(h, 0.14)
    save(a, 'wisp.png')
    return a


def smoke():
    w, h = 128, 512
    rng = np.random.default_rng(1897)
    u = np.linspace(-1.0, 1.0, w)[None, :]
    # the strand wanders a little inside the strip, and its edge billows in and out
    wander = (value_noise(1, h, 1, 3, rng) - 0.5) * 0.26
    billow = 0.66 + 0.26 * fbm(1, h, 1, 5, 2, rng)
    body = smooth(np.clip((1.0 - np.abs(u - wander) / billow) * 1.08, 0.0, 1.0))
    # the edge is eaten away in places, so it frays instead of ending in a clean line
    fray = fbm(w, h, 5, 16, 3, rng)
    body = np.clip(body * 1.25 - (1.0 - body) * fray * 1.1, 0.0, 1.0)
    # denser and thinner patches inside, stretched along the strip
    churn = np.clip(0.52 + 0.80 * fbm(w, h, 2, 7, 4, rng), 0.0, 1.0)
    a = body * churn * ends(h, 0.10)
    save(a, 'smoke.png')
    return a


def puff():
    n = 256
    rng = np.random.default_rng(1666)
    y, x = np.mgrid[-1.0:1.0:n * 1j, -1.0:1.0:n * 1j]
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)
    # the rim billows: its radius changes round the circle (a sum of a few slow waves)
    rim = 0.80 + 0.045 * np.sin(ang * 3.0 + 0.6) + 0.035 * np.sin(ang * 5.0 + 2.1) + 0.02 * np.sin(ang * 9.0 + 4.0)
    body = smooth((rim - r) / 0.30)
    # the outer part is eaten away in places; the middle stays solid
    fray = fbm(n, n, 6, 6, 3, rng)
    edge = smooth((r - 0.42) / 0.35)
    save(np.clip(body * (1.0 - edge * fray * 0.9) * 1.15, 0.0, 1.0), 'puff.png')


def limb(wisp_a, smoke_a):
    """The body of a tentacle: the frayed strip and, over its middle 60 %, a dense soft spine.
    Blended the way the game would blend the two strips drawn one over the other (the body at
    the opacity of Config.Draw.smoke as shipped, 235 of 255; the spine at 0.85)."""
    h, w = smoke_a.shape
    v = np.linspace(0.0, wisp_a.shape[0] - 1.0, h)
    v0 = np.floor(v).astype(int)
    v1 = np.minimum(v0 + 1, wisp_a.shape[0] - 1)
    rows = wisp_a[v0] * (1.0 - (v - v0))[:, None] + wisp_a[v1] * (v - v0)[:, None]
    u = np.linspace(-1.0, 1.0, w) / 0.6
    x = (np.clip(u, -1.0, 1.0) + 1.0) * 0.5 * (wisp_a.shape[1] - 1.0)
    x0 = np.floor(x).astype(int)
    x1 = np.minimum(x0 + 1, wisp_a.shape[1] - 1)
    spine = (rows[:, x0] * (1.0 - (x - x0))[None, :] + rows[:, x1] * (x - x0)[None, :]) * (np.abs(u) <= 1.0)[None, :]
    body = 235.0 / 255.0
    both = 1.0 - (1.0 - smoke_a * body) * (1.0 - spine * 0.85)
    save(both, 'limb.png')             # the body's opacity is IN the picture: the renderer draws it at 1.0


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    limb(wisp(), smoke())
    puff()
