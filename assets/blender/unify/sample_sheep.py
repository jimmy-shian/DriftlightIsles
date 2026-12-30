import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "creatures"))
import build_creatures as bc
from build_creatures import BL, BR, EAR, FL, FR, HEAD, TAIL, Creature, lin, mix, quad_legs, step

SAMPLE = os.path.abspath(os.path.join(HERE, "..", "..", "..", "build", "unify", "sample"))
bc.OUT = SAMPLE
bpy.ops.wm.read_factory_settings(use_empty=True)

image = bpy.data.images.load(os.path.join(SAMPLE, "wool.png"))
WIDE, TALL = image.size
FLEECE = np.array(image.pixels[:], dtype=np.float32).reshape(TALL, WIDE, 4)[::-1, :, :3]
FLEECE = np.where(FLEECE <= .04045, FLEECE / 12.92, ((FLEECE + .055) / 1.055) ** 2.4)


def look(u, v):
    x, y = (u % 1) * WIDE, (v % 1) * TALL
    i, j = int(x), int(y)
    a, b = x - i, y - j
    q = lambda s, t: FLEECE[t % TALL, s % WIDE]
    return (q(i, j) * (1 - a) + q(i + 1, j) * a) * (1 - b) + (q(i, j + 1) * (1 - a) + q(i + 1, j + 1) * a) * b


def wrap(p, n, k):
    w = [abs(t) ** 5 for t in n]
    total = sum(w)
    out = 0
    for share, u, v in ((w[0], p.y, -p.z), (w[1], p.x + .37, -p.z), (w[2], p.x + .61, p.y)):
        if share / total > .02:
            out = out + look(u * k, v * k) * share
    return out / sum(s for s in w if s / total > .02)


def sheep():
    c = Creature("sheep", 3000, .017, 5)
    c.ball((0, -.05, .47), (.27, .38, .25))
    for k in range(20):
        a, h = k * 2.399963, 1 - 2 * (k + .5) / 20
        q = math.sqrt(1 - h * h)
        d = Vector((math.cos(a) * q, h, math.sin(a) * q))
        if d.z > -.75:
            c.ball((d.x * .265, -.05 + d.y * .37, .48 + d.z * .225), .158 + .026 * math.sin(k * 5.1))
    quad_legs(c, .14, .19, -.26, .27, .062, .040, paw=1.1)
    c.pivot[HEAD] = Vector((0, .27, .61))
    c.tube([((0, .22, .60), .18), ((0, .33, .74), .18)], HEAD)
    c.ball((0, .32, .82), (.215, .185, .205), HEAD)
    for k in range(9):
        a = math.pi * (k + .5) / 9
        c.ball((math.cos(a) * .200, .430, .780 + math.sin(a) * .182), .072 + .014 * math.sin(k * 4.3), HEAD)
    for x, y, z, r in ((.12, .30, .985, .095), (-.12, .30, .985, .095), (0, .33, 1.02, .095), (.19, .24, .90, .09), (-.19, .24, .90, .09), (.12, .17, .95, .10), (-.12, .17, .95, .10), (.19, .36, .67, .075), (-.19, .36, .67, .075), (.10, .40, .60, .075), (-.10, .40, .60, .075), (0, .42, .585, .07)):
        c.ball((x, y, z), r, HEAD)
    c.ball((0, .45, .765), (.176, .150, .148), HEAD)
    c.ball((0, .52, .725), (.140, .070, .100), HEAD)
    c.pivot[TAIL] = Vector((0, -.38, .55))
    for x, z in ((0, .60), (.045, .56), (-.045, .56)):
        c.ball((x, -.47, z), .062, TAIL)
    warm, cool, face, cheek, leg, hoof = (lin(h) for h in ("#F6E2BE", "#E6D6D2", "#FBE3C8", "#F2AE94", "#B08D74", "#735848"))

    def paint(p, n, part):
        if part in (FL, FR, BL, BR) and p.z < .235:
            streak = .92 + .12 * math.sin(p.z * 95 + math.sin(p.x * 60) * 1.5)
            return mix(hoof, leg * streak, step(.055, .066, p.z))
        wool = wrap(p, n, 1.0)
        under = step(.15, -.75, n.z)
        side = step(.35, -.35, n.z) * (1 - under)
        wool = wool * mix(np.ones(3), warm * 1.10, .42 * side)
        wool = wool * mix(np.ones(3), cool, .75 * under)
        if part == HEAD:
            lobe = math.hypot(p.x / .172, (p.z - .762) / .150)
            open_face = step(.985, .955, lobe) * step(.47, .49, p.y)
            line = step(.94, .985, lobe) * step(1.05, .99, lobe) * step(.47, .49, p.y)
            k = step(.062, .012, (Vector((abs(p.x), p.z)) - Vector((.098, .712))).length)
            skin = mix(face, face * lin("#F2CFA8") * 1.15, step(-.05, -.75, n.z))
            wool = mix(wool, mix(skin, cheek, k * .75), open_face)
            wool = mix(wool, lin("#8F6547"), line * .62)
        return wool

    c.pivot[EAR] = Vector((0, .33, .83))
    inner, outer = lin("#F0BFA4"), lin("#E3BB98")
    c.both(lambda s: c.pipe([((s * .17, .37, .855), .030), ((s * .245, .37, .835), .055), ((s * .325, .36, .79), .050), ((s * .375, .35, .745), .022)], lambda p: mix(outer, inner, step(.36, .40, p.y)), EAR, 7))
    c.eyes(.084, .600, .785, .0180, "#E9B24E", .30)
    c.save(paint, {"stride": .42, "swing": .5, "speed": .5, "graze": .62, "radius": .45, "drop": .175, "doze": .42, "stretch": .0, "dip": .22}, {HEAD: .34, TAIL: .06, EAR: .02}, size=512)


sheep()
import json
with open(os.path.join(SAMPLE, "creatures.json"), "w", encoding="utf-8") as fh:
    json.dump(bc.book, fh)
