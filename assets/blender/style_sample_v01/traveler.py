import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from kit import *

TAU = 2 * math.pi


def smooth(a, b, x):
    t = max(0, min(1, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def robe_point(th, t, off=0.0):
    front = max(0, -math.sin(th))
    side = abs(math.cos(th))
    r = 0.20 + 0.43 * (t ** 0.92)
    sx, sy = 1.0, 0.86 - 0.10 * front * t
    fold = 0.012 * t * math.cos(8 * th) * (1 - 0.7 * front)
    hem = 0.125 + 0.15 * side ** 3 * smooth(0.55, 1, t)
    z = 0.96 + (hem - 0.96) * t
    r += fold + off
    return Vector((math.cos(th) * r * sx, math.sin(th) * r * sy, z + off * 0.4))


def strip(points, width, normal_of, color, depth=0.007):
    s = Shape()
    n = len(points)
    v, f = [], []
    for i, p in enumerate(points):
        d = (points[min(i + 1, n - 1)] - points[max(i - 1, 0)]).normalized()
        nn = normal_of(i)
        side = d.cross(nn).normalized()
        w = width(i / (n - 1)) if callable(width) else width
        v += [p - side * w, p + side * w, p + side * w * 0.8 + nn * depth, p - side * w * 0.8 + nn * depth]
    for i in range(n - 1):
        a, b = i * 4, i * 4 + 4
        for k in range(4):
            f.append((a + k, a + (k + 1) % 4, b + (k + 1) % 4, b + k))
    return s.add(v, f, color)


def star(r, inner, depth, color, tall=1.35):
    v = [(0, -depth, 0), (0, depth, 0)]
    for i in range(8):
        a = TAU * i / 8
        k = r if i % 2 == 0 else inner
        z = math.sin(a) * k * (tall if i in (2, 6) else 1)
        v.append((math.cos(a) * k, 0, z))
    f = []
    for i in range(8):
        a, b = 2 + i, 2 + (i + 1) % 8
        f += [(0, a, b), (1, b, a)]
    return Shape().add(v, f, color)


def torus(rx, ry, tw, th, color, seg=48, ring=8):
    v, f = [], []
    for i in range(seg):
        a = TAU * i / seg
        for j in range(ring):
            b = TAU * j / ring
            k = tw * math.cos(b)
            v.append((math.cos(a) * (rx + k), math.sin(a) * (ry + k), th * math.sin(b)))
    for i in range(seg):
        for j in range(ring):
            n, m = (i + 1) % seg, (j + 1) % ring
            f.append((i * ring + j, n * ring + j, n * ring + m, i * ring + m))
    return Shape().add(v, f, color)


HEAD = Vector((0.305, 0.292, 0.250))
FACE_K = 0.955


def head_shape(seg=72):
    angles = [0.0]
    a = 0.0
    while a < 1.04:
        a += 0.08
        angles.append(a)
    edge = len(angles) - 1
    extra = [1.07, 1.10, 1.15, 1.21, 1.24, 1.27, 1.30, 1.37, 1.44, 1.48, 1.51, 1.55, 1.62, 1.72, 1.88, 2.05, 2.25, 2.45, 2.65, 2.85, 3.0, 3.1413]
    angles += extra
    bumps = {1.07: 0.985, 1.10: 1.012, 1.15: 1.022, 1.21: 1.018, 1.24: 1.0, 1.27: 0.990, 1.30: 1.008, 1.37: 1.014, 1.44: 1.008, 1.48: 0.988, 1.51: 0.994, 1.55: 1.006}
    v, f, c = [], [], []
    for a in angles:
        k = FACE_K if a <= angles[edge] else bumps.get(a, 1.0)
        for i in range(seg):
            t = TAU * i / seg
            aa = a
            if a > 1.12:
                aa = a + 0.10 * math.sin(t) * smooth(1.12, 1.5, a) * (1 - smooth(1.6, 2.6, a))
            d = Vector((math.sin(aa) * math.cos(t), -math.cos(aa), math.sin(aa) * math.sin(t)))
            v.append((d.x * HEAD.x * k, d.y * HEAD.y * k, d.z * HEAD.z * k))
    for j in range(len(angles) - 1):
        col = "face" if j < edge else "scarf_line" if angles[j] in (1.07, 1.27, 1.48) or j == edge else "scarf"
        for i in range(seg):
            n = (i + 1) % seg
            f.append((j * seg + n, j * seg + i, (j + 1) * seg + i, (j + 1) * seg + n))
            c.append(col)
    return Shape().add(v, f, c)


def face_at(x, z):
    r = HEAD * FACE_K
    y = -r.y * math.sqrt(1 - (x / r.x) ** 2 - (z / r.z) ** 2)
    n = Vector((x / r.x ** 2, y / r.y ** 2, z / r.z ** 2)).normalized()
    return trs(x, y, 1.262 + z, rz=math.atan2(n.x, -n.y), rx=-math.asin(n.z))


def build(st, root=None, line=0.008, halo=0.22, low=False):
    root = root or Matrix.Identity(4)
    cloth = st.material("cloth", wash=5.0, soft=True)
    glow = st.material("glow", emit=1.25)
    dark = st.material("dark", emit=1.0)
    objs = []

    def put(name, shape, mat=cloth, m=None, ln=line, sm=True, shadow=True):
        me = st.mesh(name, shape, mat, smooth=sm)
        objs.append(st.place(me, root @ (m or Matrix.Identity(4)), ln, shadow=shadow))

    seg = 40 if low else 64
    rows = [0, .12, .25, .4, .55, .68, .78, .85, .885, .915, .955, 1.0]
    v, f, c = [], [], []
    for t in rows:
        for i in range(seg):
            v.append(robe_point(TAU * i / seg, t))
    for j in range(len(rows) - 1):
        col = "gold" if j == 7 else "band" if j >= 8 else "cream"
        for i in range(seg):
            n = (i + 1) % seg
            f.append((j * seg + n, j * seg + i, (j + 1) * seg + i, (j + 1) * seg + n))
            c.append(col)
    b = len(v)
    inner = [1.0, .8, .5]
    for k, t in enumerate(inner):
        for i in range(seg):
            p = robe_point(TAU * i / seg, t, -0.018)
            v.append(p)
    last = (len(rows) - 1) * seg
    for i in range(seg):
        n = (i + 1) % seg
        f.append((last + n, last + i, b + i, b + n))
        c.append("gold")
        for k in range(len(inner) - 1):
            f.append((b + k * seg + n, b + k * seg + i, b + (k + 1) * seg + i, b + (k + 1) * seg + n))
            c.append("lavender")
    put("robe", Shape().add(v, f, c))

    v, f, c = [], [], []
    caps = [0, .3, .6, .8, .9, 1.0]
    for t in caps:
        for i in range(seg):
            th = TAU * i / seg
            d_front = abs((th - 1.5 * math.pi + math.pi) % TAU - math.pi)
            d_back = abs((th - 0.5 * math.pi + math.pi) % TAU - math.pi)
            drop = 0.17 - 0.085 * math.exp(-(d_front / 0.32) ** 2) + 0.075 * max(0, 1 - d_back / 0.8)
            r = 0.195 + 0.115 * t ** 0.85 + 0.02 * smooth(.7, 1, t)
            v.append((math.cos(th) * r, math.sin(th) * r * 0.93, 1.0 - drop * t))
    for j in range(len(caps) - 1):
        for i in range(seg):
            n = (i + 1) % seg
            f.append((j * seg + n, j * seg + i, (j + 1) * seg + i, (j + 1) * seg + n))
            c.append("gold" if j == len(caps) - 2 else "cream_light")
    put("capelet", Shape().add(v, f, c))
    put("collar", torus(0.195, 0.18, 0.022, 0.024, "gold", *((32, 6) if low else (48, 8))), m=trs(0, 0, 1.0))

    put("head", head_shape(40 if low else 72), m=trs(0, 0.0, 1.262), ln=line)
    for sx in (-1, 1):
        put("eye", ico(2 if low else 3, "ink", scale=(0.031, 0.012, 0.039)), dark, face_at(0.150 * sx, 0.0), ln=0)
    put("mouth", ico(2 if low else 3, "ink", scale=(0.056, 0.007, 0.0075)), dark, face_at(0, -0.050), ln=0)

    gem = Shape().add([(0, -.032, 0), (.034, 0, 0), (0, .02, 0), (-.034, 0, 0), (0, 0, .052), (0, 0, -.052)],
                      [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5)],
                      ["gold_light", "gold", "gold", "band", "gold", "gold", "gold", "gold_light"])
    put("gem", gem, m=trs(0, -0.250, 0.945, s=1.6, rx=-0.25), sm=False)

    for th, top in ((1.5 * math.pi, .16), (0.5 * math.pi, .30)):
        ts = [top + (0.80 - top) * i / 14 for i in range(15)]
        pts = [robe_point(th, t, 0.001) for t in ts]
        nrm = Vector((math.cos(th), math.sin(th), 0.55)).normalized()
        put("seam", strip(pts, lambda k: 0.006 + 0.010 * k ** 4, lambda i: nrm, "gold"), ln=0)
        p = robe_point(th, 0.83, 0.005)
        put("robe_star", star(0.078, 0.022, 0.014, "gold_light"), m=trs(*p, rz=0 if th > math.pi else math.pi, rx=-0.42), sm=False, ln=line * .6)
    put("back_star", star(0.052, 0.016, 0.012, "gold_light"), m=trs(0, 0.256, 0.900, rz=math.pi, rx=-0.45), sm=False, ln=line * .6)

    for base in (1.5 * math.pi, 0.5 * math.pi):
        for sg in (-1, 1):
            for lean, ln_ in ((-0.10, .10), (0.03, .15), (0.17, .11)):
                th0 = base + sg * 0.80
                pts = []
                for i in range(6 if low else 9):
                    k = i / (5 if low else 8)
                    pts.append(robe_point(th0 - sg * lean * k * 1.6, 0.845 - ln_ * k * 1.15, 0.002))
                nrm = Vector((math.cos(th0), math.sin(th0), 0.5)).normalized()
                put("leaf", strip(pts, lambda k: 0.002 + 0.019 * math.sin(math.pi * min(1, k * 1.05)) ** 1.3, lambda i: nrm, "gold"), ln=0)

    boot = ring_solid([(0.050, 0), (0.066, 0.012), (0.070, 0.045), (0.066, 0.09), (0.056, 0.17), (0.05, 0.24)], 14, "boot", sy=1.18)
    for sx in (-1, 1):
        put("boot", boot, m=trs(0.155 * sx, -0.03, 0, s=(1.2, 1.2, 1)))
    put("halo", torus(0.192, 0.192, 0.040, 0.008, "gold_light", *((40, 6) if low else (56, 8))), glow, trs(0, 0.01, 1.60, rx=halo), ln=line * .5, shadow=False)
    put("halo_edge", torus(0.192, 0.192, 0.047, 0.004, "gold", *((40, 6) if low else (56, 8))), glow, trs(0, 0.01, 1.60, rx=halo), ln=0, shadow=False)
    for x, z, r in ((0, 1.755, .036), (-.30, 1.565, .017), (.30, 1.565, .017), (-.075, 1.735, .007), (.075, 1.735, .007)):
        put("spark", star(r, r * .25, r * .2, "gold"), glow, trs(x, 0.01, z), ln=0, sm=False, shadow=False)
    return objs


def main():
    style = sys.argv[-1]
    st = Stage(style)
    ground = ico(1, "ground")
    floor = Shape().add([(-40, -40, 0), (40, -40, 0), (40, 40, 0), (-40, 40, 0)], [(0, 1, 2, 3)], "ground")
    st.place(st.mesh("floor", floor, st.material("floor", wash=0.6, soft=True)))
    for x, rz in ((-1.75, 0), (0, -math.pi / 2), (1.75, math.pi)):
        build(st, trs(x, 0, 0, rz=rz), .005 if style in "CD" else .008)
    st.light(1.95, (48, 6, -28), (1.0, 0.95, 0.87), (0.52, 0.51, 0.57), "ground", "ground", angle=6)
    tri = st.triangles() // 3
    out = os.path.join(HERE, "renders")
    st.shoot(os.path.join(out, f"traveler_{style}_3view.png"), (0, -14, 1.9), (0, 0, 0.88), 100, (1800, 860))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, f"traveler_{style}.blend"), compress=True)
    print("TRIS", tri)


if __name__ == "__main__":
    main()
