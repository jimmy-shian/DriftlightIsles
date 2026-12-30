import math
import os
import sys

import numpy as np
import OpenImageIO as oiio

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT = os.path.join(ROOT, "game", "assets", "ui", "sandstone", "glyphs")
SIZE = 256
GRID = SIZE * 2
INK = np.array((0x2F, 0x2B, 0x27)) / 255
CREAM = np.array((0xF3, 0xE2, 0xBF)) / 255
AXIS = (np.arange(GRID) + 0.5) * 100 / GRID
X, Y = np.meshgrid(AXIS, AXIS)


def segment(a, b):
    ax, ay, bx, by = *a, *b
    dx, dy = bx - ax, by - ay
    t = np.clip(((X - ax) * dx + (Y - ay) * dy) / max(dx * dx + dy * dy, 1e-9), 0, 1)
    return np.hypot(X - ax - dx * t, Y - ay - dy * t)


def stroke(points, width):
    return np.minimum.reduce([segment(a, b) for a, b in zip(points, points[1:])]) - width * 0.5


def curve(points, closed=False, steps=10):
    result = []
    count = len(points)
    for i in range(count if closed else count - 1):
        p = [points[(i + k) % count] if closed else points[min(max(i + k, 0), count - 1)] for k in (-1, 0, 1, 2)]
        for s in range(steps):
            t = s / steps
            result.append(tuple(0.5 * (2 * p[1][k] + (p[2][k] - p[0][k]) * t + (2 * p[0][k] - 5 * p[1][k] + 4 * p[2][k] - p[3][k]) * t * t + (3 * p[1][k] - p[0][k] - 3 * p[2][k] + p[3][k]) * t ** 3) for k in range(2)))
    result.append(points[0] if closed else points[-1])
    return result


def taper(points, widths):
    line, wide = [], []
    path = curve(points, steps=48)
    for i, at in enumerate(path):
        t = i / 48
        k = min(int(t), len(widths) - 2)
        line.append(at)
        wide.append(widths[k] + (widths[k + 1] - widths[k]) * (t - k))
    return np.minimum.reduce([np.hypot(X - a[0], Y - a[1]) - w * 0.5 for a, w in zip(line, wide)])


def poly(points, round_=0.0):
    near = np.full_like(X, 1e9)
    inside = np.zeros_like(X, dtype=bool)
    for a, b in zip(points, points[1:] + points[:1]):
        near = np.minimum(near, segment(a, b))
        if a[1] != b[1]:
            cross = (a[1] > Y) != (b[1] > Y)
            inside ^= cross & (X < (b[0] - a[0]) * (Y - a[1]) / (b[1] - a[1]) + a[0])
    return np.where(inside, -near, near) - round_


def circle(x, y, r):
    return np.hypot(X - x, Y - y) - r


def line(field, width):
    return np.abs(field) - width * 0.5


def join(*fields):
    return np.minimum.reduce(fields)


def cut(field, *holes):
    for hole in holes:
        field = np.maximum(field, -hole)
    return field


def mirror(points, middle=50.0):
    return [(2 * middle - x, y) for x, y in points]


def both(make, points, *rest):
    return join(make(points, *rest), make(mirror(points), *rest))


def spin(points, angle, pivot):
    c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    return [(pivot[0] + (x - pivot[0]) * c - (y - pivot[1]) * s, pivot[1] + (x - pivot[0]) * s + (y - pivot[1]) * c) for x, y in points]


def arrow(tip, tail, shaft=9.0, head=17.0, length=19.0):
    dx, dy = tail[0] - tip[0], tail[1] - tip[1]
    size = math.hypot(dx, dy)
    u, v = (dx / size, dy / size), (-dy / size, dx / size)
    at = lambda along, across: (tip[0] + u[0] * along + v[0] * across, tip[1] + u[1] * along + v[1] * across)
    h = shaft * 0.5 - 1.0
    return poly([at(1.5, 0), at(length, head - 1.5), at(length - 2, h), at(size - 1, h), at(size - 1, -h), at(length - 2, -h), at(length, -head + 1.5)], 1.2)


def cloud(x, y, size=1.0):
    lobes = [(-26, 0, 17), (26, 0, 17), (1, -1.5, 23.5), (0, 6.5, 16.5)]
    return join(*[circle(x + a * size, y + b * size, r * size) for a, b, r in lobes])


def box(x0, y0, x1, y1, round_=0.0):
    return poly([(x0 + round_, y0 + round_), (x1 - round_, y0 + round_), (x1 - round_, y1 - round_), (x0 + round_, y1 - round_)], round_)


def wave(y, x0, x1, rise=3.6, turns=2.0, width=6.0):
    steps = 48
    return stroke([(x0 + (x1 - x0) * i / steps, y - math.sin(i / steps * turns * math.tau) * rise) for i in range(steps + 1)], width)


def arc(x, y, r, start, end):
    return [(x + math.cos(math.radians(start + (end - start) * i / 40)) * r, y + math.sin(math.radians(start + (end - start) * i / 40)) * r) for i in range(41)]


FEATHERS = [
    [(562, 122), (592, 141), (628, 162), (668, 180), (702, 202), (722, 232), (720, 260), (698, 276), (668, 277), (642, 270)],
    [(562, 122), (560, 148), (575, 172), (600, 190), (628, 201)],
    [(568, 180), (574, 205), (592, 222), (622, 233), (655, 236)],
    [(594, 234), (600, 250), (620, 261), (645, 262), (668, 255)],
]


def wings(size, y, width, turn=0.0, apart=0.0):
    fields = []
    for path in FEATHERS:
        points = [((px - 744) * size + 50, (py - 200) * size + y) for px, py in path]
        root = ((722 - 744) * size + 50, (240 - 200) * size + y)
        points = [(px - apart, py) for px, py in spin(points, turn, root)]
        fields.append(both(lambda p: stroke(curve(p), width), points))
    return join(*fields)


def jump():
    ring = cut(line(cloud(50, 66), 6.2), box(41, 30, 59, 60))
    return join(ring, arrow((50, 9), (50, 54)))


def climb():
    ring = cut(line(cloud(50, 50, 0.96), 6.0), box(40.5, 10, 59.5, 45), box(40.5, 55, 59.5, 90))
    return join(ring, arrow((50, 4), (50, 51), 9, 15, 17), arrow((50, 96), (50, 49), 9, 15, 17))


def thrust():
    return join(arrow((93, 50), (36, 50), 13, 25, 29), stroke([(10, 50), (24, 50)], 7), stroke([(18, 32), (46, 32)], 7), stroke([(18, 68), (46, 68)], 7))


def flap():
    return join(wings(0.235, 68, 5.2), arrow((50, 8), (50, 47), 9, 16, 18))


def wing_open():
    return wings(0.235, 50, 5.0)


def wing_close():
    fields = []
    for path in FEATHERS:
        points = [((722 - px) * 0.35 + 25, (py - 240) * 0.35 + 27) for px, py in path]
        fields.append(both(lambda p: stroke(curve(p), 5.4), [(x + 7, y - 4) for x, y in spin(points, 122, (25, 27))]))
    return join(*fields)


def fish():
    k = lambda x, y: ((x - 251) * 0.24 + 50, (y - 527) * 0.24 + 50)
    rod = taper([k(117, 696), k(145, 600), k(200, 492), k(272, 412), k(335, 370), k(400, 351)], [9.4, 7.6, 6.4, 5.2, 4.0, 3.2])
    rod = cut(rod, stroke([k(118, 600), k(166, 614)], 1.5))
    body = poly(curve([k(288, 588), k(305, 556), k(340, 533), k(385, 530), k(402, 543), k(392, 575), k(355, 602), k(318, 606)], True))
    tail = poly([k(290, 588), k(268, 582), k(240, 572), k(246, 588), k(262, 600), k(252, 616), k(250, 632), k(268, 622), k(278, 602), k(298, 600)], 0.7)
    return join(rod, stroke([k(385, 362), k(384, 512)], 2.4), cut(join(body, tail), circle(*k(370, 550), 1.9)))


def build():
    k = lambda x, y: ((x - 451) * 0.3 + 50, (y - 243) * 0.3 + 50)
    head = poly([k(476, 122), k(580, 218), k(530, 272), k(424, 172)], 7.0)
    return join(head, taper([k(452, 236), k(390, 298), k(324, 362)], [11.5, 12.5, 13.5]))


def bag():
    k = lambda x, y: ((x - 1266) * 0.3 + 50, (y - 236) * 0.3 + 50)
    half = [k(1266, 186), k(1220, 206), k(1165, 252), k(1130, 312), k(1140, 352), k(1195, 370), k(1266, 373)]
    body = stroke(curve(half + mirror(half)[-2:0:-1], True), 7.6)
    loop = stroke(curve([k(1262, 170), k(1238, 116), k(1200, 104), k(1178, 126), k(1194, 160)], True), 6.4)
    other = stroke(curve(mirror([k(1262, 170), k(1238, 116), k(1200, 104), k(1178, 126), k(1194, 160)]), True), 6.4)
    return join(body, loop, other, both(stroke, [k(1256, 190), k(1222, 250)], 5.6))


def settings():
    teeth = []
    for i in range(8):
        teeth.append(poly(spin([(42.6, 18), (45, 8), (55, 8), (57.4, 18)], i * 45, (50, 50)), 1.6))
    return cut(join(circle(50, 50, 33), *teeth), circle(50, 50, 16))


def lyre():
    side = curve([(22, 25), (18, 17), (24, 10), (32, 14), (33, 26), (26, 44), (26, 62), (36, 76), (50, 80)])
    return join(both(stroke, side, 7.0), stroke([(30, 25), (70, 25)], 6.0), *[stroke([(x, 26), (x, 74)], 3.0) for x in (41, 50, 59)], stroke([(50, 80), (50, 90)], 8.0), stroke([(35, 92), (65, 92)], 7.0))


def chime():
    frame = [stroke([(8, 16), (92, 16)], 8), stroke([(16, 16), (16, 90)], 7), stroke([(84, 16), (84, 90)], 7), stroke([(8, 91), (24, 91)], 6), stroke([(76, 91), (92, 91)], 6)]
    slabs = []
    for x, end in ((33, 76), (50, 66), (67, 56)):
        slabs += [stroke([(x, 18), (x, 32)], 2.6), box(x - 6.6, 31, x + 6.6, end, 2.4)]
    return join(*frame, *slabs)


def flute():
    tube = taper([(15, 85), (50, 50), (85, 15)], [13, 13, 13])
    holes = [circle(x, 100 - x, 2.7) for x in (40, 50, 60, 70)]
    ring = stroke([(19, 71), (29, 81)], 2.4)
    tassel = [stroke(curve([(30, 80), (42, 88), (52, 82), (60, 86)]), 3.2), poly([(60, 82), (76, 82), (70, 93)], 1.8)]
    return join(cut(tube, ring, *holes), *tassel)


def rotate():
    ring = stroke(arc(50, 52, 31, -20, 262), 9.5)
    return join(ring, poly([(42, 3), (42, 39), (69, 21)], 1.8))


def undo():
    path = curve([(30, 34), (54, 34), (76, 44), (80, 64), (66, 80), (44, 82)])
    return join(stroke(path, 10), poly([(10, 34), (36, 14), (36, 54)], 1.8))


def move():
    return join(arrow((50, 5), (50, 52), 9, 14, 17), arrow((50, 95), (50, 48), 9, 14, 17), arrow((5, 50), (52, 50), 9, 14, 17), arrow((95, 50), (48, 50), 9, 14, 17))


def place():
    return join(arrow((50, 68), (50, 8), 12, 21, 25), stroke([(12, 62), (12, 88), (88, 88), (88, 62)], 8.5))


def remove():
    body = line(poly([(26, 34), (74, 34), (70, 88), (30, 88)], 2.0), 7.0)
    return join(body, stroke([(14, 25), (86, 25)], 8), stroke([(38, 24), (38, 13), (62, 13), (62, 24)], 6.5), *[stroke([(x, 47), (x, 76)], 5) for x in (42, 58)])


def done():
    return stroke([(15, 54), (39, 77), (85, 24)], 14)


def close():
    return join(stroke([(22, 22), (78, 78)], 14), stroke([(78, 22), (22, 78)], 14))


def help_():
    hook = curve([(31, 33), (35, 19), (50, 12), (66, 19), (69, 34), (60, 46), (51, 54), (50, 66)])
    return join(stroke(hook, 11.5), circle(50, 85, 7))


def sun(x, y, r, reach, count=8, skip=()):
    rays = [stroke([(x + math.cos(i * math.tau / count) * (r + 5.5), y + math.sin(i * math.tau / count) * (r + 5.5)), (x + math.cos(i * math.tau / count) * reach, y + math.sin(i * math.tau / count) * reach)], 5.0) for i in range(count) if i not in skip]
    return join(circle(x, y, r), *rays)


def time():
    moon = cut(circle(67, 60, 25), circle(55, 52, 23))
    return join(cut(sun(35, 38, 12.5, 28, 8, (0, 1)), circle(67, 60, 29)), moon)


def weather():
    sky = cloud(52, 52, 0.86)
    light = cut(sun(30, 28, 12, 25, 8, (0, 1, 2, 3)), sky - 5.5)
    drops = [stroke([(x + 3, 82), (x - 2, 93)], 5.4) for x in (34, 52, 70)]
    return join(line(sky, 6.0), light, *drops)


def prev():
    return poly([(24, 50), (68, 18), (68, 82)], 4.5)


def next_():
    return poly([(76, 50), (32, 18), (32, 82)], 4.5)


def menu():
    return join(*[stroke([(18, y), (82, y)], 11.5) for y in (24, 50, 76)])


def map_():
    sheet = [(10, 24), (36, 14), (64, 24), (90, 14), (90, 76), (64, 86), (36, 76), (10, 86)]
    folds = [stroke([(36, 14), (36, 76)], 4.6), stroke([(64, 24), (64, 86)], 4.6)]
    pin = join(circle(50, 40, 11), poly([(40.5, 45), (59.5, 45), (50, 64)], 0.6))
    halo = pin - 3.4
    return join(cut(join(line(poly(sheet), 6.6), *folds), halo), cut(pin, circle(50, 40, 4.4)))


def codex():
    page = [(50, 25), (38, 17), (22, 15), (9, 18), (9, 77), (22, 75), (38, 77), (50, 85)]
    leaf = curve([(20, 56), (22, 42), (38, 34), (37, 50), (28, 58)], True)
    text = [stroke([(61, y), (80, y - 3)], 4.6) for y in (38, 50, 62)]
    return join(both(stroke, page, 6.4), stroke([(50, 25), (50, 84)], 5.6), cut(poly(leaf), stroke([(20, 60), (33, 42)], 2.2)), stroke([(17, 64), (24, 54)], 3.0), *text)


def gather():
    left = curve([(48, 50), (28, 50), (15, 38), (13, 20), (34, 22), (46, 34)], True)
    right = curve([(52, 40), (56, 22), (70, 11), (88, 9), (86, 28), (72, 40)], True)
    veins = [stroke([(23, 29), (44, 46)], 2.6), stroke([(78, 18), (57, 36)], 2.6)]
    return join(cut(poly(left), veins[0]), cut(poly(right), veins[1]), stroke(curve([(50, 70), (49, 58), (50, 44), (54, 38)]), 6), stroke(curve([(11, 66), (18, 82), (34, 90), (50, 91), (66, 90), (82, 82), (89, 66)]), 8), stroke([(11, 66), (89, 66)], 6.6))


def travel():
    needle = join(poly([(50, 50), (69, 31), (58, 58)], 1.0), poly([(50, 50), (69, 31), (42, 42)], 1.0))
    tail = line(poly([(42, 42), (31, 69), (58, 58)], 0.0), 3.6)
    marks = [stroke(spin([(50, 17), (50, 23)], i * 90, (50, 50)), 5) for i in range(4)]
    return join(line(circle(50, 50, 39), 7.4), needle, tail, *marks)


def home():
    roof = curve([(6, 51), (24, 41), (39, 25), (50, 11), (61, 25), (76, 41), (94, 51)])
    walls = stroke([(21, 52), (21, 87), (79, 87), (79, 52)], 7.6)
    door = join(circle(50, 68, 9.5), box(40.5, 68, 59.5, 90))
    return join(stroke(roof, 9.0), walls, door)


def dig():
    blade = poly(spin(curve([(10, 40), (28, 23), (50, 17), (72, 23), (90, 40), (70, 34), (50, 31), (30, 34)], True), 45, (50, 50)), 1.0)
    grip = taper(spin([(50, 14), (50, 54), (50, 97)], 45, (50, 50)), [9, 9.5, 11])
    return join(blade, grip)


def mineral():
    tall = [(50, 6), (64, 22), (61, 86), (39, 86), (36, 22)]
    left = [(20, 38), (31, 46), (35, 86), (18, 86), (10, 52)]
    right = [(80, 32), (90, 46), (83, 86), (65, 86), (69, 44)]
    gap = poly(tall) - 4.0
    fields = [line(poly(tall), 6.2), stroke([(36, 23), (50, 31), (64, 23)], 4.0), stroke([(50, 31), (50, 84)], 4.0)]
    for side, ridge in ((left, [(20, 40), (25, 84)]), (right, [(80, 36), (75, 84)])):
        fields.append(cut(poly(side, 1.6), gap, stroke(ridge, 2.6)))
    return join(*fields, stroke([(8, 92), (92, 92)], 6.4))


def story():
    sheet = stroke([(26, 18), (26, 74)], 6.4), stroke([(74, 26), (74, 82)], 6.4)
    top = stroke(curve([(74, 26), (74, 16), (82, 11), (90, 17), (88, 27), (76, 28)]), 6.0)
    low = stroke(curve([(26, 74), (26, 84), (18, 89), (10, 83), (12, 73), (24, 72)]), 6.0)
    lines = [stroke([(38, y), (62, y)], 5.0) for y in (34, 48, 62)]
    return join(*sheet, stroke([(26, 17), (34, 11), (81, 11)], 6.2), stroke([(19, 89), (66, 89), (74, 82)], 6.2), top, low, *lines)


def alert():
    frame = poly([(50, 14), (90, 84), (10, 84)], 5.0)
    return cut(frame, stroke([(50, 38), (50, 58)], 8.0), circle(50, 73, 4.9))


def dive():
    return join(arrow((50, 58), (50, 6), 12, 20, 24), cut(wave(68, 8, 92, width=7), box(44, 50, 56, 60)), wave(85, 20, 80, 3.2, 1.5, 6.4))


def surface():
    ring = cut(wave(64, 8, 92, width=7), box(39, 50, 61, 80))
    return join(arrow((50, 7), (50, 72), 12, 20, 24), ring, wave(86, 20, 80, 3.2, 1.5, 6.4))


def leap():
    path = curve([(18, 66), (22, 44), (36, 27), (55, 23), (70, 32)])
    head = poly(spin([(94, 38), (68, 22), (68, 54)], 52, (76, 38)), 1.6)
    return join(taper([(18, 64), (22, 44), (36, 27), (54, 22), (72, 33)], [6, 9, 11, 11, 11]), head, wave(76, 8, 92, width=7), wave(91, 24, 76, 2.6, 1.5, 5.6))


GLYPHS = {
    "jump": jump, "climb": climb, "thrust": thrust, "flap": flap, "wing_open": wing_open, "wing_close": wing_close,
    "dive": dive, "surface": surface, "leap": leap, "fish": fish, "instrument": lyre, "build": build, "bag": bag,
    "settings": settings, "rotate": rotate, "place": place, "move": move, "remove": remove, "undo": undo, "done": done,
    "help": help_, "time": time, "weather": weather, "close": close, "prev": prev, "next": next_, "menu": menu,
    "map": map_, "codex": codex, "gather": gather, "travel": travel, "home": home, "dig": dig, "mineral": mineral,
    "story": story, "lyre": lyre, "chime": chime, "flute": flute, "alert": alert,
}


def cover(field, grow=0.0):
    return np.clip((grow - field) * GRID / 100 + 0.5, 0, 1)


def halve(data):
    return (data[::2, ::2] + data[1::2, ::2] + data[::2, 1::2] + data[1::2, 1::2]) * 0.25


def glyph(field, name):
    noise = np.random.default_rng(7).random((GRID // 4, GRID // 4)).repeat(4, 0).repeat(4, 1)
    body = cover(field)
    drop = np.roll(cover(field, 1.1), (6, 2), (0, 1))
    for suffix, tone, under, strength in (("", INK, np.array((1.0, 0.965, 0.86)), 0.62), ("_on", CREAM, np.array((0.06, 0.055, 0.05)), 0.7)):
        paint = np.clip(tone + (noise[..., None] - 0.5) * 0.035, 0, 1)
        back = drop * strength * (1 - body)
        alpha = body + back
        color = (paint * body[..., None] + under * back[..., None]) / np.maximum(alpha, 1e-4)[..., None]
        color = np.where(alpha[..., None] > 1e-3, color, tone)
        mass = halve(alpha[..., None])
        rgb = halve(color * alpha[..., None]) / np.maximum(mass, 1e-4)
        rgb = np.where(mass > 1e-3, rgb, tone)
        write(np.dstack([rgb, mass]), os.path.join(OUT, name + suffix + ".png"))


def write(data, path):
    image = oiio.ImageBuf(oiio.ImageSpec(data.shape[1], data.shape[0], 4, oiio.UINT8))
    image.specmod().attribute("oiio:UnassociatedAlpha", 1)
    image.set_pixels(oiio.ROI(), data.astype(np.float32))
    image.write(path)


os.makedirs(OUT, exist_ok=True)
for key in sys.argv[1:] or GLYPHS:
    glyph(GLYPHS[key](), key)
print("GLYPHS", len(sys.argv[1:] or GLYPHS))
