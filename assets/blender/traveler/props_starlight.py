import math


def weight_of(kind, p, traveler):
    kind = kind.split(".")[0]
    if kind in ("star_collar", "star_brooch"):
        return {"chest": 1.0}
    if kind not in ("tassel", "chain"):
        return None
    side = "cape_l" if p.x < 0 else "cape_r"
    if p.y < 0:
        return {"chest": .88, side: .12}
    lateral = traveler.smooth(0, .27, abs(p.x))
    fall = traveler.smooth(1.035, .79, p.z)
    wing = .13 * lateral * fall
    back = (.42 - .22 * lateral) * fall
    tail = back * traveler.smooth(.91, .77, p.z)
    weights = {"chest": 1 - wing - back, side: wing, "cape_b": back - tail, "cape_tail": tail}
    return {bone: w for bone, w in weights.items() if w > 0}


def add_starlight_props(Shape, Vector, ring_solid, trs, put, robe_fn, shoulder_fn, spec, swatch_fn):
    collar = spec["collar"]
    neck = collar["z"]
    shapes = {name: Shape() for name in ("star_collar", "star_brooch", "tassel", "chain")}
    for shape in shapes.values():
        shape.skin_points = []
        shape.uv = []

    def vertex(mesh, point, anchor=None):
        mesh.v.append(Vector(point))
        mesh.skin_points.append(Vector(point if anchor is None else anchor))
        return len(mesh.v) - 1

    def face(mesh, indices, color):
        mesh.f.append(indices)
        mesh.c.append(color)
        mesh.uv.extend([swatch_fn(color)] * len(indices))

    def bridge(mesh, a, b, color):
        for i in range(len(a)):
            face(mesh, (a[i - 1], a[i], b[i], b[i - 1]), color)

    band = shapes["star_collar"]
    profile = (
        (.020, -.043, "indigo_dark"), (.037, -.033, "indigo"),
        (.061, .024, "gold"), (.064, .037, "gold_light"),
        (.056, .042, "gold"), (-.017, .027, "indigo_dark"),
        (-.020, -.031, "indigo_dark"),
    )
    rings = []
    for dr, dz, color in profile:
        row = []
        for i in range(32):
            a = math.tau * i / 32
            x = (collar["r_major"] + dr) * math.sin(a)
            y = -(collar["r_minor"] + dr) * math.cos(a)
            z = neck + dz - .040 * max(0, math.cos(a)) ** 8
            row.append(vertex(band, (x, y, z)))
        rings.append(row)
    for i, row in enumerate(rings):
        bridge(band, row, rings[(i + 1) % len(rings)], profile[i][2])

    def surface(fn, x, z, sign):
        lo, hi = 0., math.pi / 2
        for _ in range(14):
            angle = (lo + hi) / 2
            a = math.pi - angle if sign > 0 else angle
            top, bottom = 0., 1.
            for _ in range(12):
                t = (top + bottom) / 2
                p = fn(a, t)
                if p.z > z:
                    top = t
                else:
                    bottom = t
            if p.x < abs(x):
                lo = angle
            else:
                hi = angle
        return abs(p.y)

    def depth(x, z, sign):
        return max(surface(fn, x, z, sign) for fn in (robe_fn, shoulder_fn))

    def gem(mesh, x, z, width, height, sign, anchor, rays=4, waist=0., lean=0., fit_shoulder=False):
        outline = []
        for i in range(2 * rays):
            a = math.pi * i / rays
            radius = 1. if i % 2 == 0 else (.34 if rays == 8 else .60)
            if rays == 8 and i % 4 == 2:
                radius = .70
            u, v = radius * math.cos(a), radius * math.sin(a)
            v += waist * (1 - abs(v))
            outline.append((width * u - lean * v, height * v))
        if not fit_shoulder:
            slope = (depth(x, z + height, sign) - depth(x, z - height, sign)) / (2 * height)
            support = max(depth(x + dx, z + dz, sign) - slope * dz
                          for dx, dz in outline + [(0., 0.)])
        relief = min(.028, width * .53)

        def point(dx, dz, d):
            if fit_shoulder:
                cloth = surface(robe_fn, x + dx, z + dz, sign)
                blend = min(1., max(0., (z + dz - anchor.z + .045) / .045))
                if blend and d >= 0:
                    rim = surface(shoulder_fn, x + dx, z + dz, sign)
                    cloth += max(0., rim - cloth) * blend
                offset = -.004 if d < 0 else .003 + relief * d
                return vertex(mesh, (x + dx, sign * (cloth + offset), z + dz), anchor)
            return vertex(mesh, (x + dx, sign * (support + .005 + slope * dz + relief * d), z + dz), anchor)

        center = point(0, 0, 1)
        previous = None
        for scale, d, color in ((.43, .88, "gold_light"), (.84, .49, "gold"),
                                (1., .15, "amber"), (.93, -.14, "edge")):
            keep_tips = fit_shoulder and sign > 0 and d < 0
            row = [point(dx * scale, dz if keep_tips and abs(dz) == height else dz * scale, d)
                   for dx, dz in outline]
            if sign > 0:
                row.reverse()
            if previous is None:
                for i in range(len(row)):
                    face(mesh, (center, row[i - 1], row[i]), color)
            else:
                bridge(mesh, row, previous, color)
            previous = row
        base = point(0, 0, -.14)
        for i in range(len(previous)):
            face(mesh, (base, previous[i], previous[i - 1]), "amber")
        if fit_shoulder:
            return None
        return lambda level: sign * (support + .005 + slope * (level - z))

    front = shapes["star_brooch"]
    clasp_z = neck - .103
    throat = (0, -.24, clasp_z)
    clasp = gem(front, 0, clasp_z, .068, .099, -1, throat)
    drop = gem(front, 0, clasp_z - .186, .034, .105, -1, throat, waist=-.52)
    tassels = shapes["tassel"]
    for side in (-1, 1):
        pin = shoulder_fn(side * .81, 1.)
        tassel_z = pin.z - .074
        gem(tassels, pin.x * .88, tassel_z, .026, .087, -1,
            pin, waist=-.47, lean=side * .014, fit_shoulder=True)
        back_pin = shoulder_fn(math.pi - side * .82, 1.)
        gem(tassels, back_pin.x, back_pin.z - .082, .025, .092, 1,
            back_pin, waist=-.48, lean=-side * .012, fit_shoulder=True)

    tip = shoulder_fn(math.pi, 1.)
    star_z = neck - .102
    gem(tassels, 0, star_z, .078, .087, 1, (0, .29, star_z), rays=8)
    gem(tassels, 0, tip.z - .067, .018, .081, 1, tip, waist=-.56, fit_shoulder=True)
    chain = shapes["chain"]

    def bead(p, r, color, mesh=chain, anchor=None):
        x, y, z = p
        skin = p if anchor is None else anchor
        row = [vertex(mesh, (x + r * u, y + r * v, z), skin)
               for u, v in ((1, 0), (0, 1), (-1, 0), (0, -1))]
        top = vertex(mesh, (x, y, z + r), skin)
        bottom = vertex(mesh, (x, y, z - r), skin)
        for i in range(4):
            face(mesh, (top, row[i - 1], row[i]), color)
            face(mesh, (bottom, row[i], row[i - 1]), "gold")

    joint = clasp_z - .091
    bead((0, (clasp(joint) + drop(joint)) / 2, joint), .016, "gold", front, throat)
    segments = 18
    for side in (-1, 1):
        pin = shoulder_fn(math.pi - side * .82, 1.)
        path = []
        for i in range(segments + 1):
            t = i / segments
            x = pin.x * t
            sag = (math.cosh(1.25) - math.cosh(2.5 * t - 1.25)) / (math.cosh(1.25) - 1)
            z = tip.z + (pin.z - tip.z) * t - .072 * sag
            path.append((x, surface(robe_fn, x, z, 1) + .005, z))
        previous = None
        for i, p in enumerate(path):
            if i or side == 1:
                bead(p, .013 if i in (0, segments) else .0085, "gold_light" if i % 2 else "sun")
            a, b = path[max(0, i - 1)], path[min(segments, i + 1)]
            angle = math.atan2(b[2] - a[2], b[0] - a[0])
            dx, dz = -.0038 * math.sin(angle), .0038 * math.cos(angle)
            x, y, z = p
            row = [vertex(chain, (x + u, y + v, z + w), p) for u, v, w in
                   ((0, .0038, 0), (dx, 0, dz), (0, -.0038, 0), (-dx, 0, -dz))]
            if previous is None:
                face(chain, tuple(reversed(row)), "gold")
            else:
                bridge(chain, previous, row, "gold")
            previous = row
        face(chain, tuple(previous), "gold")

    for name, shape in shapes.items():
        put(name, shape, "cloth", trs(0, 0, 0), True)
