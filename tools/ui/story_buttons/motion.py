"""正面斗篷與滑動符號。開合幅度對應遊戲裡的披肩，移動時仍保持正面。"""
from journal import pair, path, circle, light, scale, turn, wash, STAR, GOLD, SAGE, BLUE, PALE, BARK, SHALE, HONEY, CLOUD


def mantle(opened, flying=False):
    if opened:
        half = (path("M50 60Q40 34 26 30Q13 25 7 9Q2 33 17 44L8 42Q11 56 26 60L17 61Q24 75 45 79L50 73Z",HONEY,2.6)
                + wash("M10 36Q31 48 46 67L45 77Q29 74 19 62L30 63L12 46L22 49Z", BLUE)
                + path("M18 32Q30 40 40 55",width=2.6,color=CLOUD))
        if flying:
            half += path("M9 70Q17 81 32 84",width=3,color=SAGE)
        lower = path("M50 48L61 68L50 89L39 68Z",GOLD,2.2)
    else:
        half = (path("M50 24Q32 30 27 48Q23 64 13 78Q30 90 50 89", CLOUD, 2.0)
                + wash("M45 31Q31 58 17 77L28 80L34 71L31 83L41 84Z", SHALE)
                + path("M18 75Q31 83 48 82M39 55Q36 70 29 81",width=1.5, color=BARK)
                + light("M32 74Q40 76 46 76",2.0))
        lower = ""
    collar = "" if opened else scale(STAR,32,27,.36)
    halo = f'<ellipse cx="50" cy="16" rx="17" ry="5" fill="none" stroke="{GOLD}" stroke-width="4"/>'
    return pair(half) + lower + collar + halo


def arrow(down=False):
    head = (path("M50 8Q61 32 81 43L57 37L55 83L50 93L45 83L43 37L19 43Q38 32 50 8Z", GOLD, 2.6)
            + wash("M50 16L53 32L72 39L53 35L51 79L48 55L48 34L29 39Z",CLOUD))
    return turn(head,180) if down else head


def wake():
    return (path("M8 75C27 83 29 69 49 75S76 81 92 72M16 84Q24 87 35 82M53 83Q70 90 82 83",width=3,color=SAGE)
            + light("M15 78Q24 81 37 76M59 80Q66 83 77 79",1.7))


def leaf(opened):
    if opened:
        edge = "M50 50C36 31 25 38 6 17Q9 62 48 70Z"
        vein = "M45 61Q17 50 11 29M25 46L25 37M33 53L20 52"
    else:
        edge = "M50 20C25 37 36 49 21 82C43 74 50 51 50 20Z"
        vein = "M45 32Q43 53 29 72M39 56V47"
    return pair(path(edge, SAGE,2.8)+path(vein,width=3.0,color=HONEY))+scale(STAR,31,44 if opened else 4,.38)


ICONS = {
    "jump": (f'<ellipse cx="50" cy="17" rx="19" ry="5" fill="none" stroke="{GOLD}" stroke-width="4.5"/>'
             + path("M50 31Q48 66 50 89", width=4)
             + pair(path("M49 76Q17 73 11 35Q43 38 49 76Z", SAGE, 2.4)
                    + path("M23 47Q38 56 45 70",width=2.6,color=HONEY))),
    "climb": scale(mantle(False),21,34,.58) + scale(arrow(),28,1,.44)
             + pair(path("M22 81V66M15 75V68",width=2.4,color=SAGE)),
    "descend": scale(mantle(False),21,0,.58) + scale(arrow(True),28,54,.44)
               + pair(path("M22 23V37M15 29V36",width=2.4,color=SAGE)),
    "wing_open": leaf(True), "wing_close": leaf(False),
    "flap": mantle(True),
    "thrust": mantle(True,True)+pair(path("M42 81L50 87M42 88L50 94",width=2.5,color=BARK)),
    "leap": wake()+scale(arrow(),19,0,.62)+pair(path("M13 40Q27 44 30 65Q16 58 13 40Z", BLUE, 1.6)),
    "surface": wake()+scale(arrow(),19,5,.62)+circle(22,47,5,BLUE)+circle(77,31,4,PALE),
    "dive": scale(wake(),0,-52,1)+scale(arrow(True),19,34,.62)+circle(27,79,4,BLUE)+circle(78,55,5,BLUE),
    "trail_tip": scale(STAR,0,0,1)+circle(50,50,9,CLOUD,2.2),
}

