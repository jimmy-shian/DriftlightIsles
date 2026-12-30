"""手札符號。所有圖案都在正面 100 方格上描繪。"""
INK = "#603D2A"
GOLD = "#E7A539"
SAGE = "#56816B"
BLUE = "#679DA6"
WOOD = "#B9753F"
GREEN = "#92A34F"
PALE = "#B1CCBC"
SHALE = "#939591"
HONEY = "#EDC78D"
CLOUD = "#FFF4D9"
BARK = "#75452C"
CLAY = "#D36B3D"
LILAC = "#A28398"

WASHES = {
    GOLD: ("FFE18B", "B65C1C"), SAGE: ("ACBB72", "305752"),
    BLUE: ("C3E2CF", "3B6877"), WOOD: ("E8B266", "783C23"),
    GREEN: ("D3CE74", "516634"), PALE: ("F7ECD0", "719C93"),
    SHALE: ("D3C8AA", "545E60"), HONEY: ("FFF0BD", "BB743F"),
    CLOUD: ("FFFCED", "D1B994"), BARK: ("BC804C", "472B22"),
    CLAY: ("FFB861", "963C27"), LILAC: ("EAB995", "65526B")
}


def tint(fill):
    if fill in ("none", INK):
        return f'fill="{fill}"'
    return f'fill="url(#w{fill[1:]})"'


def pencil(width, color):
    if not width:
        return 'stroke="none"'
    strength = .48 if width < 1.8 else .84
    weight = width * (.72 if width < 2.2 else .91)
    return f'stroke="{color}" stroke-opacity="{strength}" stroke-width="{weight:.2f}"'


def path(d, fill="none", width=1.8, color=INK):
    if fill == "none" and width < 1.6:
        return ""
    return f'<path d="{d}" {tint(fill)} {pencil(width, color)}/>'


def circle(x, y, r, fill=CLOUD, width=1.8, color=INK):
    return f'<circle cx="{x}" cy="{y}" r="{r}" {tint(fill)} {pencil(width, color)}/>'


def light(d, width=1.6):
    return path(d, "none", width, CLOUD)


def wash(d, fill):
    return path(d, fill, 0, "none")


def turn(art, angle):
    return f'<g transform="rotate({angle} 50 50)">{art}</g>'


def scale(art, x, y, size):
    return f'<g transform="translate({x} {y}) scale({size})">{art}</g>'


def spoke(art, count):
    return "".join(turn(art, i * 360 / count) for i in range(count))


def pair(art):
    return art + f'<g transform="translate(100 0) scale(-1 1)">{art}</g>'


STAR = path("M50 6Q55 44 89 50Q56 56 50 94Q44 56 11 50Q45 43 50 6Z",GOLD,2.6)+wash("M50 20V50H24Q45 47 50 20M50 50H75Q56 53 50 80Z",CLOUD)
LEAF = (path("M14 82Q2 29 85 11Q96 86 14 82Z",GREEN,2.3)
        + wash("M16 79L77 23Q71 76 16 79Z",SAGE)
        + path("M7 92Q40 55 74 24M31 65L29 49M49 49L65 50",width=2.2,color=HONEY))
WREATH = pair(path("M46 88Q20 84 13 58",width=1.65)+
              path("M18 67Q9 66 7 54Q17 56 18 67M23 75Q14 77 9 70Q15 67 23 75M34 84Q20 87 18 81Q26 77 34 84M25 76Q18 68 23 60Q28 67 25 76M36 84Q26 77 32 71Q38 76 36 84Z",GREEN,1.15))
CHECK = path("M11 51Q26 61 40 78Q55 49 89 17", width=4.1) + path("M44 78Q59 51 78 32", width=1.6, color=SAGE)
NEXT = (path("M9 51Q40 49 88 49M60 20Q70 35 90 49L59 79", width=3.8)
        + path("M13 54L50 53M68 75L82 61", width=1.5, color=WOOD))
CROSS = path("M50 9Q48 46 51 91M9 50Q47 52 91 49", width=3.6)
BOOK = (path("M7 21H93V85H7Z",WOOD,2.3)
        + pair(path("M50 22Q33 13 10 15V79Q32 76 50 83Z",CLOUD)
               +wash("M45 22L49 24L49 80L44 77Z",HONEY)
               +path("M16 20Q30 19 44 24M15 74Q30 72 42 76",width=1.15,color=BARK)))
HOUSE = (path("M18 44L83 42L81 87Q50 92 19 86Z", WOOD, 2.4)
         + path("M48 88V68C48 46 74 47 74 69V88Z", BARK, 2)
         + circle(33,65,9,GOLD,2.6) + path("M33 57V73M25 65H41",width=2)
         + path("M6 51Q28 32 45 14L43 9L53 12Q64 30 94 49L81 54L66 51L55 55L40 51L26 55Z",GOLD,2.6)
         + wash("M24 39L49 15L58 30L45 26Z",HONEY)
         + path("M8 86Q10 71 20 79Q29 78 31 89Z",GREEN))
ICONS = {
    "home": HOUSE,
    "story": (path("M15 84L22 39L36 14L57 8L78 28L86 85Z", SHALE, 2.6)
              + wash("M56 10L76 29L83 82L67 72L63 38Z", SAGE)
              + wash("M23 41L37 16L55 11L40 32Z",HONEY)
              + scale(STAR,19,18,.64) + path("M9 88Q14 71 31 81L41 88Z M64 89Q75 71 92 86Z",GREEN)),
    "close": turn(CROSS,45), "done": CHECK, "next": NEXT, "prev": turn(NEXT,180),
    "resume": path("M25 12Q25 6 34 12L88 48Q91 50 87 53L33 88Q25 93 25 86Z",SAGE,2.4)+light("M31 73V18L72 46",2)+scale(STAR,33,35,.30),
    "place": (path("M12 68H88V87H12Z",WOOD,2.2)
              +path("M18 74H40M27 80H65M62 75H80",width=1,color=BARK)
              +light("M14 70H85")+scale(CHECK,12,0,.76)),
    "remove": (path("M22 30H78L72 87H28Z",WOOD,2.2)
               +path("M36 41L38 78M50 39V80M64 41L62 78",width=2.3)
               +path("M14 20H37V10H63V20H86V31H14Z",WOOD,2.2)+light("M20 24H78")),
    "undo": (path("M8 42L44 13L42 33Q96 28 87 85Q74 46 42 52L44 71Z",SAGE,2.2)
             +light("M17 42L37 26L36 39Q66 35 78 52",1.8)),
    "move": spoke(path("M46 42V24H35L50 7L65 24H54V42Z",SAGE),4)+circle(50,50,10,GOLD),
    "rotate": (path("M12 52A38 38 0 1 1 70 83L63 73A26 26 0 1 0 24 52L37 48L18 71L5 48Z",SAGE,2)
               +light("M18 39A33 33 0 0 1 80 39")+scale(STAR,29,30,.42)),
    "recenter": spoke(path("M47 7H53V27H47Z",GOLD),4)+circle(50,50,30,"none",3)+circle(50,50,13,SAGE,2),
    "overview": "".join(f'<rect x="{x}" y="{y}" rx="6" width="30" height="30" {tint(c)} stroke-width="1.5"/>' for x,y,c in [(13,13,SAGE),(57,13,HONEY),(13,57,HONEY),(57,57,GREEN)]),
    "sound": (path("M15 69C30 52 18 20 50 20S70 52 85 69Z",HONEY,2)+circle(50,15,6,"none",3)
              +path("M16 68L11 76H89L84 68Z",GOLD)+path("M41 77Q50 99 59 77",WOOD)
              +scale(STAR,34,28,.32)+light("M31 52Q31 32 43 27")),
    "controls": (path("M17 70L24 59H76L83 70V82H17Z",WOOD,2)
                 +path("M17 70H83M37 59V52H63V59Z",GOLD)
                 +path("M44 52V26H56V52Z",HONEY)+circle(50,26,18,SAGE,2)
                 +light("M39 24Q40 17 47 16",2.7)+circle(50,73,3,HONEY)),
    "help": (path("M33 33C31 12 74 10 67 36Q66 44 54 51L51 60H45Q43 50 55 39C70 21 40 14 39 34Z",SAGE,2)
             +circle(48,71,5,GOLD)+WREATH),
    "menu": (path("M10 22L83 18L89 28L13 32Z M9 46L89 42L86 54L12 56Z M12 70L88 67L83 79L9 81Z",WOOD,2)
             + scale(LEAF,56,-2,.34)),
    "build": HOUSE,
    "bag": (path("M22 34C6 38 4 75 18 81L83 80Q95 51 78 34Z",WOOD,2.5)
            + path("M21 30Q50 11 78 29L84 79Q83 94 23 89Q12 88 17 65Z",GREEN,2.7)
            + path("M23 62L45 60V83H22Z M55 61L77 58L78 80L56 83Z",SAGE,2)
            + path("M16 26Q52 18 83 24L78 47Q49 62 20 46Z",SAGE,2.5)
            + path("M44 32H56V61H44Z",WOOD,2) + circle(50,52,5,GOLD,2)
            + path("M22 10L75 8Q89 11 81 26L23 30Z",HONEY,2.3)
            + circle(23,20,10,WOOD,2.3)+circle(23,20,5,HONEY,0)
            + path("M39 10L41 28M67 9L69 26",width=5,color=BARK)),
    "platform": (path("M9 59Q50 54 91 59L73 75L57 80L50 91L34 77L24 76Z", WOOD, 2.2)
                 +path("M6 59Q10 49 33 51H68Q92 50 94 59Q75 69 50 66Q20 68 6 59Z",GREEN)
                 +light("M20 60Q37 63 74 60",1.8)
                 +path("M50 8L73 32L57 30V54H43V30L27 32Z",GOLD,2.1)
                 +light("M38 26L50 14V46",1.6)),
    "codex": BOOK+pair(scale(LEAF,11,31,.34)),
    "map": (path("M7 22L35 10L65 22L93 11L90 77L65 89L36 77L8 88Z", HONEY, 2.7)
            + wash("M35 12L65 24V87L36 76Z",CLOUD)
            + path("M12 57L30 31L40 44L53 24L78 55L58 49L30 60Z", SAGE)
            + wash("M41 43L53 24L65 41L54 36L50 40Z",CLOUD)
            + path("M18 73Q23 58 42 65T79 51",width=4,color=CLAY)
            + circle(79,51,6,CLAY,2)),
    "settings": (spoke(path("M41 26L44 7H56L59 26Z",WOOD,1.7), 8)
                 + circle(50,50,31,GOLD,2.6) + circle(50,50,15,SAGE,2.6)),
    "display": (path("M10 19H90V81H10Z",WOOD,2.3)+path("M16 25H84V75H16Z",PALE)
                +circle(66,40,9,GOLD)+path("M16 66L36 39L60 75H16Z",GREEN)
                +path("M40 75L63 53L84 67V75Z",SAGE)),
}
for name, extra in [("zoom_in","M39 26V52"),("zoom_out","")]:
    ICONS[name] = (path("M60 52L91 82L82 92L51 62Z",WOOD,2.2)+circle(39,39,32,GOLD,2)+circle(39,39,25,PALE)
                   +path("M26 39H52"+extra,width=3.8)+light("M66 65L83 81",1.6))
ICONS["dig"] = (path("M45 22H55L57 86L50 93L43 86Z",WOOD,2)+light("M48 38V80")
                +path("M8 43Q17 3 82 18L92 32L77 30L60 34L45 31Q23 29 8 43Z",BLUE,2)
                +light("M28 23Q42 15 73 21")+path("M42 11H58V35H42Z",GOLD))
ICONS["shovel"] = (path("M46 29H54V70H46Z",WOOD)+path("M33 10H67Q66 32 50 32Q34 32 33 10Z",HONEY,2.1)
                   +path("M41 16H59Q50 33 41 16Z",CLOUD,1.2)+path("M28 57H72Q75 83 50 93Q25 83 28 57Z",BLUE,2.3)
                   +path("M43 53H57L54 72L50 77L46 72Z",GOLD,1.6)+light("M34 65Q36 78 45 83"))
ICONS["fill"] = scale(ICONS["shovel"],10,-1,.8)+path("M7 87Q25 57 43 73Q59 47 93 87Z",WOOD,2)+path("M24 78L35 77M51 73L68 75M60 81H82",width=1.4)
ICONS["travel"] = circle(50,50,40,GOLD,2)+circle(50,50,33,CLOUD)+path("M50 18L64 51L50 82L36 51Z",SAGE)+path("M50 18L64 51H36Z",GOLD)+circle(50,50,5)
ICONS["save"] = (path("M15 12L72 12L86 25V87H15Z",SAGE,2)+path("M29 13H65V40H29Z",HONEY)
                 +path("M55 20V32",width=4)+path("M27 86V55H74V86",CLOUD)+path("M38 65H63M38 76H56",width=1.5))
ICONS["locked"] = (path("M28 48V34C28 5 72 5 72 34V48",width=5)+path("M17 40H82V86H17Z",GOLD,2)
                   +circle(50,59,7,INK)+path("M50 65V72",width=4))
ICONS["note_blossom"] = (
    path("M47 12L57 10V68C57 95 15 94 16 75Q19 57 47 62Z", SAGE, 2.3)
    + path("M54 11Q87 17 85 49Q57 47 54 11Z", GREEN, 2)
    + scale(STAR,13,30,.26)
)

