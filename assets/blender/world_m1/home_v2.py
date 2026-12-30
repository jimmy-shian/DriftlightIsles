import bisect
from build_zone import *
import numpy as np
import unify
from mathutils.geometry import delaunay_2d_cdt

UP = Vector((0, 0, 1))
rnd = random.Random(2406)
OLD_HEIGHT, OLD_RADIUS = island.height, island.radius
FALL_ANGLE = math.atan2(-99, -33)
MESAS = [((-47, 27), 16.0, 4.8, -1.45, 9.0), ((-64, -36), 15.0, 5.2, .35, 9.0), ((50, -56), 17.0, 5.4, 2.1, 10.0),
         ((55, 86), 16.0, 5.6, -2.2, 10.0), ((-10, -80), 8.5, 4.4, 1.2, 7.0)]
RAMP_HALF = 2.8
PATHS = [[(-14.5, -46.2), (-4, -42), (8, -28), (20, -20)], [(-27.6, -37.8), (-41, -27), (-47, -10), (-45, 6), (island.COURT[0], island.COURT[1] - 4), (-43.6, 24.5)], [(41, -1), (43, 3)]]
KEEP = [(island.ALTAR, 13.5), (island.ARCH, 6.5), (island.BRIDGE, 8.5)]
CLIMB = Vector((island.ALTAR[0] + 6 - island.TERR[0], island.ALTAR[1] + 8 - island.TERR[1])).normalized()


def make_corners():
    r = random.Random(77)
    n = 34
    rows = []
    for i in range(n):
        a = -math.pi + TAU * (i + r.uniform(-.28, .28)) / n
        k = OLD_RADIUS(a) * (1 + (.045 if i % 3 == 0 else -.035) + r.uniform(-.02, .02))
        if abs((a - FALL_ANGLE + math.pi) % TAU - math.pi) < .26:
            k = OLD_RADIUS(FALL_ANGLE) * .975
        rows.append((a, k))
    return sorted(rows)


CORNERS = make_corners()
ANGLES = [a for a, _ in CORNERS]
CORNER_AT = [Vector((math.cos(a) * r, math.sin(a) * r)) for a, r in CORNERS]
BODY_Z = (-2, 8, 24, 38, 48, 58, 70, 84)
BODY_K = (.985, .975, .91, .80, .66, .48, .27, 0)
SAMPLES = tuple(i / 12 for i in range(12))


def radius(a):
    a = (a + math.pi) % TAU - math.pi
    i = bisect.bisect_right(ANGLES, a) - 1
    p, q = CORNER_AT[i], CORNER_AT[(i + 1) % len(CORNERS)]
    e = q - p
    d = Vector((math.cos(a), math.sin(a)))
    return (p.x * e.y - p.y * e.x) / (d.x * e.y - d.y * e.x)


def outline_points():
    out = []
    for i, p in enumerate(CORNER_AT):
        q = CORNER_AT[(i + 1) % len(CORNER_AT)]
        out += [tuple(p.lerp(q, t)) for t in SAMPLES]
    return [tuple(p) for p in soften_rings([out], 10)[0]]


def mesa_edge(m, a):
    return m[1] * (1 + .09 * math.sin(3 * a + m[0][0]) + .05 * math.sin(5 * a + m[0][1]))


def mesa_height(m, x, y, h):
    dx, dy = x - m[0][0], y - m[0][1]
    r = math.hypot(dx, dy)
    if r > m[1] * 1.2 + m[4]:
        return h
    edge = mesa_edge(m, math.atan2(dy, dx))
    top = m[2] + .3 * island.nz(x, y, .1, m[1])
    if r < edge:
        return max(h, top)
    ex, ey = math.cos(m[3]), math.sin(m[3])
    along, side = dx * ex + dy * ey, abs(dx * -ey + dy * ex)
    if along > 0 and side < 4.4:
        t = 1 - max(0, min(1, (r - edge) / m[4]))
        return max(h, h + (top - h) * t * island.sstep(4.4, RAMP_HALF, side))
    return h


def height(x, y, visual=False):
    p = (x, y)
    h = 2.3 + 1.5 * island.nz(x, y, .028) + .45 * island.nz(x, y, .09, 4)
    r = island.terr_r(x, y)
    for k, (rad, top) in enumerate(island.STEPS):
        if r < rad:
            h = top + 1.6 + .2 * island.nz(x, y, .12, k)
    for c, rad, lv in ((island.ALTAR, 15, 2.0), (island.BRIDGE, 13, 1.7)):
        k = 1 - island.sstep(rad * .7, rad * 1.35, math.hypot(x - c[0], y - c[1]))
        if r >= island.STEPS[0][0]:
            h = h * (1 - k) + lv * k
    for m in MESAS:
        h = mesa_height(m, x, y, h)
    d = island.cliff_d(p)
    if d > 0:
        top = 22 + 2.5 * island.nz(x, y, .05, 9) + 5 * island.sstep(30, 62, d)
        ft = island.sstep(3, 9, math.hypot(x - island.FALL[0], y - island.FALL[1]))
        top = top * ft + 20.5 * (1 - ft)
        return h + (top - h) * island.sstep(0, 3.2, d)
    w = island.water_d(p)
    if visual and -23 < x < -3 and -3 < y < 12 and abs(w) < 4:
        lake = island.line_dist(p, island.POND + island.POND[:1])
        if island.inside(p, island.POND):
            lake = -lake
        stream = island.line_dist(p, island.STREAM) - 3.4
        w -= max(0, 3.2 - abs(lake - stream)) ** 2 / 12.8
    if w < 5:
        h = -1.8 + (max(h, 1.0) + 1.8) * island.sstep(-2.6, 2.2, w)
    return h


def seat(name, m):
    kind = name.split("_")[0]
    if kind not in ("slab", "lantern", "arch"):
        return m
    x, y, z = m.translation
    if math.hypot(x, y) > 120:
        return m
    m = m.copy()
    base = (-45.4, 26.6) if kind == "arch" else (x, y)
    m.translation.z = z + height(*base) - OLD_HEIGHT(*base)
    if kind == "slab":
        e = .5
        n = Vector((height(x - e, y) - height(x + e, y), height(x, y - e) - height(x, y + e), 2 * e)).normalized()
        if n.z > .8:
            at = m.translation.copy()
            m = Matrix.Translation(at) @ UP.rotation_difference(n).to_matrix().to_4x4() @ Matrix.Translation(-at) @ m
    return m


class Build:
    def __init__(self):
        self.rows = []
        self.count = 0
        self.owner = None
        self.rock_collision = {}

    def add(self, v, f, bias, tone, cover, flat=None):
        v = np.array(v, dtype=float)
        n = np.zeros_like(v)
        for q in f:
            a = v[list(q)]
            k = np.cross(a[1] - a[0], a[2] - a[0]) if len(q) == 3 else np.cross(a[2] - a[0], a[3] - a[1])
            for i in q:
                n[i] += k
        if flat is not None:
            n[:] = flat
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        size = len(v)
        full = lambda k: list(k) if isinstance(k, (list, np.ndarray)) else [k] * size
        self.rows.append((v, [tuple(i + self.count for i in q) for q in f], full(bias), full(tone), full(cover), n, np.concatenate([n, np.zeros((size, 1)), np.array([full(tone), full(bias)], dtype=float).T], axis=1), self.owner))
        self.count += size

    def settle(self, start, rule):
        for row in self.rows[start:]:
            for i, p in enumerate(row[0]):
                n, push, tone, bias = rule(p)
                row[6][i] = (*n, push, tone, bias)

    def object(self, name):
        v, n = (np.concatenate([r[k] for r in self.rows]) for k in (0, 5))
        f, bias, tone, cover = ([q for r in self.rows for q in r[k]] for k in (1, 2, 3, 4))
        me = bpy.data.meshes.new(name)
        me.from_pydata(v.tolist(), [], f)
        at = np.empty(len(me.loops), dtype=np.int64)
        me.loops.foreach_get("vertex_index", at)
        rgba = np.concatenate([np.array(cover, dtype=float), np.ones((len(v), 1))], axis=1)[at]
        me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER").data.foreach_set("color", rgba.astype(np.float32).ravel())
        uv = np.stack([np.array(bias, dtype=float), 1 - np.array(tone, dtype=float)], axis=1)[at]
        me.uv_layers.new(name="bias").data.foreach_set("uv", uv.astype(np.float32).ravel())
        e = np.concatenate([r[6] for r in self.rows])
        unify.layers(me, [("uni", *unify.packed(e[:, :3])), ("ext", e[:, 3], e[:, 4]), ("kind", e[:, 5], np.zeros(len(e)))])
        me.shade_smooth()
        me.normals_split_custom_set_from_vertices(n.tolist())
        return bpy.data.objects.new(name, me)

    def solid(self):
        points = [self.rock_collision.get(i, row[0]) for i, row in enumerate(self.rows)]
        return np.concatenate(points).tolist(), [q for r in self.rows for q in r[1]]


def pull(ring, amount, drop=0.0):
    c = sum((Vector(p).xy for p in ring), Vector((0, 0))) / len(ring)
    out = []
    for p in ring:
        d = Vector(p).xy - c
        k = max(0, 1 - amount / max(d.length, 1e-6))
        out.append((c.x + d.x * k, c.y + d.y * k, p[2] + drop))
    return out


def bridge_rings(rings):
    n = len(rings[0])
    v = [p for r in rings for p in r]
    f = [(j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n) for j in range(len(rings) - 1) for i in range(n)]
    return v, f


def soften_rings(rows, passes=2):
    a = np.array(rows, dtype=float)
    for _ in range(passes):
        a = .5 * a + .25 * (np.roll(a, 1, 1) + np.roll(a, -1, 1))
    return a


def strata(b, levels, cover, soft=.5, cap=None, close=True, visual=None):
    top = np.array(levels[0]["top"])
    low = np.array(levels[-1]["low"])
    n = len(top)
    rows = [top] + [(.5 * (np.array(a["low"]) + np.array(d["top"]))) for a,d in zip(levels,levels[1:])] + [low]
    if cap:
        rows = [pull(top,soft*2.8,.15),pull(top,soft*.94,-soft*.32),pull(top,0,-soft*1.6)] + rows[1:-1] + [pull(low,0,soft),pull(low,soft*.75)]
        rows = soften_rings(rows,1)
    else:
        rows[0] = np.array(pull(levels[0]["top"],.15,.28))
        rows[-1] = np.array(pull(rows[-2],0,-5.3))
        rows[-1][:,:2] *= .44
        rows[-1][:,2] = -78
        rows = soften_rings(rows,5)
    if cap:
        foot = np.mean(rows[-1],axis=0)
        rad = np.mean(np.linalg.norm(rows[-1][:,:2]-foot[:2],axis=1))
        rows = np.concatenate((rows,[foot+.68*(rows[-1]-foot)-(0,0,rad*.38),foot+.32*(rows[-1]-foot)-(0,0,rad*.55)]))
    rows[1:-1] = .6*rows[1:-1]+.2*(rows[:-2]+rows[2:])
    rings = [rows[0]]
    for j in range(len(rows)-1):
        p,q = rows[j:j+2]
        a,d = rows[max(j-1,0)],rows[min(j+2,len(rows)-1)]
        rings.extend([.5625*(p+q)-.0625*(a+d),q])
    v,f = bridge_rings(rings)
    cool = 2 if levels[0]["tone"]>1.5 else 0
    mean = np.mean([l["tone"]-cool for l in levels])
    bias = [.1]*len(v)
    if cap:
        bias[:n] = [cap[0]]*n
        bias[n:2*n] = [cap[0]*.8]*n
        v.append(tuple(np.mean(rings[0],axis=0)+(0,0,cap[1])))
        bias.append(cap[0])
        f.extend((i,(i+1)%n,len(v)-1) for i in range(n))
    if close:
        start = (len(rings)-1)*n
        v.append(tuple(np.mean(rings[-1],axis=0)-(0,0,.18 if cap else 1.3)))
        bias.append(.05)
        f.extend((start+(i+1)%n,start+i,len(v)-1) for i in range(n))
    tone = [cool+min(.99,max(.12,(mean if cap else .79+.006*p[2])+.105*math.sin(p[2]*.49+.04*p[0]+.03*p[1]))) for p in v]
    if visual is not None:
        original = np.asarray(v)
        b.rock_collision[len(b.rows)] = original
        v = visual(original)
        for i in range(n * 2, len(v) - 2 - 4 * n, n):
            rise = np.mean(v[i - n:i, 2] - v[i:i + n, 2])
            if rise > 0 and cap[0] > .5:
                reach = np.linalg.norm(v[i:i + n, :2] - v[i - n:i, :2], axis=1)
                bias[i:i + n] = np.clip(.1 + .32 * (reach / rise - .38), .1, .54).tolist()
    b.add(v,f,bias,tone,[cover(p) for p in v])



def layer_tone(z):
    return .76 + .32 * noise.noise(Vector((3.7, 1.3, z * .13)))


def rock_shoulder(rows, phase, foot=0.0, height=1.0, base=0.0, strength=1.0, cool=False):
    rings = np.array(rows, dtype=float)
    center = rings.mean(axis=1, keepdims=True)
    xy = rings[:, :, :2] - center[:, :, :2]
    angle = np.arctan2(xy[:, :, 1], xy[:, :, 0]) - phase
    t = (center[:, :, 2] - base) / height
    u = np.clip(t, 0, 1)
    facet = np.cos(math.pi / 5) / np.cos((angle + math.pi / 5) % (TAU / 5) - math.pi / 5)
    ledge = np.zeros_like(u)
    for h in (.28 + .055 * math.sin(phase), .56 + .06 * math.cos(phase), .81 + .035 * math.sin(phase * 1.7)):
        ledge += np.clip((u - h + .016) / .032, 0, 1)
    skirt = (1.0 - u) ** 1.15
    scale = np.maximum(0.46, 1 + strength * (facet - .86 + .11 * np.sin(3 * angle + phase) +
                            .08 * np.cos(2 * angle) + .34 + .50 * skirt - .195 * ledge))
    if cool:
        steps = np.zeros_like(u)
        for h in (.31 + .055 * math.sin(phase), .66 + .06 * math.cos(phase)):
            blend = np.clip((u - h + .055) / .11, 0, 1)
            steps += blend * blend * (3 - 2 * blend)
        broad = 1.46 + .28 * skirt - .23 * steps + .075 * np.sin(2 * angle + phase + 1.6 * u)
        scale = .35 * scale + .65 * broad
        scale = .6 * scale + .2 * (np.roll(scale, 1, 1) + np.roll(scale, -1, 1))
    if foot:
        scale = 1 + (scale - 1) * np.clip(1 + t * height / foot, 0, 1)
    xy *= scale[:, :, None]
    xy[:, :, 0] *= 1 + strength * .18
    xy[:, :, 1] += .14 * strength * xy[:, :, 0]
    rings[:, :, :2] = center[:, :, :2] + xy
    if len(rings) >= 3:
        rings[:2, :, 2] = .22 * rings[:2, :, 2] + .78 * rings[:2, :, 2].mean(axis=1, keepdims=True)
    if cool:
        z = rings[:, :, 2]
        direction = 1 if z[-1].mean() > z[0].mean() else -1
        levels = direction * z.mean(axis=1, keepdims=True)
        offset = np.arange(len(z))[:, None] * height * .0005
        levels = np.maximum.accumulate(levels - offset) + offset
        gap = np.diff(levels, axis=0)
        margin = .42 * np.minimum(np.vstack((gap[:1], gap)), np.vstack((gap, gap[-1:])))
        z[:] = direction * levels + np.clip(z - z.mean(axis=1, keepdims=True), -margin, margin)
    return rings


def pillar_rings(v, sides, seed, cool=False):
    rings = np.array(v, dtype=float).reshape(-1, sides, 3)
    zs = rings[:, :, 2]
    rings = rock_shoulder(rings, seed * 1.73, height=max(1.0, float(zs.max() - zs.min())), base=float(zs.min()), strength=.72, cool=cool)
    rings[-3:, :, 2] = .35 * rings[-3:, :, 2] + .65 * rings[-3:, :, 2].mean(axis=1, keepdims=True)
    return rings


def crag(b, r, at, wide, tall, cover, foot=0.0, cool=False, point=.62, lean=None, squash=.85, moss=True, deep=False):
    n = r.choice((5, 6, 6, 7))
    turn = r.random() * TAU
    ang = [turn + TAU * (i + r.uniform(-.2, .2)) / n for i in range(n)]
    base = [r.uniform(.84, 1.14) for _ in range(n)]
    spin = r.random() * math.pi
    lean = lean or (r.uniform(-.05, .05), r.uniform(-.05, .05))
    total = tall + foot
    count = max(2, round(total / max(3.6, min(10, wide * r.uniform(.85, 1.15)))))
    cuts = [0] + sorted((i + r.uniform(-.36, .36)) / count for i in range(1, count)) + [1]
    slope = (r.uniform(-.16, .16), r.uniform(-.16, .16))

    def factor(t):
        z = t * total - foot
        if z < 0:
            return .39 + .61 * (1 + z / foot) ** .54
        u = z / tall
        return 1 - (1 - point) * u ** 1.3

    def ring(t, jitter, grow):
        k = factor(t) * wide * grow
        z = t * total - foot
        corner = []
        for i in range(n):
            x, y = math.cos(ang[i]) * base[i] * k * jitter[i], math.sin(ang[i]) * base[i] * k * jitter[i] * squash
            x, y = x * math.cos(spin) - y * math.sin(spin), x * math.sin(spin) + y * math.cos(spin)
            corner.append(Vector((at[0] + x + lean[0] * z, at[1] + y + lean[1] * z, at[2] + z + (x * slope[0] + y * slope[1]) * min(1, t * 2.5))))
        out = []
        for i in range(n):
            p, a, c = corner[i], corner[i - 1], corner[(i + 1) % n]
            for j in (-1,0,1):
                u = turn + TAU * (i+j/3) / n
                h = Vector((math.cos(u)*k,math.sin(u)*k*squash))
                h.rotate(Matrix.Rotation(spin,2))
                q = Vector((at[0]+h.x+lean[0]*z,at[1]+h.y+lean[1]*z,at[2]+z+(h.x*slope[0]+h.y*slope[1])*min(1,t*2.5)))
                out.append(tuple(q.lerp(p.lerp(a if j<0 else c,abs(j)*.33),.22)))
        return out

    levels = []
    shade = r.uniform(-.09, .09)
    for k in reversed(range(count)):
        jit = [r.uniform(.93, 1.07) for _ in range(n)]
        grow = r.uniform(.94, 1.06)
        tone = layer_tone(at[2] + (cuts[k] + cuts[k + 1]) / 2 * total - foot) + shade + r.uniform(-.05, .05) - (.16 if deep else 0)
        levels.append({"top": ring(cuts[k + 1], jit, grow), "low": ring(cuts[k], jit, grow * 1.02), "tone": tone + (2 if cool else 0), "ledge": .12 if cool or r.random() < .45 else .5})
    start = len(b.rows)
    b.owner = b.far.owner = (at[0], at[1])
    phase = turn + spin
    strength = .86 if cool else .96

    def shoulder(rows):
        return rock_shoulder(rows, phase, foot, tall, at[2], strength, cool=cool)

    def shape_wall(original):
        rows = original[:-2].reshape(-1, 3 * n, 3).copy()
        for h in (.31 + .055 * math.sin(phase), .66 + .06 * math.cos(phase)):
            z = at[2] + h * tall
            j = min(len(rows) - 3, max(3, int(np.argmin(abs(rows[:, :, 2].mean(axis=1) - z)))))
            if rows[j - 1, :, 2].mean() > z + .04 * tall and rows[j + 2, :, 2].mean() < z - .04 * tall:
                for idx, delta in ((j, .025), (j + 1, -.025)):
                    rows[idx, :, 2] += z + delta * tall - rows[idx, :, 2].mean()
        shaped = shoulder(rows)
        return np.vstack((shaped.reshape(-1, 3), original[-2:]))

    strata(b, levels, cover, min(.5, wide * .09), (.12 if not moss else .55, .10), visual=shape_wall)
    even = [1.0] * n
    steps = {0.0, 1.0, .965, foot / total}
    for h in (.31 + .055 * math.sin(phase), .66 + .06 * math.cos(phase)):
        steps.update((foot + tall * (h + delta)) / total for delta in (-.026, .026))
    steps = sorted(steps)
    rings = [pull(ring(t, even, .965),min(.5,wide*.09)*(2.6 if t==1 else .54 if t==.965 else 0)) for t in reversed(steps)]
    rings = shoulder(rings).tolist()
    center = np.mean(rings[-1],axis=0)
    bottom = np.array(rings[-1])-center
    rad = np.mean(np.linalg.norm(bottom[:,:2],axis=1))
    rings.append((center+.69*bottom-(0,0,rad*.36)).tolist())
    v, f = bridge_rings(rings)
    start_bottom = len(v)-3*n
    v.append(tuple(center-(0,0,rad*.6)))
    f = [k for q in f for k in ((q[0], q[1], q[2]), (q[0], q[2], q[3]))]
    f.extend((start_bottom+(i+1)%(3*n),start_bottom+i,len(v)-1) for i in range(3*n))
    walls, w = len(f), 3 * n
    mean = sum(lv["tone"] % 2 if cool else lv["tone"] for lv in levels) / len(levels)
    tone = .5 * mean + .33 - (.05 if deep else 0) + (2 if cool else 0)
    top = rings[0]
    lid = [*top, (sum(p[0] for p in top) / w, sum(p[1] for p in top) / w, sum(p[2] for p in top) / w + .25)]
    lid_f = [(i, (i + 1) % w, w) for i in range(w)]
    side = unify.smooth_normals(v, f)
    hull = unify.Hull(v + lid, f + [tuple(i + len(v) for i in q) for q in lid_f], list(side) + [(0, 0, 1)] * len(lid))

    def rule(p):
        k, push, face = hull.reach(p)
        return k, push, tone, (.55 if moss else .12) if face >= walls else .1

    b.settle(start, rule)
    b.far.add(v, f, .1, tone, [cover(p) for p in v])
    b.far.add(lid, lid_f, .55 if moss else .12, tone, [cover(p) for p in lid], (0, 0, 1))


def boulder(b, r, at, size, cover, cool=True):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm,subdivisions=3 if size < 1.85 else 4,radius=1)
    samples = []
    for _ in range(13):
        d = Vector((r.gauss(0,1),r.gauss(0,1),r.gauss(0,.8))).normalized()*r.uniform(.86,1.08)
        samples.append(d)
    for vertex in bm.verts:
        p = vertex.co.copy()
        k = .66 + .0325 * math.log(sum(math.exp(8 * p.dot(q)) for q in samples))
        vertex.co = (p.x*k,p.y*k*.84,p.z*k*.72)
    bm.verts.index_update()
    m = trs(at[0], at[1], at[2] + size * .30, r.random() * TAU, size, r.uniform(-.2, .2), r.uniform(-.2, .2))
    v = [tuple(m @ p.co) for p in bm.verts]
    f = [tuple(p.index for p in q.verts) for q in bm.faces]
    bm.free()
    b.add(v, f, .28 if r.random() < .4 else 0.0, (2 if cool else 0) + r.uniform(.45, .85), [cover(p) for p in v])


LIP = (-.72, -.38, -.16, -.055, .1, .34, .68)


def roll(h, d, low, high):
    if abs(d) >= .73 or high <= low:
        return h
    k = min(.38, (high - low) * .24)
    return float(np.interp(d, LIP, (high, high - .12*k, high - .48*k, high - k, low + k, low + .19*k, low)))


def rounded_height(x, y):
    h = height(x, y, True)
    if island.cliff_d((x,y)) >= -1 or island.water_d((x,y)) < 3:
        return h
    for center, radii, dist in [(island.TERR, [rad for rad, _ in island.STEPS], island.terr_r(x,y))] + [(m[0], [mesa_edge(m, math.atan2(y-m[0][1],x-m[0][0]))], math.hypot(x-m[0][0],y-m[0][1])) for m in MESAS]:
        for rad in radii:
            if abs(dist-rad) < .73:
                d = Vector((x,y)) - Vector(center)
                edge = Vector(center) + d * (rad/dist)
                delta = d.normalized() * 1.0
                return roll(h,dist-rad,height(*(edge+delta)),height(*(edge-delta)))
    return h


def terrain(b, paint):
    outline = outline_points()
    pts, edges = list(outline), [(i, (i + 1) % len(outline)) for i in range(len(outline))]
    keep = lambda p, m=1.4: math.hypot(*p) < radius(math.atan2(p[1], p[0])) - m

    def chain(ps, closed, ok):
        last = first = None
        for p in ps:
            if not ok(p):
                last = None
                continue
            pts.append(p)
            i = len(pts) - 1
            if first is None and p is ps[0]:
                first = i
            if last is not None:
                edges.append((last, i))
            last = i
        if closed and first is not None and last is not None and last != first:
            edges.append((last, first))

    dry = lambda p: keep(p) and island.cliff_d(p) < -1 and island.water_d(p) > 3.2
    for rad, _ in island.STEPS:
        n = int(rad * 6)
        for e in LIP:
            ring = []
            for i in range(n):
                a = TAU * i / n
                q = (rad + e) / (1 + .06 * math.sin(3 * a + .6))
                ring.append((island.TERR[0] + math.cos(a) * q, island.TERR[1] + math.sin(a) * q))
            chain(ring, True, dry)
    outside = lambda p: island.terr_r(*p) > island.STEPS[0][0] + 1.2
    for m in MESAS:
        ex, ey = math.cos(m[3]), math.sin(m[3])
        n = int(m[1] * 6)

        def ok(p):
            dx, dy = p[0] - m[0][0], p[1] - m[0][1]
            return dry(p) and outside(p) and not (dx * ex + dy * ey > 0 and abs(dx * -ey + dy * ex) < 4.2)

        for e in LIP:
            chain([(m[0][0] + math.cos(a) * (mesa_edge(m, a) + e), m[0][1] + math.sin(a) * (mesa_edge(m, a) + e)) for a in [TAU * i / n for i in range(n)]], True, ok)
        for s in (-4.5, -RAMP_HALF, 0, RAMP_HALF, 4.5):
            for k in range(int(m[4] / 1.8) + 2):
                q = mesa_edge(m, m[3]) - .4 + k * 1.8
                p = (m[0][0] + ex * q - ey * s, m[0][1] + ey * q + ex * s)
                if dry(p) and outside(p):
                    pts.append(p)
    bank = []
    for a, z in zip(island.POND, island.POND[1:] + island.POND[:1]):
        for i in range(5):
            p = Vector(a).lerp(Vector(z), i / 5)
            d = (p - Vector((2, 22))).normalized()
            bank.extend(tuple(p + d * e) for e in np.arange(-3, 3.6, .55))
    for p, q in zip(island.STREAM, island.STREAM[1:]):
        p, q = Vector(p), Vector(q)
        side = Vector((-(q - p).y, (q - p).x)).normalized()
        n = max(2, int((q - p).length / 2.4))
        for k in range(n):
            w = p.lerp(q, k / n)
            bank += [(w.x + side.x * e, w.y + side.y * e) for e in (-5.9, -4.8, -3.6, -2, 0, 2, 3.6, 4.8, 5.9)]
    for p, q in zip(island.CLIFF, island.CLIFF[1:]):
        p, q = Vector(p), Vector(q)
        side = Vector((-(q - p).y, (q - p).x)).normalized()
        n = max(2, int((q - p).length / 4))
        bank += [tuple(p.lerp(q, k / n) + side * e) for k in range(n) for e in (-.2, 1.3, 2.2, 3.4)]
    cells = {}

    def crowded(p, gap):
        c = (int(p[0] // 3), int(p[1] // 3))
        return any(math.hypot(q[0] - p[0], q[1] - p[1]) < gap for u in (-1, 0, 1) for w in (-1, 0, 1) for q in cells.get((c[0] + u, c[1] + w), ()))

    def note(p):
        cells.setdefault((int(p[0] // 3), int(p[1] // 3)), []).append(p)

    for p in pts:
        note(p)
    for x in np.arange(-21,-5,.36):
        for y in np.arange(-1,9,.36):
            if abs(island.water_d((x,y))) < 2.6:
                bank.append((x,y))
    for p in bank:
        if keep(p) and not crowded(p, .34):
            pts.append(p)
            note(p)
    for j in range(-42, 43):
        for i in range(-40, 41):
            p = ((i + .5 * (j % 2)) * 3.3 + rnd.uniform(-.8, .8), j * 2.87 + rnd.uniform(-.8, .8))
            if keep(p) and not crowded(p, 1.4):
                pts.append(p)
    v2, _, tris, *_ = delaunay_2d_cdt([Vector(p) for p in pts], edges, [list(range(len(outline)))], 1, 1e-4)
    v = [Vector((p.x, p.y, rounded_height(p.x, p.y))) for p in v2]
    turf, wall = [], []
    for t in tris:
        a, c, d = (v[i] for i in t)
        k = (c - a).cross(d - a)
        if k.z < 0:
            t, k = tuple(reversed(t)), -k
        k.normalize()
        (turf if k.z > .70 else wall).append(tuple(t))
    solid = ([tuple(p) for p in v], turf + wall)
    cover, bias = [], []
    for p in v:
        d = island.water_d(p.xy)
        cover.append(tuple(paint(p if d < 1.4 else Vector((p.x,p.y,9)), UP)))
        bias.append(.19 + .36 * island.sstep(.25,1.65,d))
    b.add(v, turf + wall, bias, .95, cover)
    return outline, solid


def body(a, z):
    d = Vector((math.cos(a), math.sin(a), 0))
    near = abs((a - FALL_ANGLE + math.pi) % TAU - math.pi)
    k = max(0, min(1, z / 40)) * island.sstep(.12, .45, near)
    wave = .30 * noise.noise(d * 2.3 + Vector((5, 1, z * .006))) + .16 * noise.noise(d * 5.5 + Vector((2, 7, z * .008)))
    return radius(a) * float(np.interp(z, BODY_Z, BODY_K)) * (1 + k * wave)


def skirt(b, outline, cover):
    r = random.Random(91)
    n, m = len(CORNERS), len(SAMPLES)
    tops = [rounded_height(*p) for p in outline]
    table = [(0, 1.0, 0, 1), (-.7, .985, .92, 1), (-5.6, .998, .80, .8), (-9.4, .972, .94, .6), (-14.5, .985, .62, .4), (-18.0, .945, .86, .2), (-24.5, .93, .46, 0),
             (-31.0, .86, .34, 0), (-38.5, .775, .52, 0), (-47.0, .645, .30, 0), (-57.5, .47, .40, 0), (-69.0, .27, .24, 0), (-84.0, 0, 0, 0)]
    zj = [[(1 if 1 < j else 0) * r.uniform(-1, 1) * min(4.6, .55 + .085 * -row[0]) for _ in range(n)] for j, row in enumerate(table)]
    lump = [r.uniform(-1, 1) for _ in range(n)]
    lump = [(lump[i - 1] + 2 * lump[i] + lump[(i + 1) % n]) / 4 for i in range(n)]
    push = [[0.0] * n for _ in table]
    for j, at, wide, much in ((4, 2, 3, .055), (5, 7, 4, .075), (3, 12, 2, .05), (6, 11, 4, .10), (4, 16, 3, .06), (6, 20, 3, .09), (5, 24, 3, .07), (3, 28, 2, .05), (6, 30, 4, .10), (7, 5, 4, .11), (7, 15, 4, .12), (7, 26, 3, .11), (4, 33, 2, .05)):
        for k in range(wide):
            push[j][(at + k) % n] = max(push[j][(at + k) % n], much * .62)
            push[j + 1][(at + k) % n] = max(push[j + 1][(at + k) % n], much * .4)

    block = [[r.uniform(-1, 1) * (.020 + .0006 * -row[0]) if j > 1 else 0 for _ in range(n)] for j, row in enumerate(table)]

    def fall_near(i):
        return abs((ANGLES[i] - FALL_ANGLE + math.pi) % TAU - math.pi) < .22

    def ring(j, edge, deep):
        out = []
        for i in range(n):
            pair = []
            for c in (i, (i + 1) % n):
                k = table[j][1]
                q = 0 if fall_near(c) else push[j][c]
                g = 1 + (jit[j][c] if j else 0) + q + lump[c] * .20 * max(0, -table[j][0] - 12) / 60
                pair.append((k * g * (.985 if deep and j else 1), table[edge][0] * (1 + lump[c] * .16 * (edge > 5)) + zj[edge][c]))
            for s, t in enumerate(SAMPLES):
                x, y = outline[i * m + s]
                k = block[j][i] + pair[0][0] + (pair[1][0] - pair[0][0]) * t
                z = pair[0][1] + (pair[1][1] - pair[0][1]) * t
                out.append((x * k, y * k, z + tops[i * m + s] * table[edge][3]))
        return out

    jit = [[r.uniform(-1, 1) * (.008 + .0006 * -row[0]) for _ in range(n)] for row in table]
    levels = []
    for j in range(len(table) - 1):
        moss = [push[j][i] > 0 and not fall_near(i) for i in range(n)]
        ledge = [.62 if moss[i] or moss[(i + 1) % n] else .1 for i in range(n) for _ in range(m)]
        lv = {"top": ring(j, j, False), "low": ring(j, j + 1, True), "tone": table[j][2], "soft": .55 if j else .5}
        lv["ledge"] = ledge * 2
        if j == 0:
            lv["top"] = [(x, y, h) for (x, y), h in zip(outline, tops)]
            lv["low"] = [(x * 1.0, y * 1.0, h - 1.25 - .9 * abs(noise.noise(Vector((x * .11, y * .11, 3))))) for (x, y), h in zip(outline, tops)]
        levels.append(lv)
    lip = levels.pop(0)
    out = [Vector(p).normalized() for p in outline]
    grow = lambda p, d, k, z: (p[0] + d.x * k, p[1] + d.y * k, p[2] + z)
    rows = [[grow(p, d, 0, 0) for p, d in zip(lip["top"], out)], [grow(p, d, .55, -.12) for p, d in zip(lip["top"], out)], [grow(p, d, .85, -.5) for p, d in zip(lip["top"], out)],
            [grow(p, d, .6, 0) for p, d in zip(lip["low"], out)], [grow(p, d, -1.8, .1) for p, d in zip(lip["low"], out)]]
    v, f = bridge_rings(rows)
    tint = [tuple(c * (1.0 if i < len(outline) else .93 if i < 3 * len(outline) else .80) for c in cover(p)) for i, p in enumerate(v)]
    b.add(v, f, 1.0, .9, tint)
    start = len(b.rows)
    strata(b, levels, cover, .55)

    def rule(p):
        a, reach = math.atan2(p[1], p[0]), math.hypot(p[0], p[1])
        s, t = (Vector((math.cos(q), math.sin(q))) * body(q, -p[2]) for q in (a - .05, a + .05))
        out = Vector(((t - s).y, -(t - s).x)).normalized()
        deep = max(0, min(1, -p[2] / 80))
        n = Vector((out.x, out.y, -.2 - 1.1 * deep)).normalized()
        flat = Vector((math.cos(a), math.sin(a)))
        want = body(a, -p[2])
        push = (want - reach) * max(.3, n.xy.dot(flat)) if reach > .5 else 0
        return n, max(-9, min(9, push)), .80 - .36 * deep, .1

    b.settle(start, rule)
    return rows


def rocks(b, cover):
    r = random.Random(318)
    line = island.CLIFF
    spots = []
    for p, q in zip(line, line[1:]):
        p, q = Vector(p), Vector(q)
        out = Vector(((q - p).y, -(q - p).x)).normalized()
        n = max(1, round((q - p).length / 7.6))
        for k in range(n):
            spots.append((p.lerp(q, (k + .5) / n), out))
    inside = lambda q, m: q.length < radius(math.atan2(q.y, q.x)) - m
    arch = Vector(island.ARCH)
    fall = Vector(island.FALL)
    for q, out in spots:
        wide = r.uniform(4.6, 6.6)
        near = abs(q.x - fall.x) < 20 and q.y > 38
        q = q - out * r.uniform(1.0, 2.4)
        if not inside(q, -2) or (q - arch).length < 9.4 or abs(q.x - fall.x) < 9.6 and q.y > 38:
            continue
        crag(b, r, (q.x, q.y, -1.5), wide, r.uniform(20, 27.5), cover, cool=near, point=.78, moss=not near)
        if r.random() < .8:
            w = q + out * r.uniform(3.6, 5.2) + Vector((-out.y, out.x)) * r.uniform(-3.5, 3.5)
            if inside(w, 2) and (w - arch).length > 9.5 and abs(w.x - fall.x) > 8.5:
                crag(b, r, (w.x, w.y, -1.5), r.uniform(2.6, 3.9), r.uniform(7.5, 15), cover, cool=near, point=.7, moss=not near)
    for x, y, w, h, cool in ((-9.6, 47.2, 3.6, 24, True), (-12.2, 43.4, 2.9, 15.5, True), (-15.4, 40.2, 2.4, 9, True), (3.8, 47.2, 3.6, 25.5, True), (6.6, 43.0, 2.9, 17, True), (10.4, 40.4, 2.3, 10, True),
                             (-56.4, 33.5, 4.4, 19, False), (-55.8, 27.4, 2.2, 10.5, False), (-37.4, 39.0, 4.2, 21, False), (-46.8, 39.6, 7.0, 25.5, False)):
        crag(b, r, (x, y, -1.5), w, h, cover, cool=cool, point=.76, moss=not cool)
    for x, y, w, h, foot, point, lean in ((-85, 41, 14.5, 66, 24, .34, (.05, -.03)), (-72, 54, 11, 45, 10, .46, (.02, .03)), (-94, 25, 9.5, 37, 22, .5, (-.03, .0)), (-98, 10, 7, 21, 16, .6, (-.05, 0)),
                                         (-70, 70, 9, 33, 16, .55, (0, .05)), (-77, 28, 6.5, 30, 4, .5, (.05, -.02)), (-83, 16, 5, 15, 4, .6, (0, 0)), (93, 45, 11, 42, 24, .44, (-.05, .03)), (84, 60, 8.5, 29, 16, .55, (0, .04)),
                                         (99, 27, 8.5, 28, 22, .55, (.03, 0)), (100, 12, 6, 15, 14, .6, (.05, 0))):
        crag(b, r, (x, y, 0), w, h, cover, foot=foot, point=point, lean=lean)
        turn = r.random() * TAU
        for k in range(2 if w > 10 else 1 if w > 9 else 0):
            a = turn + k * r.uniform(1.8, 2.8)
            crag(b, r, (x + math.cos(a) * w * .72, y + math.sin(a) * w * .66, 0), w * r.uniform(.42, .52), h * r.uniform(.45, .68), cover, foot=foot * .6, point=.66, lean=lean)
    for x, y, z, w, h, foot, point, lean in ((-138, -20, -46, 10, 48, 34, .26, (.07, .02)), (-150, -6, -56, 7.5, 34, 26, .3, (-.05, .04)), (144, -14, -42, 10, 50, 34, .24, (.09, .0)), (155, -2, -54, 7, 34, 24, .3, (.12, .04))):
        crag(b, r, (x, y, z), w, h, cover, foot=foot, point=point, lean=lean, deep=True)
    for a, k, w, h in ((-2.5, .60, 13, 30), (-1.2, .62, 15, 34), (-.3, .60, 13, 28), (.8, .58, 15, 32), (1.9, .58, 14, 30), (2.9, .60, 13, 31), (.2, .24, 17, 34)):
        crag(b, r, (math.cos(a) * 100 * k, math.sin(a) * 100 * k, -44), w, 14, cover, foot=h, point=.95, deep=True)


def stones(b, cover):
    r = random.Random(55)
    used = []

    def put(x, y, size, cool=True, sink=.12):
        if math.hypot(x, y) > radius(math.atan2(y, x)) - 1.2 or any(math.hypot(x - p[0], y - p[1]) < (size + p[2]) * .75 for p in used):
            return
        used.append((x, y, size))
        boulder(b, r, (x, y, height(x, y) - size * sink), size, cover, cool)

    a = Vector((math.cos(FALL_ANGLE), math.sin(FALL_ANGLE)))
    s = Vector((-a.y, a.x))
    for k, w, z in ((3.5, 7.6, 2.6), (3.2, -7.8, 2.9), (9, 7.4, 1.5), (10, -7.2, 1.3), (6.5, 10.2, 1.4)):
        q = a * (radius(FALL_ANGLE) - k) + s * w
        put(q.x, q.y, z)
    for x, y, z in ((-9, -53, 2.6), (-5.5, -55.5, 1.5), (-36, -47, 2.1), (-33.5, -50, 1.2), (27, -40, 2.4), (30.5, -41, 1.6), (33, -38.5, 1.0), (62, -20, 1.6), (64.5, -21.5, 1.0), (24, 41, 1.9), (-22, 32, 2.6), (-24.5, 28.5, 1.7), (-27, 8, 2.3), (-24, 5.5, 1.3), (-60, 4, 2.0), (16, 5.0, 1.3)):
        put(x, y, z)
    line = island.STREAM
    for i in range(len(line) - 1):
        for side in (-1, 1):
            if r.random() < .62:
                p, q = Vector(line[i]), Vector(line[i + 1])
                d = (q - p).normalized()
                w = p.lerp(q, r.random()) + Vector((-d.y, d.x)) * side * r.uniform(5.0, 6.4)
                if (w - Vector(island.BRIDGE)).length > 9 and island.water_d(w) > 1.2 and island.cliff_d(w) < -4:
                    put(w.x, w.y, r.uniform(.6, 1.5))
    for i in range(0, 44, 2):
        p = Vector(island.POND[i])
        d = (p - Vector((2, 22))).normalized()
        w = p + d * r.uniform(1.4, 2.6)
        if r.random() < .7 and island.cliff_d(w) < -3 and (w - Vector(island.ALTAR)).length > 15 and island.water_d(w) > .8:
            put(w.x, w.y, r.uniform(.6, 1.7))
    spots = 0
    while spots < 34:
        a, d = r.random() * TAU, 94 * math.sqrt(r.random())
        x, y = math.cos(a) * d, math.sin(a) * d
        if free(x, y, 1.0):
            put(x, y, r.uniform(.7, 1.6), r.random() < .75)
            spots += 1
    for x, y, h in ((-103, -4, .8), (-100, -18, 1.0)):
        put(x, y, h)
    return used


def free(x, y, pad=0.0):
    if math.hypot(x, y) > radius(math.atan2(y, x)) - 2.6 - pad or island.water_d((x, y)) < 2.6 + pad:
        return False
    if -6.5 - pad < island.cliff_d((x, y)) < 5.5 + pad:
        return False
    if any(math.hypot(x - q[0], y - q[1]) < rad + pad for q, rad in KEEP):
        return False
    if any(island.line_dist((x, y), p) < 2.3 + pad for p in PATHS):
        return False
    w = Vector((x - island.TERR[0], y - island.TERR[1]))
    if 0 < w.dot(CLIMB) < 47 and abs(w.x * -CLIMB.y + w.y * CLIMB.x) < 2.9 + pad:
        return False
    rr = island.terr_r(x, y)
    if any(abs(rr - rad) < .7 + pad * .35 for rad, _ in island.STEPS):
        return False
    for m in MESAS:
        dx, dy = x - m[0][0], y - m[0][1]
        if abs(math.hypot(dx, dy) - mesa_edge(m, math.atan2(dy, dx))) < .7 + pad * .35 and rr > island.STEPS[0][0]:
            return False
    return True


def needle_layers(seed, sides=11, distant=False):
    tiers = 4 + seed % 2
    for layer in range(tiers):
        t = layer / (tiers - 1)
        phase = seed * 1.63 + layer * 2.4
        radius = 2.15 * (1 - t) ** .85 + .62 + .24 * t
        z = .85 + 4.6 * t
        height = 4.6 / (tiers - 1) + .79 if layer + 1 < tiers else 1.8
        profile = [(.88, .05, 0), (.69, .40, 2)] if distant else [
            (.34, .04, 0), (.97, .07, 0), (1.0, .14, 0), (.86, .34, 2), (.45, .74, 2)]
        v, f, color = [], [], []
        for r, h, tint in profile:
            for i in range(sides):
                a = TAU * i / sides + phase
                lobe = math.cos((sides // 2) * (a - phase)) + .36 * math.sin(3 * a + seed)
                reach = radius * r * (1 + r * (.18 * lobe + .09 * math.sin(a + phase)))
                drop = r * r * (.16 * lobe + .085 * math.cos(a - phase))
                v.append((reach * math.cos(a) + .13 * math.sin(phase) * (1 - h),
                          reach * math.sin(a) + .11 * math.cos(phase) * (1 - h), z + h * height - drop))
                color.append(tint)
        top = len(v)
        v.extend([(0, 0, z + height), (0, 0, z + .05)])
        color.extend([2, 0])
        for i in range(sides):
            j = (i + 1) % sides
            f.extend([(top + 1, j, i), (top - sides + i, top - sides + j, top)])
            for b in range(sides, top, sides):
                f.append((b - sides + i, b - sides + j, b + j, b + i))
        yield v, f, color


def fir_mesh(seed, distant):
    light, mid, dark = (Vector(linear(h)[:3]) for h in ("#83A85F", "#628C4C", "#456E42"))
    bark = Vector(linear("#7A5A45")[:3])
    trunk = ring_solid([(.30, -.3), (.20, 1.3)], 5 if distant else 7, "trunk")
    v, f, c = trunk.v, trunk.f, [bark] * len(trunk.v)
    for points, faces, shades in needle_layers(seed, 8 if distant else 9, distant):
        offset = len(v)
        v.extend(points)
        f.extend(tuple(offset + i for i in face) for face in faces)
        c.extend((dark, mid, light)[i] for i in shades)
    return painted(f"fir_{seed}", (v, f), c)


def fir(seed):
    return fir_mesh(seed, False)


def leaf_cloud(points, seed):
    out = []
    for x, y, z in points:
        a = math.atan2(y, x)
        lobes = math.sin(3 * a + seed) + .42 * math.cos(2 * a - seed)
        edge = math.hypot(x, y)
        out.append((x * (1.06 + .078 * lobes), y * (.96 + .072 * lobes),
                    z * .88 + edge * (.042 * lobes + .065 * math.sin(a + seed))))
    return out


def oak(seed, cols, spread=1.75):
    r = random.Random(seed)
    s = Shape()
    n = 7

    def limb(path, a, z):
        v, f = [], []
        for j, p in enumerate(path):
            k = a + (z - a) * j / (len(path) - 1)
            v += [(p[0] + math.cos(TAU * i / n) * k, p[1] + math.sin(TAU * i / n) * k, p[2]) for i in range(n)]
        for j in range(len(path) - 1):
            f += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(n)]
        f += [tuple(reversed(range(n))), tuple(range(len(v) - n, len(v)))]
        s.add(v, f, "trunk")

    bend = r.uniform(.25, .55)
    limb([(0, 0, -.3), (-.09, .03, .25), (-bend * .34, .09, 1.2), (bend, .1, 2.2), (bend * .85, 0, 3.0)], .46, .17)
    for j in range(4):
        a = seed + j * 2.4
        dx, dy = math.cos(a), math.sin(a)
        limb([(dx * 1.0, dy * 1.0, -.14), (dx * .52, dy * .52, .22), (0, 0, .88)], .14, .24)
    crown = [(bend * .8, 0, 4.18, 1.54)]
    for k in range(6):
        a = TAU * k / 6 + r.uniform(-.3, .3)
        d = spread * r.uniform(.78, 1.08)
        z = r.uniform(2.95, 3.9)
        crown.append((bend + math.cos(a) * d, math.sin(a) * d, z, r.uniform(.95, 1.38)))
        if k % 2 == 0:
            limb([(bend * .74, .08, 1.96), (bend + math.cos(a) * d * .5, math.sin(a) * d * .5, 2.6), (bend + math.cos(a) * d * .86, math.sin(a) * d * .86, z - .27)], .17, .10)
    for k, (x, y, z, rad) in enumerate(crown):
        q = ico(3 if k == 0 else 2, cols[0], .20, seed * 7 + k, (rad, rad, rad * .80), 1.8)
        q.v = leaf_cloud(q.v, seed + k)
        q.c = island.shaded(q, cols, r)
        s.merge(q, trs(x, y, z))
        a = seed + k * 2.4
        bud = ico(2, cols[0], .13, seed + k, (rad * .64, rad * .56, rad * .45))
        bud.v = leaf_cloud(bud.v, a)
        bud.c = island.shaded(bud, cols, r)
        s.merge(bud, trs(x + math.cos(a) * rad * .73, y + math.sin(a) * rad * .73, z + rad * .22))
    return s


def shrub(seed):
    r = random.Random(seed)
    s = Shape()
    for k, (x, y, rad) in enumerate(((0, 0, .72), (.62, .16, .52), (-.55, .28, .50), (.08, -.55, .46))):
        q = ico(2, "leaf", .16, seed * 5 + k, (rad, rad, rad * .82), 1.9)
        q.v = leaf_cloud(q.v, seed + k)
        q.c = island.shaded(q, ["leaf", "leaf_dark", "grass_light"], r)
        s.merge(q, trs(x, y, rad * .55))
    return s


def models(st):
    leaf = st.material("foliage", wash=.5)
    out = {f"fir_{k}": fir(k + 3) for k in range(4)}
    for k in range(3):
        out[f"oak_{k}"] = st.mesh(f"tree_home{k}", oak(k + 21, ["leaf", "leaf", "leaf_dark", "grass_light"]), leaf, vary=.08)
    for k in range(3):
        out[f"shrub_{k}"] = st.mesh(f"bush_home{k}", shrub(k + 51), leaf, vary=.06)
    for k in range(2):
        out[f"sakura_{k}"] = st.mesh(f"cherry_home{k}", oak(k + 31, ["pink", "pink", "pink_light"], 1.9), leaf, vary=.06)
    return out


def plants(boulders):
    r = random.Random(640)
    out, taken, patches = [], [(x, y, s) for x, y, s in boulders], []

    def put(kind, x, y, scale, gap, pad):
        if not free(x, y, pad) or any(math.hypot(x - q[0], y - q[1]) < gap + q[2] * .6 for q in taken):
            return False
        taken.append((x, y, gap * .6))
        out.append((kind, trs(x, y, height(x, y) - .12, r.random() * TAU, scale, r.uniform(-.04, .04), r.uniform(-.04, .04))))
        return True

    def grove(cx, cy, rad, count, kinds, lo, hi, gap):
        got = tries = 0
        while got < count and tries < count * 40:
            tries += 1
            a, d = r.random() * TAU, math.sqrt(r.random())
            size = lo + (hi - lo) * (1 - d * r.uniform(.6, 1))
            if put(f"{kinds}_{r.randrange({'fir': 4, 'oak': 3, 'sakura': 2, 'bush': 3}[kinds])}", cx + math.cos(a) * d * rad, cy + math.sin(a) * d * rad, size, gap, .7):
                got += 1
        patches.append((cx, cy, rad))

    for g in ((-32, 56, 13, 13), (-14, 66, 10, 9), (16, 64, 8, 8), (8, 82, 14, 14), (-34, 80, 13, 10), (43, 72, 14, 17), (22, -57, 11, 14), (52, -56, 9, 6), (-60, -20, 9, 8), (-66, -37, 9, 6), (72, -30, 10, 9), (-12, -80, 6, 5), (-84, -10, 8, 5), (-52, -66, 8, 6)):
        grove(*g, "fir", 1.0, 1.75, 2.7)
    for g in ((12, 57, 6, 2), (-22, 72, 9, 3), (-70, -4, 7, 3), (-58, 10, 4, 1), (34, 31, 5, 2), (43, 46, 5, 2), (56, 60, 6, 2), (60, 24, 5, 1), (86, 6, 6, 2), (88, -14, 6, 2), (40, -72, 7, 3), (-44, -52, 6, 2), (-80, -28, 6, 2), (56, 88, 7, 3), (64, 12, 5, 1), (10, -72, 6, 2)):
        grove(*g, "oak", 1.35, 2.05, 4.4)
    for x, y, k, scale in ((-55.0, 22.2, 0, 1.55), (-36.8, 27.4, 1, 1.45), (-59.5, 16.5, 1, 1.05), (46, -18, 0, 1.35), (75, 38, 1, 1.2)):
        taken.append((x, y, 2.4))
        out.append((f"sakura_{k}", trs(x, y, height(x, y) - .12, x, scale)))
        patches.append((x, y, 4))
    anchors = []
    for path in PATHS:
        for p, q in zip(path, path[1:]):
            p, q = Vector(p), Vector(q)
            d = (q - p).normalized()
            for k in range(int((q - p).length / 7)):
                side = r.choice((-1, 1)) * r.uniform(4.0, 5.6)
                w = p.lerp(q, r.random()) + Vector((-d.y, d.x)) * side
                anchors.append((w.x, w.y))
    for rad, _ in island.STEPS:
        for _ in range(int(rad / 5)):
            a = r.random() * TAU
            anchors.append((island.TERR[0] + math.cos(a) * (rad + 1.7), island.TERR[1] + math.sin(a) * (rad + 1.7)))
    for m in MESAS:
        for _ in range(4):
            a = r.random() * TAU
            q = mesa_edge(m, a) + r.choice((-2.0, 1.8))
            anchors.append((m[0][0] + math.cos(a) * q, m[0][1] + math.sin(a) * q))
    for i in range(0, len(CORNER_AT), 2):
        p = CORNER_AT[i] * .95
        anchors.append((p.x, p.y))
    for x, y, s in boulders:
        if s > 1.2:
            anchors.append((x + r.uniform(-2, 2), y + r.uniform(-2, 2)))
    for x, y in anchors:
        if island.cliff_d((x, y)) > -4 and island.cliff_d((x, y)) < 6:
            continue
        for _ in range(r.randint(1, 3)):
            put(f"shrub_{r.randrange(3)}", x + r.gauss(0, 1.1), y + r.gauss(0, 1.1), r.uniform(.8, 1.7), .9, .1)
        if r.random() < .5:
            put(f"stone_{r.randrange(5)}", x + r.gauss(0, 1.8), y + r.gauss(0, 1.8), r.uniform(.4, .8), .6, .1)
        patches.append((x, y, 3.2))
    return out, patches


def turf(stock, patches, tile):
    r = random.Random(9)

    def put(kind, x, y, scale, pad):
        if not free(x, y, pad):
            return
        v, c, f, _ = r.choice(stock[kind])
        a, z = r.random() * TAU, height(x, y)
        s, k = math.sin(a) * scale, math.cos(a) * scale
        tile([(p[0] * k - p[1] * s + x, p[0] * s + p[1] * k + y, p[2] * scale + z) for p in v], c, f, (x, y))

    for _ in range(9000):
        a, d = r.random() * TAU, 99 * math.sqrt(r.random())
        x, y = math.cos(a) * d, math.sin(a) * d
        if island.nz(x, y, .16, 3) > -.10:
            put("grass_tufts", x, y, r.uniform(.7, 1.1), -.5)
    for _ in range(3600):
        a, d = r.random() * TAU, 17 * math.sqrt(r.random())
        put("grass_tufts", MESAS[0][0][0] + math.cos(a) * d, MESAS[0][0][1] + math.sin(a) * d, r.uniform(.4, .65), -1.6)
    for cx, cy, rad in patches:
        for _ in range(int(14 + rad * 4)):
            put("wild_flowers" if r.random() < .62 else "grass_tufts", cx + r.gauss(0, rad * .5), cy + r.gauss(0, rad * .5), r.uniform(.7, 1.15), -.5)


def build(paint):
    cover = lambda p: tuple(paint(Vector((p[0], p[1], 9)), UP))
    ground, rock, loose = Build(), Build(), Build()
    rock.far = Build()
    outline, floor = terrain(ground, paint)
    base = Build()
    skirt(base, outline, cover)
    rocks(rock, cover)
    used = stones(loose, cover)
    return {"ground": [ground.object("home_top"), base.object("home_cliff")], "rocks": rock, "stones": loose, "floor": floor, "skirt": base.solid(), "used": used}


def sectors(name, b, cell=60):
    groups = {}
    for row in b.rows:
        c = row[7] or row[0].mean(axis=0)
        groups.setdefault((round(c[0] / cell), round(c[1] / cell)), []).append(row)
    out = []
    first = {}
    start = 0
    for row in b.rows:
        first[id(row[0])] = start
        start += len(row[0])
    for i, rows in enumerate(groups[k] for k in sorted(groups)):
        q = Build()
        for v, f, *rest in rows:
            s = first[id(v)]
            q.rows.append((v, [tuple(k - s + q.count for k in t) for t in f], *rest))
            q.count += len(v)
        out.append(q.object(f"{name}_{i}"))
    return out
