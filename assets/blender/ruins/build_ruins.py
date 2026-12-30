import os
import sys
import traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import models
from kit_ruins import *

with open(os.path.join(HERE, "ground.json"), encoding="utf-8") as fh:
    GROUND = json.load(fh)


def height(isle, x, z):
    row = GROUND[isle]
    n, s, h = row["n"], row["step"], row["h"]
    a, b = x / s + n, z / s + n
    i, j = max(0, min(2 * n - 1, math.floor(a))), max(0, min(2 * n - 1, math.floor(b)))
    p, q = a - i, b - j
    corner = [h[j][i], h[j][i + 1], h[j + 1][i], h[j + 1][i + 1]]
    known = [k for k in corner if k is not None]
    if not known:
        return -1.0
    corner = [min(known) if k is None else k for k in corner]
    return (corner[0] * (1 - p) + corner[1] * p) * (1 - q) + (corner[2] * (1 - p) + corner[3] * p) * q


CANON = {"home": "home", "forest": "forest", "wetland": "water", "windland": "sky", "coldland": "cold"}
SITES = [
    ("home_fall", "倒懸青瀑", "home", "fall_perch", (-21.6, 105.2), -16.0, 2.6, {"reach": 16.0, "tall": 14.0, "keep": 0.0}),
    ("home_pond", "靜水映天", "home", "", (3.0, -21.0), 0.0, 0.0, {"reach": 27.0, "tall": 7.0, "keep": 0.0}),
    ("forest_stream", "溪哩糊塗", "forest", "stream_channel", (22.0, 19.5), None, -math.pi / 2, {"reach": 12.0, "tall": 5.0, "keep": 10.0}),
    ("forest_tree", "樹不樹很神", "forest", "leaf_pottery", (-5.8, -20.6), None, .35, {"reach": 9.5, "tall": 5.0, "keep": 4.0}),
    ("water_court", "院地沉默", "wetland", "sunken_courtyard", (0.0, 0.0), 0.0, 0.0, {"inside": [[-8.0, -5.5, -8.0], [8.0, -1.3, 8.0]], "keep": 14.0}),
    ("water_nook", "院來如此", "wetland", "", (11.2, -.2), 0.0, 0.0, {"inside": [[-2.4, -5.0, -2.8], [2.6, -.9, 2.8]], "keep": 0.0}),
    ("water_reeds", "風生水起", "wetland", "reed_arch", (-5.0, 22.2), None, .0, {"reach": 7.5, "tall": 5.0, "keep": 6.0}),
    ("water_stone", "水落石出", "wetland", "shore_stone", (16.0, -4.0), 0.0, -1.328, {"reach": 7.5, "tall": 4.0, "keep": 6.5}),
    ("sky_terrace", "雲來是你", "windland", "cloud_terrace", (-6.0, -12.0), None, 0.0, {"reach": 6.5, "tall": 5.0, "keep": 6.5}),
    ("sky_cliff", "崖力山大", "windland", "wind_ledge", (7.3, 41.2), None, .175, {"reach": 7.5, "tall": 5.0, "keep": 6.0}),
    ("cold_cave", "洞方不拜", "coldland", "echo_cave", (-21.0, 3.0), None, 0.0, {"inside": [[-3.6, -1.5, -4.6], [3.6, 7.0, 4.6]], "keep": 10.0}),
    ("cold_pool", "池之以恆", "coldland", "melt_pool", (9.0, -3.0), None, .5, {"reach": 7.5, "tall": 4.0, "keep": 5.0}),
    ("cold_trace", "", "coldland", "ancient_trace", (-19.3, -16.4), None, 1.12, {"reach": 7.0, "tall": 6.0, "keep": 8.0}),
]
BUILDERS = {"stream_channel": "channel", "leaf_pottery": "pottery", "sunken_courtyard": "courtyard", "echo_cave": "cold_cave", "cloud_terrace": "observatory"}
SHOWS = [("story.chen_shu.channel", "water", "forest_stream", 0.0), ("story.chen_shu.shore_echo", "shore", "water_stone", 0.0), ("story.mu_ling.leaves", "leaves", "forest_tree", 0.0),
         ("story.lan_xu.clouds", "dusk", "sky_terrace", 1.0), ("story.cold.ancient_trace", "trace", "cold_trace", 0.0)]
H, L, P = "story.v02.history.h%02d", "story.v02.local.l%02d", "story.v02.present.p%02d"
STONES = [
    (P % 2, "home", (-27, -10), (0, -1)),
    ("story.chen_shu.channel", "forest", (17, 23.5), (0, 1)), ("story.mu_ling.leaves", "forest", (-3, -17), (0, 1)), (H % 1, "forest", (23, -9), (1, 0)), (H % 4, "forest", (-34, 4), (1, 0)),
    (L % 1, "forest", (8, 16), (0, 1)), (L % 2, "forest", (-8, -27), (-1, 0)), (L % 3, "forest", (6, -29), (1, 0)), (L % 18, "forest", (14, 40), (0, 1)), (L % 20, "forest", (28, 1.5), (0, 1)),
    ("story.chen_shu.shore_echo", "wetland", (21, -7.5), (1, 0)), (H % 2, "wetland", (-36, 12), (-1, 0)), (H % 6, "wetland", (2, -29), (0, -1)), (L % 4, "wetland", (-14.8, -14.8), (-.8, -.6)),
    (L % 5, "wetland", (-19, -9), (-.8, -.6)), (L % 6, "wetland", (-23.5, -14), (-1, 0)), (L % 7, "wetland", (-9.5, 24), (0, 1)), (L % 8, "wetland", (4.5, 25.5), (0, 1)), (L % 9, "wetland", (-14.5, 19), (0, 1)),
    (L % 10, "wetland", (21.5, .5), (1, 0)), (L % 11, "wetland", (17.5, -12), (1, 0)), (L % 22, "wetland", (-21, 3), (-1, 0)),
    ("story.lan_xu.clouds", "windland", (-1.5, -5.6), (0, 1)), (H % 3, "windland", (26, 13), (0, 1)), (H % 5, "windland", (-14, 22), (0, 1)), (L % 12, "windland", (-13.5, -13), (-1, 0)),
    (L % 13, "windland", (2.5, 36.5), (0, -1)), (L % 14, "windland", (12, 36), (0, -1)), (L % 19, "windland", (-30, 6), (0, 1)), (L % 21, "windland", (30, -13), (1, 0)),
    ("story.cold.ancient_trace", "coldland", (-11.5, -15), (1, .4)), (L % 15, "coldland", (-26, 12), (0, 1)), (L % 16, "coldland", (4, 22), (0, 1)), (L % 17, "coldland", (21, -5), (-1, 0)),
]


def level(isle, x, z):
    near = [height(isle, x + i * .5, z + j * .5) for i in range(-2, 3) for j in range(-2, 3)]
    return max(near) - min(near)


def stand(isle, at, taken):
    best = None
    for i in range(-16, 17):
        for j in range(-16, 17):
            x, z = at[0] + i * .5, at[1] + j * .5
            if any((x - a) ** 2 + (z - b) ** 2 < c * c for a, b, c in taken):
                continue
            y, tilt = height(isle, x, z), level(isle, x, z)
            if tilt > .55 or (isle == "wetland" and y < .35) or (isle == "home" and y < .3):
                continue
            cost = math.hypot(i, j) * .5 + tilt * 2
            if best is None or cost < best[0]:
                best = (cost, x, z, y)
    if best is None:
        raise SystemExit("no footing %s %s" % (isle, at))
    return best[1:]


def main():
    reset()
    models.bookmark(None).save(OUT)
    failed, sites, blocked = [], [], {k: [] for k in CANON}
    for name, title, isle, model, (x, z), y, yaw, extra in SITES:
        middle = GROUND[isle]["center"]
        base = height(isle, x, z) if y is None else y

        def ground(bx, by, x=x, z=z, base=base, yaw=yaw, isle=isle):
            gx, gz = bx, -by
            return height(isle, x + gx * math.cos(yaw) + gz * math.sin(yaw), z - gx * math.sin(yaw) + gz * math.cos(yaw)) - base

        if model:
            try:
                made = getattr(models, BUILDERS.get(model, model))(ground)
                for m in made if isinstance(made, tuple) else (made,):
                    m.save(OUT)
            except Exception:
                traceback.print_exc()
                failed.append(model)
        row = {"id": name, "title": title, "isle": isle, "island": CANON[isle], "model": model, "at": [round(middle[0] + x, 3), round(middle[1] + base, 3), round(middle[2] + z, 3)], "yaw": round(yaw, 4)}
        row.update(extra)
        sites.append(row)
        blocked[isle].append((x, z, min(row["keep"], 5.6)))
    stones = []
    perch = sites[0]["at"]
    stones.append({"story": P % 1, "at": [round(perch[0] + 1.3, 3), perch[1], round(perch[2] - .6, 3)], "yaw": .5})
    for story, isle, at, way in STONES:
        x, z, y = stand(isle, at, blocked[isle])
        blocked[isle].append((x, z, 3.4))
        middle = GROUND[isle]["center"]
        stones.append({"story": story, "at": [round(middle[0] + x, 3), round(middle[1] + y, 3), round(middle[2] + z, 3)], "yaw": round(math.atan2(way[0], way[1]), 4)})
        print("STONE", story, isle, at, "->", (x, z), round(y, 2), flush=True)
    by_id = {s["id"]: s for s in sites}
    shows = [{"story": story, "kind": kind, "at": [by_id[s]["at"][0], round(by_id[s]["at"][1] + lift, 3), by_id[s]["at"][2]], "yaw": by_id[s]["yaw"]} for story, kind, s, lift in SHOWS]
    with open(os.path.join(OUT, "ruins.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump({"sites": sites, "stones": stones, "shows": shows}, fh, ensure_ascii=False, indent=1)
    print("RUINS", len(sites), len(stones), failed, flush=True)
    if failed:
        raise SystemExit(4)


main()
