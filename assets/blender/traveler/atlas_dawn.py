import math

import numpy as np
from PIL import Image


BANDS = {"head": (10, 420), "capelet": (440, 590), "robe": (610, 950)}
PALETTE = dict(cream="FCECD5", lavender="A28995", boot="73584A", ink="5B4136",
               gold="E4AC55", gold_light="FFF5CF", amber="D59749", edge="735241", sun="FFCE64")


def _rgb(code):
    return np.array(list(bytes.fromhex(code)), dtype=np.float32)


def _fade(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def _soft(x):
    return np.exp(-x * x)


def _strip(part, t, c, h):
    canvas = np.empty((t.size, c.size, 3), dtype=np.float32)
    canvas[:] = _rgb("FDF3E5" if part == "head" else PALETTE["cream"])

    def wash(code, opacity):
        canvas[:] += (_rgb(code) - canvas) * opacity[..., None]

    def line(distance, radius, code, opacity=1):
        wash(code, opacity * _fade(1.5 - np.abs(distance) / radius))

    def star(x, y):
        u, v = np.abs(x), np.abs(y)
        for size, color in ((1, "BC803D"), (.80, "F5C370"), (.63, "FFE2A1"), (.49, "FFFEF6")):
            distance = u + v + 5.2 * u * v / size
            wash(color, _fade(.5 + (size - distance) * 22))

    if part == "head":
        z = np.cos(math.pi * t)
        r = np.sin(math.pi * t)
        front = r * c
        side = r * h
        inner = front - .574 - .19 * z
        outer = front - .392 - .155 * z
        wash("FCE8D1", .79 * _fade(.5 - inner * 14))
        wash("FFFDF5", .36 * _soft((z - .32) / .53))
        wash("E4BBAA", .48 * _fade((-z - .32 - .26 * front + .19 * side ** 2) * 9))
        wash("D8A794", .26 * _soft((inner + .046) / .082))
        wash("FFF9EC", .76 * _soft((inner + .099) / .052))
        line(inner, .019, "A88169", .96)
        line(outer, .018, "C49B82", .91)
        crown = np.maximum(z, 0)
        sweep = outer + (.65 - .13 * z ** 4 - .15 * crown - .5 * crown ** 8) * np.abs(side)
        line(sweep, .016, "C49B82", .78 * _fade((z + .95) * 14) * _fade(np.abs(side) * 7))
        for level, rise in ((-.103, .73), (-.55, .48)):
            curve = z - level - rise * (1 + c)
            line(curve, .022, "C9A38F", .63 * _fade(-c * 5))
        return canvas

    d = np.arctan2(np.abs(h), np.abs(c))
    cape = part == "capelet"
    fold = d - 1.12 + .24 * t
    wash("FFE7C7", .29 * t + .24 * h ** 2)
    wash("EDBC9E", .62 * _fade(1 - t * (3.8 if cape else 2.8)))
    wash("FFFEF8", (.53 if cape else .35) * _soft((d - .49 + .21 * t) / .36))
    wash("EAB99B", (.24 + .21 * (1 - t)) * _soft(fold / (.11 + .21 * t)) * _fade(1 + fold * 38))
    wash("FFFBF0", .5 * _soft((fold + .09) / .13))
    if cape:
        back = np.maximum(-c, 0)
        border = .795 + .048 * back ** 4 - .043 * np.minimum(d, .9) * back
        width = .016
    else:
        border = .899 + .012 * h ** 2
        width = .009
        seam = d * (.34 + .66 * t)
        taper = _fade((.819 - t) * 45)
        line(seam, .054, "E2AA72", .48 * taper)
        line(seam, .034, "9E622A", taper)
        line(seam, .021, "FFD06E", taper)
        line(seam, .009, "FFF4C6", taper)

    band = (t - border) / (1 - border)
    wash("FFE5A9", _fade(band * 55))
    wash("DFA051", _fade(band * 18) * (.17 + .29 * h ** 2 + .13 * np.cos(12 * d)))
    line(t - border, width, "CF9246")
    line(band - .167, .075, "FFF8DB", .94)
    line(band - .70, .27, "FFEFBD", .51)
    line(t - .997, width * 1.16, PALETTE["edge"])
    if cape:
        line(d, .045, "D4955B", .69 * (c > 0))
        line(d, .021, "885432", c > 0)
        star(np.where(c < 0, d / .276, 4), (t * (1 - .42 * np.abs(h)) - .405) / .36)
    else:
        star(d / .185, (t - .785) / .185)
        for dx, dy, radius in ((-.28, .055, .036), (-.19, .155, .050), (.055, .210, .054)):
            u, v = (d - .84) * 1.56, border - t
            length = math.hypot(dx, dy)
            along = ((u * dx + v * dy) / length ** 2 - .02) / .98
            profile = np.sin(math.pi * np.clip(along, 0, 1)).clip(0) ** .72
            across = (v * dx - u * dy) / length - .014 * profile
            mask = (along > 0) & (along < 1)
            line(across, radius * profile + .0001, "D3984A", mask)
            line(across - .005 * profile, .50 * radius * profile + .0001, "FFE39E", mask)
    return canvas


def paint(out_path):
    scale = 3
    x = (np.arange(1024 * scale, dtype=np.float32)[None, :] + .5) / scale
    a = ((x - 10) / 1004 - .25) * math.tau
    c, h = np.cos(a), np.sin(a)
    atlas = np.empty((1024, 1024, 3), dtype=np.float32)
    atlas[:] = _rgb(PALETTE["cream"])
    for part, (top, bottom) in BANDS.items():
        for start in range(top - 10, bottom + 10, 24):
            end = min(start + 24, bottom + 10)
            y = start + (np.arange((end - start) * scale, dtype=np.float32)[:, None] + .5) / scale
            t = np.clip((y - top) / (bottom - top), 0, 1)
            strip = _strip(part, t, c, h)
            atlas[start:end] = strip.reshape(end - start, scale, 1024, scale, 3).mean((1, 3))

    rng = np.random.default_rng(731)
    for n, strength in ((28, .85), (154, .65), (468, .78), (1024, .92)):
        noise = Image.fromarray(rng.standard_normal((n, n), dtype=np.float32))
        grain = noise.resize((1024, 1024), Image.Resampling.BICUBIC)
        atlas += np.asarray(grain)[:, :, None] * strength
    atlas[:, :20] = atlas[:, 1004:]
    for i, code in enumerate(PALETTE.values()):
        atlas[964:, i * 112:(i + 1) * 112] = _rgb(code)
    Image.fromarray(np.clip(atlas + .5, 0, 255).astype(np.uint8)).save(out_path, format="PNG")
