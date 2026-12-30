import json
import math
import os
import random
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "flora"))
bpy.ops.wm.read_factory_settings(use_empty=True)
import plants

SAMPLE = os.path.abspath(os.path.join(HERE, "..", "..", "..", "build", "objects", "sample"))
ball = plants.Plant.cloud
DEEP, FRESH, PALE = plants.lin("#5F7A30"), plants.lin("#A3AE48"), plants.lin("#E0D680")


def spray(self, at, size, low, high, level=2, seed=0, flat=.55):
    r = random.Random(seed)
    s = size[0]
    ball(self, at, (s * .62, s * .62, s * .50), DEEP, plants.mix(DEEP, FRESH, .6), 1, seed, .5)
    for k in range(13):
        a = plants.TAU * (k * .382 + r.uniform(-.05, .05))
        rise = 1 - 1.5 * k / 12
        out = plants.around(a, rise * .9)
        root = at + Vector((out.x, out.y, out.z * .8)) * s * .40
        long = s * r.uniform(.80, 1.08)
        path = [root + out * long * t + plants.UP * long * (.10 * t - .62 * t * t) for t in (0, .33, .68, 1)]
        tint = plants.mix(DEEP, FRESH, .35 + .5 * max(0, rise) + r.uniform(-.1, .1))
        self.blade(path, lambda t: s * .155 * (.45, 1.0, .72, 0)[int(t * 3 + .5)], tint, plants.mix(FRESH, PALE, .45 + .4 * max(0, rise)))


plants.Plant.cloud = spray
tris, tall, wide = plants.bamboo().ship(SAMPLE)
with open(os.path.join(SAMPLE, "bamboo.json"), "w", encoding="utf-8", newline="\n") as fh:
    json.dump({"tris": tris, "height": round(tall, 3), "radius": round(wide, 3)}, fh)
print("OBJECT bamboo", tris, tall, wide)
