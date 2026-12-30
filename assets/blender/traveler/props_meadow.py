from math import cos, hypot, pi, radians, sin, tau


def weight_of(kind, p, traveler):
    kind = kind.split(".")[0].split("_")[0]
    if kind in ("scarf", "brooch", "ribbon"):
        return {"chest": 1.0}
    if kind not in ("strap", "satchel"):
        return None
    chest = traveler.smooth(.55, .85, p.z)
    swing = (1 - chest) * (1 - traveler.smooth(.18, .62, p.z))
    side = swing * (p.x / (hypot(p.x, p.y) or 1)) ** 2
    return {"chest": chest, "hips": 1 - chest - swing,
            "hem_r" if p.x >= 0 else "hem_l": side,
            "hem_b" if p.y > 0 else "hem_f": swing - side}


def add_meadow_props(Shape, Vector, ring_solid, trs, put, robe_fn, shoulder_fn, spec, swatch_fn):
    def emit(name, shape, smooth=False):
        shape.uv = []
        for face, color in zip(shape.f, shape.c):
            shape.uv.extend([swatch_fn(color)] * len(face))
        put(name, shape, "cloth", trs(0, 0, 0), smooth)

    def panel(shape, columns, rows, point, color, edge):
        count = columns * rows
        vertices = [Vector(point(i, j, layer)) for layer in range(2)
                    for j in range(rows) for i in range(columns)]
        faces = []
        colors = []
        for j in range(rows - 1):
            for i in range(columns - 1):
                k = j * columns + i
                cell = (k, k + 1, k + columns + 1, k + columns)
                faces.extend((cell, tuple(v + count for v in reversed(cell))))
                colors.extend((edge, color[i] if isinstance(color, tuple) else color))
        rim = (list(range(columns - 1)) + list(range(columns - 1, count - 1, columns))
               + list(range(count - 1, count - columns, -1))
               + list(range(count - columns, 0, -columns)))
        for a, b in zip(rim, rim[1:] + rim[:1]):
            faces.append((b, a, a + count, b + count))
            colors.append(edge)
        u = vertices[1] - vertices[0]
        v = vertices[columns] - vertices[0]
        if u.cross(v).dot(vertices[count] - vertices[0]) > 0:
            faces = [face[::-1] for face in faces]
        shape.add(vertices, faces, colors)

    collar = spec["collar"]
    neck = collar["z"]
    folds = [(-.6, 1), (1.9, 1.65), (2.4, 1), (2.1, .12),
             (2.85, -.55), (2.55, -1.18), (1.75, -1.45), (-.6, -.65)]
    scarf = Shape()
    segments = 24
    for i in range(segments):
        a = tau * i / segments
        for j, (radius, height) in enumerate(folds):
            extra = radius * collar["tube_rx"] + .006 * sin(3 * a + j * .5)
            z = neck + height * collar["tube_rz"] - .038 * max(0, cos(a)) ** 6
            scarf.v.append((sin(a) * (collar["r_major"] + extra),
                            -cos(a) * (collar["r_minor"] + extra), z + .007 * sin(2 * a + j)))
            k = i * len(folds) + j
            n = i * len(folds) + (j + 1) % len(folds)
            size = segments * len(folds)
            scarf.f.append((k, n, (n + len(folds)) % size, (k + len(folds)) % size))
            scarf.c.append("cream")
    emit("scarf", scarf, True)

    center = neck - .052
    depth = collar["r_minor"] + 2.85 * collar["tube_rx"]
    mount = trs(0, -depth, center, rx=1.28)
    pin = Shape()
    pin.merge(ring_solid([(.066, -.016), (.073, .008), (.065, .019),
                          (.056, .019), (.052, .013)], 16, "gold"), mount)
    pin.c[:16] = ["edge"] * 16
    pin.c[32:48] = ["gold_light"] * 16
    pin.c[-1] = "amber"
    points = [(0, 0, .034), (0, 0, .009)]
    facets = []
    for i in range(16):
        a = tau * i / 16
        r = (.051, .015, .032, .015)[i % 4]
        points.append((r * cos(a), r * sin(a), .017))
        k, n = i + 2, (i + 1) % 16 + 2
        facets.extend(((0, k, n), (1, n, k)))
    pin.add(points, facets, ["gold_light", "gold", "sun", "gold"] * 8, mount)
    emit("brooch", pin)

    def surface_depth(fn, a, z):
        low, high = 0., 1.
        for _ in range(11):
            t = (low + high) / 2
            if fn(a, t, 0).z > z:
                low = t
            else:
                high = t
        return fn(a, high, 0)

    ribbons = Shape()
    for sign in (-1, 1):
        def tail(i, j, layer):
            t = j / 5
            x = sign * (.018 + .078 * t + (2 * i - 1) * (.013 + .013 * t))
            z = center - .198 * t + .018 * i * t ** 5
            a = x / (.26 + .09 * t)
            y = min(surface_depth(robe_fn, a, z).y, surface_depth(shoulder_fn, a, z).y,
                    -depth + .009) - .006 - .008 * layer
            return x, y, z
        panel(ribbons, 2, 6, tail, "cream", "gold_light")

    def tab(i, j, layer):
        t = .05 + .47 * j / 4 - .09 * (i == 1 and j == 4)
        return shoulder_fn(pi + (i - 1) * .158, t, .008 + .008 * layer)

    panel(ribbons, 3, 5, tab, "cream", "gold_light")
    emit("ribbon", ribbons)

    def fitted(shape, a, t, offset):
        shape.skin_points.append(robe_fn(a, t, 0))
        return robe_fn(a, t, offset)

    def frame(shape, point, outer, inner, back, front):
        corners = ((-.8, -1), (.8, -1), (1, -.8), (1, .8),
                   (.8, 1), (-.8, 1), (-1, .8), (-1, -.8))
        rings = ((outer, back), (outer, front), (inner, front), (inner, back))
        vertices = [point(w * x, h * y, depth) for (w, h), depth in rings for x, y in corners]
        faces, colors = [], []
        for j in range(4):
            a, b = j * 8, (j + 1) % 4 * 8
            for i in range(8):
                n = (i + 1) % 8
                faces.append((a + i, b + i, b + n, a + n))
                colors.append("sun" if j == 1 else "gold")
        shape.add(vertices, faces, colors)

    bag_angle = radians(46)
    bag_half_angle = 3.65 * tau / 80
    anchor_angle = .16
    inset = bag_half_angle - anchor_angle
    start, end = bag_angle + anchor_angle, tau + bag_angle - anchor_angle
    path = ((start, .61, -.12), (pi / 2, .45, -.10), (radians(140), .24, -.04),
            (pi, .25, .04), (radians(196), .42, .08), (radians(232), .48, .04),
            (radians(268), .50, -.01), (radians(315), .48, -.06), (tau, .48, .18), (end, .61, .20))

    def strap_height(a):
        for (a0, t0, slope0), (a1, t1, slope1) in zip(path, path[1:]):
            if a <= a1:
                span = a1 - a0
                s = (a - a0) / span
                return (t0 + (t1 - t0) * s * s * (3 - 2 * s)
                        + span * s * (1 - s) * ((1 - s) * slope0 - s * slope1))
        return path[-1][1]

    strap = Shape()
    strap.skin_points = []
    half_width = .037
    band_back, band_face = .006, .016
    pouch_back = .020
    anchor_lift = pouch_back + .002 - band_back
    steps = 72
    angles = [start + (end - start) * j / steps for j in range(steps + 1)]
    angles[1], angles[-2] = start + inset / 2, end - inset / 2

    def strap_point(a, y, offset):
        t = strap_height(a) + y
        front = (tau - a) / .86
        if 0 < front < 1:
            a += .115 * sin(pi * front) ** 2
        return fitted(strap, a, t, offset)

    def band(i, j, layer):
        a = angles[j]
        y = half_width * (-1, -.84, .84, 1)[i]
        lift = anchor_lift * max(0, 1 - min(a - start, end - a) / inset)
        under_ribbon = max(0, min(1, (.165 - abs(a - (tau - .18))) / .07))
        offset = (band_back, band_face)[layer] * (1 - .65 * under_ribbon)
        return strap_point(a, y, offset + lift)

    panel(strap, 4, steps + 1, band, ("leather_dark", "leather", "leather_dark"), "leather_dark")

    def adjuster(x, y, offset):
        return strap_point(tau - .46 + x - 1.3 * y, y, offset)

    frame(strap, adjuster, (.061, 1.25 * half_width), (.036, .82 * half_width),
          band_face - .004, band_face + .010)
    emit("strap", strap)

    bag = Shape()
    bag.skin_points = []

    def leather(u, t, offset):
        return fitted(bag, bag_angle + u * bag_half_angle, t, offset)

    def pouch_depth(u):
        return .072 + .028 * (1 - u * u)

    def pouch(i, j, layer):
        u = (i - 3) / 3
        t = (.55, .63, .73, .82)[j]
        if abs(u) == 1 and j in (0, 3):
            t += .023 if j == 0 else -.032
            u *= .84
        offset = pouch_depth(u) if layer else pouch_back
        return leather(u, t, offset - (.010 if j == 3 else 0))

    panel(bag, 7, 4, pouch, "leather", "leather_dark")
    buckle_t = .696

    def flap(i, j, layer):
        u = (i - 3) / 3
        t = (.534, .555, .671, buckle_t)[j] + (.023 if j < 2 else -.035) * u ** 6
        if abs(u) == 1:
            u *= (.84, .84, .98, .96)[j]
        offset = pouch_depth(u) + (-.018, .014, .014, .012)[j]
        return leather(u, t, max(pouch_back + .002, offset - .017 * (1 - layer)))

    panel(bag, 7, 4, flap, "leather", "leather_dark")
    for side in (-1, 1):
        for stitch in range(3):
            def thread(i, j, layer):
                u = side * (.34 + stitch * .19 + .12 * i)
                t = buckle_t - .020 - .035 * u ** 6 + .004 * j
                return leather(u, t, pouch_depth(u) + .009 + .008 * layer)
            panel(bag, 2, 2, thread, "gold", "gold")

    def buckle(u, y, offset):
        center = -.49 * y
        width_scale = 1 - .8 * y
        return leather(center + u * width_scale, buckle_t + y, offset)

    def backing(i, j, layer):
        return buckle((i - 1) * .30, (2 * j - 1) * .050, .060 + .026 * layer)

    panel(bag, 3, 2, backing, "leather_dark", "leather_dark")
    frame(bag, buckle, (.27, .044), (.17, .030), .082, .098)
    emit("satchel", bag)
