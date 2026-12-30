import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw


BANDS = {"head": (10, 420), "capelet": (440, 590), "robe": (610, 950)}
PALETTE = dict(cream="FDF6E9", lavender="9D8FA9", boot="73584A", ink="5B4136",
               gold="E9BC73", gold_light="FFF3CC", amber="CE8F47", edge="735241", sun="FFCF74")
SWATCHES = dict(indigo="3F476B", indigo_dark="2D3452", indigo_light="5A638A", pearl="F5EBD8")


def rgb(code):
    return tuple(bytes.fromhex(code))


def fade(v):
    v = np.clip(v, 0, 1)
    return v * v * (3 - 2 * v)


def base():
    atlas = np.full((1024, 1024, 3), rgb(PALETTE["cream"]), dtype=np.float32)
    a = (np.arange(1024, dtype=np.float32)[None, :] + .5 - 261) * (math.tau / 1004)
    c = np.cos(a)
    d = np.arccos(c)
    back = math.pi - d

    def wash(code, alpha):
        canvas[:] += (np.array(rgb(code), dtype=np.float32) - canvas) * alpha[..., None]

    def line(dist, width, code, opacity=1):
        wash(code, opacity * fade(width + .65 - np.abs(dist)))

    for part, (top, bottom) in BANDS.items():
        y = np.arange(top - 10, bottom + 10, dtype=np.float32)[:, None] + .5
        t = np.clip((y - top) / (bottom - top), 0, 1)
        canvas = atlas[top - 10:bottom + 10]
        if part == "head":
            z = np.cos(t * math.pi)
            front = np.sin(t * math.pi) * c
            rim = front - .574 - .19 * z
            wash("FBE6D0", .63 * fade(.5 - rim * 12))
            wash("FFFEF8", .42 * np.exp(-((z - .27) / .58) ** 2))
            wash("E2B9A8", .53 * fade((-z - .39 + .18 * front + .16 * (1 - c * c)) * 10))
            wash("DDB6A2", .38 * np.exp(-((rim + .045) / .062) ** 2))
            wash("FFFBF3", .76 * np.exp(-((rim + .097) / .051) ** 2))
            line(rim * 115, 2.1, "A88169", .95)
            line((front - .39 - .15 * z) * 115, 1.95, "C49B82", .92)
            for level, lift in ((-.07, .68), (-.51, .45)):
                line((z - level - lift * (1 + c)) * 128, 2.35, "C9A38F", .69 * fade(-c * 4))
            continue

        cape = part == "capelet"
        canvas[:] = rgb(SWATCHES["indigo"])
        wash(SWATCHES["indigo_dark"], .88 * (1 - t) ** 2 + .12 * t)
        wash(SWATCHES["indigo_light"], (.14 + .12 * np.cos(8 * a)) * t)
        fold = np.sin(5 * a + .14 * np.sin(2 * a) * t)
        wash("222841", .38 * np.exp(-(fold / (.13 + .23 * t)) ** 2) * (1 - t) * fade(d * 4) * fade(back * 4))
        if cape:
            trim = 518 + 10 * np.cos(8 * a) + 30 * np.exp(-(back / .22) ** 2) - 21 * np.exp(-(d / .34) ** 2)
            line(y - 453, 9, "C99869")
            line(y - 453, 6.5, "F8D8A0")
            line(y - 455, 2, "FFF2D2")
            line(y - 470, 1.3, "252B48", .75)
        else:
            trim = 911 + 13 * np.cos(12 * a) + 6 * np.cos(6 * a)
            trim -= 37 * np.exp(-(back / .165) ** 2)
            trim += 5 * np.exp(-(d / .13) ** 2)
            for center, height, radius in ((back, 808, 48), (d - .88, 819, 30)):
                wash("FFCA7D", .14 * np.exp(-((center * 170 / radius) ** 2 + ((y - height) / radius) ** 2)))
            panel = d * 1004 / math.tau - (73 - 13 * (1 - t) ** 2)
            panel += 56 * (1 - fade(t / .27))
            wash("242840", .52 * fade((9 - panel) / 8))
            wash("FFF4E4", fade(.5 - panel))
            wash("E7BBA0", .42 * np.exp(-((panel + 6) / 9) ** 2))
            wash("FFFCF5", .63 * np.exp(-(d / .28) ** 2) * fade(-panel / 6))
            line(panel, 3.1, "AF7950")
            line(panel, 2.1, "FFDB99")
            line(panel + 1, .8, "FFF5DA")
            line(panel + 10, .85, "DAAB82", .68)

        v = y - trim
        wash("F6E3CE", fade(v + .5))
        wash("FFFAEF", .85 * fade(v / 14) * (.76 + .24 * np.cos(16 * a)))
        wash("DCA88B", .38 * fade(v / 4) * np.exp(-((v - 8) / 6) ** 2))
        line(v, 3 if cape else 6, "A87452")
        line(v - .5, 2 if cape else 4.5, "F4CA8B")
        line(v + 1, 1.1, "FFF1CC")
        line(v - (16 if cape else 12), .9, "D39E73", .7)
        line(y - bottom + 5, 1.6, "C89468")
        line(y - bottom + 8, 1.2, "FFE8B6")
    return atlas


def ornaments(atlas):
    scale = 3
    region = Image.fromarray(atlas[430:952].astype("uint8")).resize((1024 * scale, 522 * scale), Image.Resampling.BICUBIC)
    draw = ImageDraw.Draw(region)

    def point(x, y):
        return round(x * scale), round((y - 430) * scale)

    def path(points, color, width=1):
        draw.line([point(*p) for p in points], fill=rgb(color), width=round(scale * width), joint="curve")

    def fill(points, color):
        draw.polygon([point(*p) for p in points], fill=rgb(color))

    def dot(x, y, r, color="FFE3A1"):
        draw.ellipse([point(x-r, y-r), point(x+r, y+r)], fill=rgb(color))

    def star(x, y, w, h, n=4):
        for size, code in ((1, "B67942"), (.91, "FFDB90"), (.62, "FFF4CF")):
            pts = []
            for i in range(n * 2):
                angle = math.pi * i / n
                radius = (.26 if n == 4 else .38) if i % 2 else (.74 if i % 4 == 2 and n == 8 else 1)
                pts.append((x + w * size * radius * math.sin(angle), y - h * size * radius * math.cos(angle)))
            fill(pts, code)
            if size == .91:
                for i in range(0, n * 2, 2):
                    fill([(x, y), pts[i], pts[i+1]], "EDAE59")
        dot(x, y, min(w, h) * .12, "FFFFF5")

    def moon(x, y, w, h, angle):
        def arc(radius, offset, start, end):
            for theta in np.linspace(start, end, 100):
                u, v = radius * math.cos(theta), radius * math.sin(theta) + offset
                yield (x + w * (u * math.cos(angle) - v * math.sin(angle)),
                       y + h * (v * math.cos(angle) + u * math.sin(angle)))
        for radius, code in ((1.04, "AF774C"), (1, "FFDC91"), (.89, "FFE9B1")):
            inner = .83
            shift = .43
            v = (inner ** 2 - radius ** 2 - shift ** 2) / (2 * shift)
            start = math.asin(v / radius)
            stop = math.asin((v + shift) / inner)
            fill([*arc(radius, 0, start, math.pi - start), *arc(inner, -shift, math.pi - stop, stop)], code)

    for side in (-1, 1):
        for offset, y, w, h in ((109, 496, 15, 24), (213, 500, 26, 36)):
            x = 261 + side * offset
            star(x, y, w, h)
            for sign in (-1, 1):
                curve = [(x + sign * (round(w / 2) + 19 * t), y + 1 - 6 * math.sin(t * math.pi) - 4 * t)
                         for t in np.linspace(0, 1, 25)]
                path(curve, "EAC183", 1.3)
                dot(*curve[-1], 1.9)
                if offset == 109:
                    star(x + sign * 34, 484, 3.5, 6)
        for center in (261, 763):
            for offset in (42, 157):
                x = center + side * offset
                for sign in (-1, 1):
                    path([(x + sign * 27 * t, 548 + 8 * math.sin(math.pi * t)) for t in np.linspace(0, 1, 30)], "DFAF7E", 1.4)
                    dot(x + sign * 27, 548, 2, "E8BB8C")
        x = 261 + side * 178
        orbit_m = [(x + 48 * math.cos(t), 806 + 52 * math.sin(t)) for t in np.linspace(0, math.tau, 96)]
        path(orbit_m, "FFE0A0", 2.15)
        for ang in (.45, 1.55, 2.75, 4.15, 5.45):
            dot(x + 48 * math.cos(ang), 806 + 52 * math.sin(ang), 2.7)
        moon(x, 806, 35, 39, -side * .58)
        dot(x - side * 8, 756, 2.0)
        dot(x + side * 18, 856, 2.0)
        star(x + side * 44, 816, 7, 11)
        star(x - side * 18, 758, 5, 8)
        star(x + side * 10, 796, 6, 9)
        for dx, y in ((30, 781), (46, 815), (30, 847)):
            dot(261 + side * dx, y, 1.5, "F1C482")
        for dx, y, size in ((95, 853, 8), (204, 832, 9)):
            star(763 + side * dx, y, size, size * 1.55)
        def stem(t):
            return 261 + side * (10 + 45 * math.sin(t * 1.43)), 895 - 61 * t ** 1.65
        path([stem(t) for t in np.linspace(0, 1, 60)], "CC904E", 1.45)
        for t in np.linspace(.13, .9, 7):
            x, y = stem(t)
            for sign in (-1, 1):
                angle = t * 1.44 + sign * .58
                dx, dy = side * math.cos(angle), -math.sin(angle)
                leaf = [(x + 15 * u * dx + k * 3 * dy * math.sin(math.pi * u),
                         y + 17 * u * dy - k * 3 * dx * math.sin(math.pi * u))
                        for k in (1, -1) for u in np.linspace(0, 1, 12)[::k]]
                fill(leaf, "E8AC63" if sign > 0 else "F1C482")
                path([(x, y), (x + 12 * dx, y + 14 * dy)], "FFE5AB", .8)

    star(261, 815, 35, 47, 8)
    for y in (758, 874, 922):
        star(261, y, 6 if y != 922 else 14, 10 if y != 922 else 21)
    orbit = [(763 + 61 * math.cos(t), 802 + 69 * math.sin(t)) for t in np.linspace(-.35, math.pi + .35, 85)]
    path(orbit, "FFE0A0", 2.25)
    for i in (8, 25):
        dot(*orbit[i], 2.8)
        dot(*orbit[-1-i], 2.8)
    moon(763, 808, 34, 39, .42)
    path([(763, 729), (763, 793)], "FFE2A4", 2.4)
    star(763, 765, 10, 15)
    star(763, 793, 8, 11)
    for size, code in ((1, "A5724C"), (.92, "FFDA99"), (.76, "FFF4DA")):
        fill([(763, 912 - 36 * size), (763 + 22 * size, 912), (763, 912 + 32 * size), (763 - 22 * size, 912)], code)
    star(763, 913, 17, 25)
    atlas[430:952] = np.asarray(region.resize((1024, 522), Image.Resampling.LANCZOS))


def paint(out_path):
    atlas = base()
    ornaments(atlas)
    rng = np.random.default_rng(39205)
    for pitch, strength in ((48, 2.7), (16, 1.8), (5, 1.3), (2, 1.7), (1, 1.45)):
        noise = rng.standard_normal((round(952 / pitch), round(1004 / pitch)), dtype=np.float32)
        grain = Image.fromarray(np.pad(noise, ((0, 0), (2, 2)), mode="wrap"))
        field = np.asarray(grain.resize((1004, 952), Image.Resampling.BICUBIC, box=(2, 0, grain.width - 2, grain.height)))
        field = field * strength
        field[:430] *= .56
        atlas[:952, 10:1014] += field[..., None]
    atlas[:952, :10] = atlas[:952, 1004:1014]
    atlas[:952, 1014:] = atlas[:952, 10:20]
    atlas[952:] = rgb(PALETTE["cream"])
    for colors, rows in ((SWATCHES, slice(952, 964)), (PALETTE, slice(964, None))):
        for i, code in enumerate(colors.values()):
            atlas[rows, i * 112:(i + 1) * 112] = rgb(code)
    Image.fromarray(np.clip(atlas + .5, 0, 255).astype("uint8")).save(out_path, "PNG")


if __name__ == "__main__":
    target = Path(__file__).resolve().parents[3] / "game/assets/models/traveler/traveler_starlight.png"
    paint(target)
    with Image.open(target) as result:
        print(target.name, result.size, result.mode)
