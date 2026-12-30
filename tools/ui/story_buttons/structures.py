"""建材正立面。柱、屋面與牆身的線稿也用在整屋分頁。"""
from journal import path, circle, pair, wash, light, scale, STAR, HOUSE, GOLD, GREEN, SAGE, WOOD, BLUE, BARK, CLAY, SHALE, HONEY

PLANK = HONEY
SLATE = BLUE


def plank(x, y, w, h, color=PLANK):
    return path(f"M{x} {y}h{w}v{h}h-{w}Z",color,1.9)


def courses(x, y, w, h, n):
    result = path(f"M{x} {y}h{w}v{h}h-{w}Z",SHALE,2.2)
    for i in range(n):
        top = y + i*h/n
        split = x + w*(.34 if i%2 else .64)
        result += (wash(f"M{x+1} {top+2}H{split}L{split-5} {top+h/n-1}H{x+1}Z", HONEY if i%2 else SHALE)
                   +path(f"M{x} {top}h{w}M{split} {top}v{h/n}",width=1.6)
                   +light(f"M{x+3} {top+2.3}h{w*.26}",1.25))
    return result


POST = (path("M15 19H26V84H15Z",CLAY,2) +light("M18 24V80",1.6)
        +path("M13 20V14L20 8L28 14V20Z M12 74H29V86H12Z", GOLD))
POLE = (path("M36 19H64V81H36Z",PLANK,2)+path("M44 22V77M54 22L56 51L53 75",width=1.3,color=BARK)
        +light("M39 21V78",2.8)+path("M30 10H70V21H30Z M29 78H71V90H29Z",WOOD)
        +path("M36 23H64V30H36Z M36 68H64V76H36Z",GOLD))
WALL = "".join(plank(13,16+i*17,74,17, PLANK if i%2 else WOOD) for i in range(4))
WINDOW = (path("M28 28H72V70H28Z",BLUE,2)
          +path("M50 29V69M29 49H71",width=3.2)+light("M33 43V33H44M56 63L65 54")
          +plank(23,66,54,10,WOOD))
DOOR = (path("M29 86V48C29 21 71 21 71 48V86Z",SAGE,2.2)
        +path("M36 85V48Q50 20 64 48V85M50 37V84",width=1.7,color=HONEY)
        +circle(56,64,3.4,GOLD,1.4))
THATCH = (path("M5 69Q23 62 38 26L50 11L62 26Q76 61 95 69L86 75L76 73L70 80L52 75L40 80L24 74L15 77Z",HONEY,2.2)
          +pair(wash("M10 69Q32 59 46 24L35 56L41 52L34 75L23 72L15 75Z",WOOD)
                +path("M44 32L24 65M47 42L36 68M45 60L43 72",width=1.5)
                +light("M38 36L22 59M32 67L42 46",1.8))
          +path("M22 54Q50 61 78 54M37 27H63",width=3.1,color=BARK)+circle(50,15,5,GOLD))
DOME = (path("M11 69Q11 27 50 20Q89 27 89 69Z",SAGE,2.4)
        +pair(wash("M14 67Q18 30 48 23Q31 34 29 67Z",SAGE)
              +path("M29 68Q30 35 47 23M41 68Q41 33 50 21",width=1.65)
              +light("M20 47Q29 31 38 29",2.4))
        +path("M6 66H94V78H6Z",SHALE,2)+circle(50,18,6,GOLD)+scale(STAR,37,39,.26))
SLATS = (path("M13 66L50 19L87 66Z",SAGE,2)
         +pair(path("M6 64L50 11V29L15 73Z",WOOD,2.2)+light("M12 63L48 20",1.8)
               +path("M32 62L50 39M43 64L50 55",width=2,color=HONEY))
         +plank(13,65,74,12))
BASE = pair(path("M16 47H28V82H16Z",WOOD,2)+light("M19 53V77",1.6))
BENCH = BASE+plank(21,58,58,10,CLAY)+plank(9,41,82,15)+plank(14,21,72,15)+pair(circle(22,29,2,WOOD,1))
TABLE = (pair(path("M23 44H35L29 81H16Z",WOOD)+light("M26 49L21 76"))
         +plank(21,48,58,12)+plank(6,29,88,19)+scale(STAR,41,29,.18))
LAMP = (path("M46 50H54V87H46Z M36 83H64V91H36Z",WOOD)
        +path("M29 30H71L66 61H34Z",HONEY,2.2)
        +path("M19 32L50 9L81 32Z",SAGE,2.3)+light("M28 29L48 15")
        +path("M34 61H66L60 68H40Z",WOOD)+scale(STAR,35,30,.30)+circle(50,10,4,GOLD))
POT = (pair(path("M49 47Q12 52 15 18Q40 16 49 47Z",GREEN,2)+light("M24 25L45 44"))
       +path("M49 49Q34 20 50 7Q68 24 49 49Z",SAGE)+light("M49 17V40")
       +path("M17 48H83L74 87H26Z",CLAY,2.1)+plank(11,42,78,12)
       +path("M26 63H74M29 80H72",width=1.5,color=HONEY)+scale(STAR,38,57,.24))
HUT = (scale(WALL,10,27,.8)+scale(DOOR,16,29,.68)+scale(THATCH,1,-2,.98))
STONE_HOUSE = courses(16,42,68,46,3)+scale(DOOR,14,26,.72)+scale(DOME,1,-5,.98)
PERGOLA = (pair(POST)+plank(7,31,86,10)+plank(5,16,90,10)
           +pair(path("M10 13Q26 7 42 28Q15 34 10 13M23 29Q36 45 17 58Q13 38 23 29Z",GREEN,1.7)
                 +light("M14 17L34 24M21 36L19 49"))+scale(STAR,39,23,.22))
DECK = (pair(scale(POST,0,12,.84))+plank(12,34,76,11)+plank(4,61,92,14)
        +path("M26 61V46M42 61V46M58 61V46M74 61V46",width=3.4)+scale(STAR,39,8,.22))
ITEMS = {
    "wall_wood": WALL, "wall_stone": courses(12,16,76,70,4),
    "wall_door": WALL+DOOR, "wall_window": WALL+WINDOW,
    "floor_wood": plank(7,28,86,19)+plank(7,48,86,19,CLAY)+pair(circle(16,38,2,WOOD,1)+circle(16,57,2,WOOD,1)),
    "floor_stone": courses(7,29,86,40,2),
    "pillar_wood": POLE, "pillar_stone": courses(33,17,34,66,4)+path("M25 9H75V22H25Z M24 79H76V91H24Z",SLATE)+scale(STAR,38,37,.24),
    "roof_dome": DOME, "roof_thatch": THATCH, "roof_slats": SLATS,
    "fence": plank(8,27,84,13)+plank(8,54,84,13)+pair(POST)+scale(POST,30,0,1),
    "bench": BENCH, "table": TABLE, "lantern_post": LAMP, "planter": POT,
    "hut": HUT, "pergola": PERGOLA, "stone_house": STONE_HOUSE, "deck": DECK,
}
ICONS = {"part_"+name: art for name,art in ITEMS.items()}
ICONS["parts"] = plank(11,20,78,18)+plank(11,40,78,18)+courses(11,60,78,22,1)+scale(STAR,34,24,.32)
ICONS["homes"] = HOUSE + scale(STAR,34,30,.32)

