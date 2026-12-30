import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fit_solid as fit

ISLES = fit.ROOT / "game/assets/models/islands"
BACKUP = fit.ROOT / "build/backup_solid_isles"
NAMES = ["wetland", "windland", "coldland", "caveland"]


def main():
    fit.MODELS = ISLES
    for name in NAMES:
        surfaces = [t for part in ("ground", "rocks") for t in fit.load(ISLES / f"{name}_{part}.glb")]
        surface = fit.tree(surfaces)
        props = fit.tree(fit.load(ISLES / f"{name}_green.glb"))
        old = fit.load(BACKUP / f"{name}_solid.glb")
        kept = []
        lost = []
        for tri in old:
            for part in fit.pieces(tri):
                middle = (part[0] + part[1] + part[2]) / 3
                if fit.near(surface, middle, fit.COVERED):
                    continue
                (kept if fit.near(props, middle, fit.PROP_REACH) else lost).append(part)
        spots = sorted({(round(t[0].x / 6) * 6, round(t[0].y / 6) * 6, round(t[0].z / 3) * 3) for t in lost})
        print("LOST", name, len(lost), spots[:14])
        count = fit.save(f"{name}_solid", surfaces + kept)
        print("FIT", name, "old", len(old), "visible", len(surfaces), "kept", len(kept), "faces", count)


main()
