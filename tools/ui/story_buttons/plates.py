from journal import INK, GOLD

# 寬、高、下方預留、輸出倍率。內側的細線不超過既有切角安全範圍。
SIZES = {
    "tile": (116, 100, 2, 3),
    "bar": (160, 88, 2, 2.5),
    "card": (118, 186, 2, 2.5),
    "disc": (184, 204, 20, 2.5),
    "orb": (96, 96, 0, 3),
    "arc_top": (220, 128, 17, 2.5),
    "arc_left": (120, 200, 17, 2.5),
    "note": (240, 96, 8, 2),
    "panel": (606, 424, 16, 1.5),
}


ROUNDS = {
    "orb": (48, 48, 41),
    "disc": (92, 92, 82),
    "arc_top": (110, 47, 44),
    "arc_left": (51, 97, 44),
}


def veil(shade, strength, spread):
    stops = [(0, 0), (spread * .4, .62), (spread, .97), (.5, 1),
             (1-spread, .97), (1-spread*.4, .62), (1, 0)]
    ramp = "".join(f'<stop offset="{t}" stop-color="{shade}" stop-opacity="{alpha*strength}"/>' for t, alpha in stops)
    return f'<defs><linearGradient id="veil" x2="100%" y2="0%">{ramp}</linearGradient></defs>'


def plate(kind, on):
    w, h, _, density = SIZES[kind]
    if kind in ROUNDS:
        x, y, r = ROUNDS[kind]
        end = "#F9DB8B" if on else "#FFF2D9"
        art = ('<defs><radialGradient id="mist">'
               '<stop stop-color="#FFFCED" stop-opacity=".97"/>'
               '<stop offset=".43" stop-color="#FFF9E9" stop-opacity=".83"/>'
               f'<stop offset=".74" stop-color="{end}" stop-opacity=".43"/>'
               f'<stop offset="1" stop-color="{end}" stop-opacity="0"/>'
               '</radialGradient></defs>'
               f'<ellipse cx="{x}" cy="{y}" rx="{r*1.30}" ry="{r*1.22}" fill="url(#mist)"/>'
               f'<ellipse cx="{x-r*.09}" cy="{y+r*.06}" rx="{r*1.06}" ry="{r*.93}" fill="url(#mist)" opacity=".32"/>')
        if kind != "orb":
            art += (f'<path d="M{x-r*.72} {y+r*.70} q{r*.63} {r*.47} {r*1.4} 0 '
                    f'q{-r*.68} {r*.56} {-r*1.4} 0" fill="{GOLD}" opacity=".92"/>')
    else:
        paper = kind in ("panel","note")
        strength = (.96 if kind == "panel" else .88) if paper else (.29 if on else .06)
        shade = ("#F9F2E3" if not on else "#FFF0D5") if paper else ("#749886" if on else "#F0D799")
        art = veil(shade,strength,.052 if kind == "panel" else .15)
        art += f'<rect width="{w}" height="{h}" fill="url(#veil)"/>'
    art = '<g transform="translate(18 18)">' + art + '</g>'
    return int((w+36)*density), int((h+36)*density), w+36, h+36, art


def switch(on):
    art = veil("#FBF3DB",.54,.45) + '<rect width="64" height="116" fill="url(#veil)"/>'
    y = 28 if on else 83
    art += (f'<path d="M7 10V106" stroke="{INK}" stroke-width="1" opacity=".44"/>'
            f'<path d="M5 {y-9}h4v18H5Z" fill="{GOLD}"/>')
    return 192, 348, 64, 116, art
