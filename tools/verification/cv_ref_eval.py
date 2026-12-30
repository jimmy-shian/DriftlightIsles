import argparse
import json
from pathlib import Path

import cv2
import numpy as np


ROOT = Path("d:/DriftlightIsles")
TRAV_REF = ROOT / "docs/Player and Storys"
CREA_REF = ROOT / "assets/art_bible_concepts/01_creatures/singles"
TRAV_FILES = {
    "dawn_light": "ChatGPT 圖像 2026年11月23日 下午02_39_02-1.png",
    "meadow_explorer": "ChatGPT 圖像 2026年11月23日 下午02_39_03-2.png",
    "starlight_night": "ChatGPT 圖像 2026年11月23日 下午02_39_05-3.png",
}
CREA_FILES = {
    "sheep": "CREA-01_meadow_sheep.png",
    "deer": "CREA-02_glow_deer.png",
    "owl": "CREA-04_cloud_owl.png",
    "crane": "CREA-05_sky_crane.png",
    "bird": "CREA-11_sky_bird_flock.png",
    "beetle": "CREA-12_moss_beetle.png",
    "penguin": "CREA-13_cold_penguin.png",
    "bear": "CREA-14_cold_bear.png",
    "fox": "CREA-15_cold_arctic_fox.png",
}


def load_rgb(path):
    buf = np.fromfile(str(path), dtype=np.uint8)
    img = cv2.imdecode(buf, cv2.IMREAD_COLOR)
    if img is None:
        raise FileNotFoundError(str(path))
    return cv2.cvtColor(img, cv2.COLOR_BGR2RGB)


def save_rgb(path, rgb):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    ok, buf = cv2.imencode(".png", cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR))
    if not ok:
        raise RuntimeError(str(path))
    buf.tofile(str(path))


def fill_holes(mask):
    h, w = mask.shape
    work = (mask > 0).astype(np.uint8) * 255
    padded = np.pad(work, 1, constant_values=0)
    cv2.floodFill(padded, None, (0, 0), 128)
    out = np.where(padded[1:-1, 1:-1] == 128, 0, 255).astype(np.uint8)
    return out


def border_bg(rgb, strip=10):
    return np.median(
        np.vstack([
            rgb[:strip, :].reshape(-1, 3),
            rgb[-strip:, :].reshape(-1, 3),
            rgb[:, :strip].reshape(-1, 3),
            rgb[:, -strip:].reshape(-1, 3),
        ]),
        axis=0,
    )


def bg_mask(rgb, thresh=24):
    bg = border_bg(rgb)
    dist = np.linalg.norm(rgb.astype(np.float32) - bg.astype(np.float32), axis=2)
    mask = (dist > thresh).astype(np.uint8) * 255
    mask = cv2.morphologyEx(mask, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    return mask


def split_three_panels(rgb, y_cut=0.80):
    h, w = rgb.shape[:2]
    work = rgb[:int(h * y_cut), :]
    mask = bg_mask(work, 18)
    col = (mask > 0).sum(axis=0).astype(np.float32)
    smooth = cv2.GaussianBlur(col.reshape(1, -1), (25, 1), 0).ravel()
    s1 = int(w * 0.24) + int(np.argmin(smooth[int(w * 0.24):int(w * 0.42)]))
    s2 = int(w * 0.56) + int(np.argmin(smooth[int(w * 0.56):int(w * 0.74)]))
    return [work[:, 0:s1], work[:, s1:s2], work[:, s2:w]]


def traveler_mask(rgb, is_ref):
    h, w = rgb.shape[:2]
    if is_ref:
        bg = border_bg(rgb, 12)
        r, g, b = rgb[:, :, 0].astype(np.float32), rgb[:, :, 1].astype(np.float32), rgb[:, :, 2].astype(np.float32)
        dist = np.linalg.norm(rgb.astype(np.float32) - bg.astype(np.float32), axis=2)
        is_shadow = (r < 244) & (g < 236) & (b < 228) & (dist < 38) & (np.arange(h)[:, None] > h * 0.88)
        raw = ((dist > 34) | ((r < 192) & (dist > 16))).astype(np.uint8) * 255
        raw[is_shadow] = 0
        raw = cv2.morphologyEx(raw, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
        raw = cv2.morphologyEx(raw, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8))
        filled = fill_holes(raw)
        n, labels, stats, _ = cv2.connectedComponentsWithStats((filled > 0).astype(np.uint8))
        best, best_a = None, 0
        for i in range(1, n):
            _, _, _, bh, area = [int(v) for v in stats[i]]
            if bh > h * 0.35 and area > best_a:
                best, best_a = i, area
        if best is None:
            return np.zeros((h, w), np.uint8)
        comp = (labels == best).astype(np.uint8) * 255
        ys = np.where((comp > 0).any(axis=1))[0]
        y0, y1 = int(ys.min()), int(ys.max())
        bh = y1 - y0
        shadow_band = np.arange(h) > y0 + int(bh * 0.90)
        for y in np.where(shadow_band)[0]:
            row_r = rgb[y, :, 0].astype(np.float32)
            row_g = rgb[y, :, 1].astype(np.float32)
            row_b = rgb[y, :, 2].astype(np.float32)
            row_d = np.linalg.norm(rgb[y].astype(np.float32) - bg.astype(np.float32), axis=1)
            keep_dark = (row_r < 185) | (row_d > 58)
            comp[y, ~keep_dark] = 0
        n, labels, stats, _ = cv2.connectedComponentsWithStats((comp > 0).astype(np.uint8))
        if n >= 2:
            idx = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
            comp = (labels == idx).astype(np.uint8) * 255
        return comp
    raw = bg_mask(rgb, 34)
    filled = fill_holes(raw)
    n, labels, stats, _ = cv2.connectedComponentsWithStats((filled > 0).astype(np.uint8))
    best, best_a = None, 0
    for i in range(1, n):
        _, _, _, bh, area = [int(v) for v in stats[i]]
        if bh > h * 0.22 and area > best_a:
            best, best_a = i, area
    if best is None:
        return np.zeros((h, w), np.uint8)
    return (labels == best).astype(np.uint8) * 255


def split_halo_and_body(rgb, mask):
    h, w = rgb.shape[:2]
    ys, xs = np.where(mask > 0)
    if xs.size == 0:
        return mask, np.zeros_like(mask)
    y0, y1 = int(ys.min()), int(ys.max())
    bh = y1 - y0
    r, g, b = rgb[:, :, 0].astype(int), rgb[:, :, 1].astype(int), rgb[:, :, 2].astype(int)
    top_zone = np.arange(h)[:, None] < y0 + int(bh * 0.14)
    warm_gold = top_zone & (r > 195) & (g > 160) & ((r - b) > 18)
    halo_mask = ((mask > 0) & warm_gold).astype(np.uint8) * 255
    body_only = mask.copy()
    body_only[warm_gold] = 0
    body_only = cv2.morphologyEx(body_only, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    n, labels, stats, _ = cv2.connectedComponentsWithStats((body_only > 0).astype(np.uint8))
    if n >= 2:
        idx = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        body_only = (labels == idx).astype(np.uint8) * 255
    return body_only, halo_mask


def bbox_of(mask):
    ys, xs = np.where(mask > 0)
    if xs.size == 0:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)


def normalize_mask(mask, size=256):
    bb = bbox_of(mask)
    if bb is None:
        return np.zeros((size, size), np.uint8)
    x, y, bw, bh = bb
    crop = mask[y:y + bh, x:x + bw]
    scale = (size - 16) / max(bw, bh)
    nw, nh = max(1, int(round(bw * scale))), max(1, int(round(bh * scale)))
    resized = cv2.resize(crop, (nw, nh), interpolation=cv2.INTER_NEAREST)
    out = np.zeros((size, size), np.uint8)
    out[size - 8 - nh:size - 8, (size - nw) // 2:(size - nw) // 2 + nw] = resized
    return out


def width_profile(mask, bins=10):
    bb = bbox_of(mask)
    if bb is None:
        return [0.0] * bins
    x, y, bw, bh = bb
    out = []
    for i in range(bins):
        y0 = y + int(bh * i / bins)
        y1 = y + max(y0 - y + 1, int(bh * (i + 1) / bins))
        rows = mask[y0:y1, x:x + bw] > 0
        valid = rows.any(axis=1)
        if not valid.any():
            out.append(0.0)
            continue
        rw = rows.shape[1] - rows.argmax(axis=1) - rows[:, ::-1].argmax(axis=1)
        out.append(float(np.median(rw[valid]) / max(bw, 1)))
    return out


def halo_ring_stats(rgb, body_mask, is_ref):
    bb = bbox_of(body_mask)
    if bb is None:
        return {"found": False}
    bx, by, bw, bh = bb
    cx = bx + bw // 2
    h, w = rgb.shape[:2]
    ry0 = max(0, by - int(bh * 0.26))
    ry1 = max(ry0 + 2, by - 2)
    rx0 = max(0, cx - int(bw * 0.42))
    rx1 = min(w, cx + int(bw * 0.42))
    roi = rgb[ry0:ry1, rx0:rx1]
    r, g, b = roi[:, :, 0].astype(int), roi[:, :, 1].astype(int), roi[:, :, 2].astype(int)
    bg = border_bg(rgb, 10)
    dist = np.linalg.norm(roi.astype(np.float32) - bg.astype(np.float32), axis=2)
    if is_ref:
        gold = (r > 205) & (g > 165) & ((r - b) > 35) & (dist > 26)
    else:
        gold = (r > 200) & (g > 165) & (dist > 45)
    gold = cv2.morphologyEx(gold.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
    n, labels, stats, _ = cv2.connectedComponentsWithStats(gold)
    if n < 2:
        return {"found": False}
    cands = [(int(stats[i, cv2.CC_STAT_WIDTH]), i) for i in range(1, n) if int(stats[i, cv2.CC_STAT_WIDTH]) >= bw * 0.24]
    if not cands:
        return {"found": False}
    _, idx = max(cands)
    hx, hy, hw, hh, ha = [int(v) for v in stats[idx]]
    ring = (labels[hy:hy + hh, hx:hx + hw] == idx).astype(np.uint8)
    contours, hier = cv2.findContours(ring, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_SIMPLE)
    hole_area = 0.0
    if hier is not None:
        for i, info in enumerate(hier[0]):
            if info[3] != -1:
                hole_area += cv2.contourArea(contours[i])
    ring_area = float(ring.sum())
    return {
        "found": True,
        "ring_aspect": round(hh / max(hw, 1), 4),
        "width_over_body_w": round(hw / max(bw, 1), 4),
        "hole_ratio": round(hole_area / max(ring_area + hole_area, 1), 4),
        "gap_over_body_h": round((by - (ry0 + hy + hh)) / max(bh, 1), 4),
    }


def gold_ratio(rgb, mask, box_rel):
    bb = bbox_of(mask)
    if bb is None:
        return 0.0
    bx, by, bw, bh = bb
    x0 = bx + int(bw * box_rel[0])
    x1 = bx + int(bw * box_rel[2])
    y0 = by + int(bh * box_rel[1])
    y1 = by + int(bh * box_rel[3])
    roi = rgb[y0:y1, x0:x1]
    rm = mask[y0:y1, x0:x1] > 0
    if not rm.any():
        return 0.0
    hsv = cv2.cvtColor(roi, cv2.COLOR_RGB2HSV)
    gold = rm & (hsv[:, :, 0] >= 12) & (hsv[:, :, 0] <= 34) & (hsv[:, :, 1] >= 50) & (hsv[:, :, 2] >= 145)
    return round(float(gold.sum()) / float(rm.sum()), 4)


def brown_ratio(rgb, mask, box_rel):
    bb = bbox_of(mask)
    if bb is None:
        return 0.0
    bx, by, bw, bh = bb
    x0 = bx + int(bw * box_rel[0])
    x1 = bx + int(bw * box_rel[2])
    y0 = by + int(bh * box_rel[1])
    y1 = by + int(bh * box_rel[3])
    roi = rgb[y0:y1, x0:x1]
    rm = mask[y0:y1, x0:x1] > 0
    if not rm.any():
        return 0.0
    hsv = cv2.cvtColor(roi, cv2.COLOR_RGB2HSV)
    brown = rm & (hsv[:, :, 0] >= 6) & (hsv[:, :, 0] <= 26) & (hsv[:, :, 1] >= 50) & (hsv[:, :, 2] >= 50) & (hsv[:, :, 2] <= 210)
    return round(float(brown.sum()) / float(rm.sum()), 4)


def side_face_bump(mask):
    bb = bbox_of(mask)
    if bb is None:
        return 0.0
    bx, by, bw, bh = bb
    y0 = by + int(bh * 0.14)
    y1 = by + int(bh * 0.30)
    rows = mask[y0:y1, bx:bx + bw] > 0
    valid = rows.any(axis=1)
    if valid.sum() < 12:
        return 0.0
    edges = rows[valid].argmax(axis=1).astype(np.float32)
    smooth = cv2.GaussianBlur(edges.reshape(-1, 1), (1, 13), 0).ravel()
    return round(float((smooth - edges).max()) / max(bw, 1), 4)


def dive_halo_overlap(rgb):
    mask = bg_mask(rgb, 34)
    bb = bbox_of(mask)
    if bb is None:
        return {}
    bx, by, bw, bh = bb
    h, w = rgb.shape[:2]
    r, g, b = rgb[:, :, 0].astype(int), rgb[:, :, 1].astype(int), rgb[:, :, 2].astype(int)
    bg = border_bg(rgb, 10)
    dist = np.linalg.norm(rgb.astype(np.float32) - bg.astype(np.float32), axis=2)
    halo_only = (mask > 0) & (r > 235) & (g > 220) & (b > 170) & (dist > 60)
    cream_body = (mask > 0) & (r > 205) & (g > 180) & (b > 150) & (r <= 248) & ((r - b) <= 35)
    ring_box = halo_only[by:by + bh, bx:bx + bw]
    head_box = cream_body[by:by + bh, bx:bx + bw]
    ring_in_body = int(np.logical_and(ring_box, head_box).sum())
    n, _, _, _ = cv2.connectedComponentsWithStats(ring_box.astype(np.uint8))
    return {"halo_bright_px": int(ring_box.sum()), "halo_body_overlap_px": ring_in_body, "gold_components": max(0, n - 1)}


def eval_traveler(cap_dir, overlay_path=None):
    res = {}
    rows = []
    for outfit, fname in TRAV_FILES.items():
        panels = split_three_panels(load_rgb(TRAV_REF / fname), 0.80)
        entry = {"views": {}, "details": {}}
        imgs = []
        for idx, view in enumerate(("front", "side_l", "back")):
            prgb = panels[idx]
            pm, _ = split_halo_and_body(prgb, traveler_mask(prgb, True))
            crgb = load_rgb(cap_dir / f"{outfit}_{view}.png")
            cm, _ = split_halo_and_body(crgb, traveler_mask(crgb, False))
            nr, nc = normalize_mask(pm, 256), normalize_mask(cm, 256)
            inter = int(np.logical_and(nr > 0, nc > 0).sum())
            union = int(np.logical_or(nr > 0, nc > 0).sum())
            iou = round(inter / max(union, 1), 4)
            rb, cb = bbox_of(pm), bbox_of(cm)
            rp, cp = width_profile(pm, 10), width_profile(cm, 10)
            prof_l1 = round(float(np.mean(np.abs(np.array(rp) - np.array(cp)))), 4)
            entry["views"][view] = {
                "iou": iou,
                "prof_l1": prof_l1,
                "ref_wh": round(rb[2] / max(rb[3], 1), 4) if rb else 0.0,
                "cap_wh": round(cb[2] / max(cb[3], 1), 4) if cb else 0.0,
                "ref_halo": halo_ring_stats(prgb, pm, True),
                "cap_halo": halo_ring_stats(crgb, cm, False),
            }
            if view == "side_l":
                entry["details"]["ref_face_bump"] = side_face_bump(pm)
                entry["details"]["cap_face_bump"] = side_face_bump(cm)
                if outfit == "starlight_night":
                    entry["details"]["ref_side_moon_gold"] = gold_ratio(prgb, pm, (0.20, 0.45, 0.80, 0.88))
                    entry["details"]["cap_side_moon_gold"] = gold_ratio(crgb, cm, (0.20, 0.45, 0.80, 0.88))
            if view == "back":
                if outfit == "meadow_explorer":
                    entry["details"]["ref_back_strap"] = brown_ratio(prgb, pm, (0.50, 0.44, 0.96, 0.84))
                    entry["details"]["cap_back_strap"] = brown_ratio(crgb, cm, (0.50, 0.44, 0.96, 0.84))
                if outfit == "starlight_night":
                    entry["details"]["ref_back_tassel_l"] = gold_ratio(prgb, pm, (0.14, 0.46, 0.34, 0.66))
                    entry["details"]["cap_back_tassel_l"] = gold_ratio(crgb, cm, (0.14, 0.46, 0.34, 0.66))
                    entry["details"]["ref_back_tassel_r"] = gold_ratio(prgb, pm, (0.66, 0.46, 0.86, 0.66))
                    entry["details"]["cap_back_tassel_r"] = gold_ratio(crgb, cm, (0.66, 0.46, 0.86, 0.66))
            vis = np.zeros((256, 256, 3), np.uint8)
            vis[nr > 0, 1] = 200
            vis[nc > 0, 0] = 220
            vis[np.logical_and(nr > 0, nc > 0)] = (230, 230, 205)
            cv2.putText(vis, f"{view} {iou:.3f} d={prof_l1:.3f}", (6, 20), cv2.FONT_HERSHEY_SIMPLEX, 0.46, (255, 255, 255), 1)
            imgs.append(vis)
        rows.append(np.hstack(imgs))
        res[outfit] = entry
    if overlay_path is not None:
        save_rgb(overlay_path, np.vstack(rows))
    motions = {}
    for mp in sorted(cap_dir.glob("motion_*.png")):
        mrgb = load_rgb(mp)
        mm = traveler_mask(mrgb, False)
        mb = bbox_of(mm)
        if mb is None:
            continue
        item = {"wh": round(mb[2] / max(mb[3], 1), 4)}
        if mp.stem in ("motion_dive", "motion_dive_rear", "motion_thrust", "motion_swim"):
            item["halo_overlap"] = dive_halo_overlap(mrgb)
        motions[mp.stem] = item
    res["motions"] = motions
    return res


def extract_studio_masks(rgb):
    h, w = rgb.shape[:2]
    hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV)
    hue, sat, val = hsv[:, :, 0], hsv[:, :, 1], hsv[:, :, 2]
    bg_floor = np.median(rgb[int(h * 0.78):int(h * 0.96), :].reshape(-1, 3), axis=0)
    bg_sky = np.median(rgb[:int(h * 0.08), :].reshape(-1, 3), axis=0)
    d_floor = np.linalg.norm(rgb.astype(np.float32) - bg_floor.astype(np.float32), axis=2)
    d_sky = np.linalg.norm(rgb.astype(np.float32) - bg_sky.astype(np.float32), axis=2)
    shadow = (rgb[:, :, 0] < bg_floor[0] - 28) & (rgb[:, :, 1] < bg_floor[1] - 24) & (hue >= 28) & (hue <= 90) & (sat < 105)
    is_floor = (np.arange(h)[:, None] > h * 0.14) & ((d_floor < 22) | shadow)
    is_sky = (np.arange(h)[:, None] <= h * 0.20) & (d_sky < 28)
    fg = (~(is_floor | is_sky)).astype(np.uint8) * 255
    fg = cv2.morphologyEx(fg, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    fg = cv2.morphologyEx(fg, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    col = (fg > 0).sum(axis=0).astype(np.float32)
    smooth = cv2.GaussianBlur(col.reshape(1, -1), (15, 1), 0).ravel()
    active = smooth > 4
    segs, start = [], None
    for x, a in enumerate(active):
        if a and start is None:
            start = x
        elif not a and start is not None:
            if x - start > 30:
                segs.append((start, x))
            start = None
    if start is not None and w - start > 30:
        segs.append((start, w))
    out = []
    for x0, x1 in segs:
        sub = fg[:, x0:x1]
        n, labels, stats, _ = cv2.connectedComponentsWithStats((sub > 0).astype(np.uint8))
        if n < 2:
            continue
        idx = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        if int(stats[idx, cv2.CC_STAT_AREA]) < 600:
            continue
        out.append((rgb[:, x0:x1], (labels == idx).astype(np.uint8) * 255))
    return out


def eye_dot_ratio(rgb, mask):
    hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV)
    gold = (mask > 0) & (hsv[:, :, 0] >= 12) & (hsv[:, :, 0] <= 36) & (hsv[:, :, 1] >= 90) & (hsv[:, :, 2] >= 150)
    cyan = (mask > 0) & (hsv[:, :, 0] >= 80) & (hsv[:, :, 0] <= 108) & (hsv[:, :, 1] >= 85) & (hsv[:, :, 2] >= 155)
    area = max(int((mask > 0).sum()), 1)
    return {"gold_px": int(gold.sum()), "cyan_px": int(cyan.sum()), "gold_ratio": round(float(gold.sum()) / area, 5)}


def eval_creatures(cap_dir):
    res = {}
    for kind, fname in CREA_FILES.items():
        rpath = CREA_REF / fname
        cpath = cap_dir / f"{kind}_0.png"
        if not rpath.exists() or not cpath.exists():
            continue
        ref_panels = split_three_panels(load_rgb(rpath), 0.82)
        cap_items = extract_studio_masks(load_rgb(cpath))
        entry = {"cap_count": len(cap_items), "views": {}}
        for r_idx, c_idx, view in ((0, 1, "front"), (1, 2, "side")):
            rm_raw = bg_mask(ref_panels[r_idx], 18)
            rm_fill = fill_holes(rm_raw)
            n, labels, stats, _ = cv2.connectedComponentsWithStats((rm_fill > 0).astype(np.uint8))
            if n < 2:
                continue
            idx = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
            rm = (labels == idx).astype(np.uint8) * 255
            rb = bbox_of(rm)
            view_info = {"ref_wh": round(rb[2] / max(rb[3], 1), 4) if rb else 0.0}
            if c_idx < len(cap_items):
                crgb, cm = cap_items[c_idx]
                cb = bbox_of(cm)
                nr = normalize_mask(rm, 192)
                nc1 = normalize_mask(cm, 192)
                nc2 = normalize_mask(cv2.flip(cm, 1), 192)
                i1 = float(np.logical_and(nr > 0, nc1 > 0).sum()) / max(int(np.logical_or(nr > 0, nc1 > 0).sum()), 1)
                i2 = float(np.logical_and(nr > 0, nc2 > 0).sum()) / max(int(np.logical_or(nr > 0, nc2 > 0).sum()), 1)
                view_info["cap_wh"] = round(cb[2] / max(cb[3], 1), 4) if cb else 0.0
                view_info["iou"] = round(max(i1, i2), 4)
                view_info["eye"] = eye_dot_ratio(crgb, cm)
            entry["views"][view] = view_info
        res[kind] = entry
    return res


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--traveler-dir", type=Path, required=True)
    ap.add_argument("--creature-dir", type=Path)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--overlay", type=Path)
    args = ap.parse_args()
    out = {"traveler": eval_traveler(args.traveler_dir, args.overlay)}
    if args.creature_dir and args.creature_dir.is_dir():
        out["creatures"] = eval_creatures(args.creature_dir)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(out, ensure_ascii=False, indent=2), encoding="utf-8")
    for outfit in TRAV_FILES:
        d = out["traveler"][outfit]
        print(f"[{outfit}]", {v: (i["iou"], i["prof_l1"], i["cap_halo"].get("ring_aspect"), i["cap_halo"].get("hole_ratio")) for v, i in d["views"].items()}, d["details"])
    print("[dive]", out["traveler"]["motions"].get("motion_dive"))
    if "creatures" in out:
        for k, cd in out["creatures"].items():
            print(f"  [{k}] n={cd['cap_count']}", cd["views"])


if __name__ == "__main__":
    main()
