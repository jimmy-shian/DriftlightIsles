import math


BANDS = {"head": (10, 420), "capelet": (440, 590), "robe": (610, 950)}
PALETTE = dict(cream="FDF6E9", lavender="514F3F", boot="805D45", ink="5B4136",
               gold="C69C61", gold_light="FFF0C7", amber="C49360", edge="70503B", sun="FFD67C")
SWATCHES = dict(sage_cloak="AEB276", sage_cape="71836B", leather="A47750",
                leather_dark="684631", brass="D5A761", scarf_base="F5DEB8", scarf_fold="C6A57F")


def paint(out_path):
    import numpy as np
    from PIL import Image

    def rgb(code):
        return np.array(list(bytes.fromhex(code)), dtype=np.float32)

    def fade(v):
        v = np.clip(v, 0, 1)
        return v * v * (3 - 2 * v)

    def wash(code, alpha):
        canvas[:] += (rgb(code) - canvas) * np.asarray(alpha)[..., None]

    def line(distance, radius, code, opacity=1):
        wash(code, opacity * fade(1.5 - abs(distance) / radius))

    def sprig(u, v):
        stem = .44 * u + .018 * u ** 2
        line(v - stem, 1.45, thread, fade(u + 1) * fade(23 - u))
        for start, dx, dy in ((13, 23, 2), (15, 6, 29), (20, 21, 23)):
            du = u - start
            dv = v - (.44 * start + .018 * start ** 2)
            p = np.clip((du * dx + dv * dy) / (dx * dx + dy * dy), 0, 1)
            width = np.sin(math.pi * p).clip(0) ** .78
            cross = (du * dy - dv * dx) / math.hypot(dx, dy)
            line(cross - width, 4.2 * width + .001, thread, (p > 0) & (p < 1))

    def hood():
        z = np.cos(math.pi * t)
        front = c * np.sin(math.pi * t)
        rim = front - .595 - .155 * z
        wash("FBEAD7", fade(.5 - 9 * rim))
        wash("E3C9BB", .77 * fade((-z - .32 - .19 * front) * 3))
        wash("E1AE91", .32 * np.exp(-((rim + .05) / .10) ** 2))
        line(rim, .017, "A88169", .82)
        line(front - .31 - .13 * z, .016, "C49B82", .78 * fade((.97 - z) * 12))
        for level, rise in ((-.09, .65), (-.54, .49)):
            line(z - level - rise * (1 + c), .018, "C9A38F", .38 * fade(-c * 4))

    def cloth(cape):
        d = np.arcsin(abs(s))
        wash("495C4E", .29 * fade(1 - t * 2.1))
        fold = d - 1.05 + .15 * t
        wash("535645", .19 * np.exp(-(fold / .16) ** 2))
        wash("FFF2CA", .13 * np.exp(-((fold + .33) / .31) ** 2))
        line(fold, .012, "655640", .28)
        border = .80 if cape else .916
        hem = (t - border) * height
        wash("FBE6C1", fade(hem + .5))
        line(hem, 1.9, "77583E", .87)
        line(hem - 5, 2.4, "FFF5D9", .64)
        line((1 - t) * height, 4, PALETTE["edge"])
        count = 52 if cape else 72
        phase = (a * count / math.tau + .5) % 1 - .5
        stitch = np.maximum(abs(phase) - .26, 0) * 1004 / count
        radius, opacity = (1.35, .68) if cape else (1.65, .82)
        line(np.hypot(stitch, hem + 13 + .9 * np.sin(17 * a)), radius, thread, opacity)
        if cape:
            line(d, .025, PALETTE["edge"], .8 * (c > 0))
            return

        front = abs(x - 261) * (.34 + .66 * t)
        panel = front - 9 - np.maximum(0, 12 - abs(hem + 13) * .75)
        line(panel, 2, "795D42", .8)
        wash(thread, fade(.5 - panel))
        u = front / 10
        w = abs(hem + 13) / 21
        diamond = u + w + 1.25 * u * w
        wash("867453", fade((1.05 - diamond) * 10))
        glint = fade((.52 - u - w - 2.5 * u * w) * 14)
        wash(thread, glint)
        wash("B19F71", .67 * glint * fade(hem + 13.5))

        back = abs(x - 763)
        v = hem + 69
        u = back / 31
        w = abs(v) / 49
        star = np.minimum(u + 3.9 * w, w + 3.9 * u)
        wash(thread, fade((1.07 - star) * 10))
        wash("B19F71", .67 * fade((.93 - star) * 10) * (u > w) * ((x - 763) * v > 0))
        wash("B19F71", .67 * fade((.93 - star) * 10) * (u <= w) * ((x - 763) * v < 0))
        line(np.hypot(back - 14, abs(v) - 20), 2, thread)
        sprig(back - 20, -hem - 28)
        sprig(abs(x - 261) - 82, -hem - 19)

    thread = "FFEDCA"
    x = np.arange(1024, dtype=np.float32)[None, :] + .5
    a = (x - 261) * (math.tau / 1004)
    c, s = np.cos(a), np.sin(a)
    atlas = np.empty((1024, 1024, 3), dtype=np.float32)
    rng = np.random.default_rng(392)
    for part, (top, bottom) in BANDS.items():
        height = bottom - top
        y = np.arange(top - 10, bottom + 10, dtype=np.float32)[:, None] + .5
        t = np.clip((y - top) / height, 0, 1)
        canvas = atlas[top - 10:bottom + 10]
        if part == "head":
            canvas[:] = rgb(PALETTE["cream"])
            hood()
        else:
            canvas[:] = rgb(SWATCHES["sage_cape" if part == "capelet" else "sage_cloak"])
            cloth(part == "capelet")
        for size, strength in ((53, 3.1), (15, 1.7), (4, 1.3), (2, 1.6), (1, 1.5)):
            noise = rng.standard_normal((len(y) // size + 2, 1004 // size), dtype=np.float32)
            field = Image.fromarray(np.pad(noise, ((0, 0), (2, 2)), mode="wrap"))
            box = (2, 0, field.width - 2, field.height)
            grain = field.resize((1004, len(y)), Image.Resampling.BICUBIC, box=box)
            canvas[:, 10:1014] += np.asarray(grain)[..., None] * strength * (.55 if part == "head" else 1)
        canvas[:, :10] = canvas[:, 1004:1014]
        canvas[:, 1014:] = canvas[:, 10:20]

    atlas[952:] = rgb(PALETTE["cream"])
    for colors, rows in ((SWATCHES, slice(952, 964)), (PALETTE, slice(964, None))):
        for i, code in enumerate(colors.values()):
            atlas[rows, i * 112:(i + 1) * 112] = rgb(code)
    Image.fromarray(np.clip(atlas + .5, 0, 255).astype("uint8")).save(out_path, "PNG")
