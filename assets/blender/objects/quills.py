import math

from mathutils import Vector


def lin(h):
    return Vector([(lambda c: c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4)(int(h[i:i + 2], 16) / 255) for i in (1, 3, 5)])


def step(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t


def quill(c, root, tip, up, wide, low, high, part, weight=1.0, curl=0.0, thick=.004, line=.20):
    root, tip = Vector(root), Vector(tip)
    long = (tip - root).length
    d = (tip - root) / long
    side = d.cross(Vector(up)).normalized()
    up = side.cross(d).normalized()
    rows = ((0, .50), (.30, .86), (.64, 1.0), (.88, .70), (1, 0))

    def bend(t):
        return root + d * long * t + up * curl * long * t * t

    v, f = [], []
    for sheet in (0, 1):
        base = len(v)
        for t, w in rows:
            p = bend(t) - up * thick * sheet
            if w == 0:
                v.append(tuple(p))
                continue
            v += [tuple(p - side * wide * w), tuple(p + up * wide * .20 * w * (1 - sheet)), tuple(p + side * wide * w)]
        faces = []
        for j in range(3):
            a = base + j * 3
            faces += [(a, a + 1, a + 4, a + 3), (a + 1, a + 2, a + 5, a + 4)]
        a = base + 9
        faces += [(a, a + 1, a + 3), (a + 1, a + 2, a + 3)]
        p, q, r = (Vector(v[i]) for i in faces[0][:3])
        turned = (q - p).cross(r - p).dot(up) < 0
        f += [tuple(reversed(q)) if turned != bool(sheet) else q for q in faces]

    def tint(p):
        q = p - root
        t = max(0, min(1, q.dot(d) / long))
        u = q.dot(side) / wide
        profile = max(.12, math.sqrt(max(0, 1 - ((t - .55) / .56) ** 2)))
        col = mix(low, high, step(.30, 1.0, t))
        col = col * (1 + .025 * math.sin((t * 7 - abs(u) * 1.6) * 6.0))
        shaft = step(.13, .03, abs(u)) * step(.96, .70, t)
        rim = step(.72, 1.0, abs(u) / profile)
        return Vector([a * b for a, b in zip(col, mix(Vector((1, 1, 1)), Vector((.52, .36, .25)), max(shaft * line, rim * line * .75)))])

    c.piece(v, f, tint, part + .25, weight)


def wing(c, s, part, root, span, chord, colors, rows=7, bow=.10, sweep=.25, thick=.018, notch=.0, tip=.45):
    many = 5 if rows <= 5 else 7
    weight = lambda p: max(0, min(1, (abs(p.x) - root[0]) / span))

    def lead(t):
        return Vector((root[0] + span * t, root[1] + chord * .35 - sweep * span * t * t, root[2] + bow * math.sin(t * math.pi * .8) * span * .5))

    v, f = [], []
    bones, cols, end = 6, 4, .80
    for face in (1, -1):
        for j in range(bones + 1):
            q = j / bones
            t = q * end
            deep = chord * .56 * (1 - .50 * q ** 1.4) * math.sqrt(max(.02, 1 - q ** 8))
            for i in range(cols):
                u = i / (cols - 1)
                p = lead(t) + Vector((0, -u * deep, face * thick * (.55 if i in (0, cols - 1) else 1.15) * (1 - .55 * q)))
                v.append((s * p.x, p.y, p.z))
    n = (bones + 1) * cols
    for k, face in ((0, 1), (n, -1)):
        for j in range(bones):
            for i in range(cols - 1):
                a, b, d, e = k + j * cols + i, k + (j + 1) * cols + i, k + (j + 1) * cols + i + 1, k + j * cols + i + 1
                f.append((a, e, d, b) if (face > 0) == (s > 0) else (a, b, d, e))
    c.piece(v, f, lambda p: colors((abs(p.x) - root[0]) / span, .15), part, weight)
    for layer, count in ((0, many), (1, many - 3)):
        for k in range(count):
            q = k / (count - 1)
            t = .05 + (.72 if layer == 0 else .60) * q
            a = q ** 1.35 * (1.18 if layer == 0 else 1.0)
            deep = chord * (.34 if layer == 0 else .20) * (1 - .45 * q)
            start = lead(t) + Vector((0, -deep, (-.004 + .0012 * k) if layer == 0 else thick * .9))
            long = (chord * .66 + span * .20 * q ** 1.3) * (1 if layer == 0 else .50)
            way = Vector((math.sin(a), -math.cos(a), -.05 * q))
            stop = start + way * long
            gap = span * .74 / (many - 1)
            wide = max(gap * .74, chord * .13) * (1 if layer == 0 else 1.25)
            quill(c, (s * start.x, start.y, start.z), (s * stop.x, stop.y, stop.z), (0, 0, 1), wide, colors(t, .20 if layer == 0 else .05), colors(min(1, t + .28), 1.0 if layer == 0 else .35), part, weight, .05, max(.002, thick * .22))
    c.pivot[part] = Vector((s * root[0], root[1], root[2]))


def fan(c, path, width, color, part, weight=None):
    a, b = Vector(path[0][0]), Vector(path[-1][0])
    half = max(w for _, w in path) * width * .5
    long = (b - a).length
    d = (b - a) / long
    for k in (-2, 2, -1, 1, 0):
        turn = k / 2 * math.atan2(half * .92, long)
        way = Vector((math.sin(turn), d.y * math.cos(turn), d.z))
        root = a + Vector((k * half * .10, 0, .003 * (2 - abs(k))))
        stop = root + way * long * (1 - .045 * k * k)
        quill(c, root, stop, (0, 0, 1), half * .36, color(Vector(a)), color(Vector(stop)), part, weight or 1.0, -.03, .004)


def folded(c, s, middle, size, down, rows, part=0):
    middle, down = Vector(middle), Vector(down).normalized()
    across = Vector((0, -down.z, down.y))
    if across.z < 0:
        across = -across

    def on(a, b, lift):
        bulge = size[0] * math.sqrt(max(.05, 1 - (a / size[1]) ** 2 - (b / size[2]) ** 2))
        p = middle + down * a + across * b
        return Vector((s * (middle.x + bulge + lift), p.y, p.z))

    for lift, (a, spots, long, wide, low, high) in enumerate(rows):
        for b in spots:
            high_at = (len(rows) - lift) * .004
            root, stop = on(a, b, high_at), on(a + long, b * .72, high_at * .5)
            quill(c, root, stop, (s, 0, .12), wide, low, high, part, 1.0, .02, .004)


def braid(c, center, tilt, part, weight):
    inside = [m.inverted() for m, _ in c.blobs]
    center = Vector(center)
    u, w = Vector((1, 0, 0)), Vector((0, math.cos(tilt), math.sin(tilt)))
    axis = u.cross(w)
    many, sides, half = 21, 6, 1.42
    turns = [half * (2 * i / (many - 1) - 1) for i in range(many)]
    ways = [u * math.sin(a) + w * math.cos(a) for a in turns]
    ring = []
    for d in ways:
        r = .40
        while r > .08 and all((m @ (center + d * r)).length > .97 for m in inside):
            r -= .005
        ring.append(r)
    for _ in range(3):
        ring = [(ring[max(0, i - 1)] + ring[i] * 2 + ring[min(many - 1, i + 1)]) / 4 for i in range(many)]
    ring = [r + .002 - .12 * step(1.02, half, abs(a)) for r, a in zip(ring, turns)]
    path = [center + d * r for d, r in zip(ways, ring)]
    v, f = [], []
    for i, (p, d) in enumerate(zip(path, ways)):
        thick = .030 * (1.14 if i % 2 else .90)
        v += [tuple(p + (d * math.cos(math.tau * k / sides) + axis * math.sin(math.tau * k / sides)) * thick) for k in range(sides)]
    for i in range(many - 1):
        f += [(i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k) for k in range(sides)]
    a, b, d = (Vector(v[i]) for i in f[0][:3])
    if (b - a).cross(d - a).dot((a + d) / 2 - (path[0] + path[1]) / 2) < 0:
        f = [tuple(reversed(q)) for q in f]
    gold, light, dark = lin("#D99A35"), lin("#F6CD70"), lin("#C08838")

    def strand(p):
        q = p - center
        twist = .7 * math.sin(math.atan2(q.dot(u), q.dot(w)) * 20 + q.dot(axis) * 80)
        return mix(dark, mix(gold, light, step(-.2, .9, twist)), step(-1.0, -.5, twist))

    c.piece(v, f, strand, part, weight)
    top = path[many // 2] + Vector((0, .030, -.022))
    shine = lambda p: mix(mix(dark, gold, step(-.088, -.070, p.z - top.z)), light, step(.0, .034, p.x + (p.z - top.z + .05) * .5) * .8)
    c.pipe([(tuple(top + Vector((0, k * .10, -k))), r) for k, r in ((0, .013), (.014, .030), (.042, .039), (.068, .045), (.084, .058))], shine, part, 10, weight)
    c.orb(tuple(top + Vector((0, .012, -.104))), .018, dark, part, 2)
    c.extra[-1] = (*c.extra[-1][:4], weight)


def marks(at, u, v, cell, chance, seed):
    import numpy as np
    x, y = u / cell, v / cell
    row = np.floor(y)
    x = x + (row % 2) * .5
    col = np.floor(x)
    noise = lambda k: np.modf(np.abs(np.sin(col * 12.9898 + row * 78.233 + seed + k * 37.7)) * 43758.5453)[0]
    dx = x - col - .5 - (noise(1) - .5) * .34
    dy = y - row - .5 - (noise(2) - .5) * .30
    grow = .72 + .5 * noise(3)
    r = np.sqrt((dx / .40) ** 2 + (dy / .46) ** 2) / grow
    line = np.clip(1 - np.abs(r - .8) / .20, 0, 1) * np.clip((-dy + .05) * 5, 0, 1) * np.clip(1.25 - np.abs(dx) * 2.4, 0, 1)
    return line * (noise(4) < chance)
