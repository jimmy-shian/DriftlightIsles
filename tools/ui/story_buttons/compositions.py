"""正立的樂器與合成標記，一律共用手札的材料色。"""
from journal import path, circle, scale, pair, light, STAR, turn, GOLD, WOOD, CLOUD, SAGE, INK, BARK, HONEY


def lyre():
    strings = "".join(path(f"M{x} 30V79", width=2.5, color=BARK) for x in range(34,73,12))
    return (strings + path("M15 20Q28 -1 50 19Q64 31 86 21L81 81L69 85L74 35Q55 39 39 26Q24 63 47 79L29 83Q10 58 24 29Z",WOOD,2.6)
            + circle(25,21,11,GOLD,2)+circle(25,21,4,BARK,0)
            + path("M21 79L84 75L89 89L16 91Z",GOLD,2)
            + light("M31 31Q21 58 39 75M45 21Q56 32 73 29",2.4))


FLUTE = turn(path("M39 5H61V95H39Z",HONEY,2.4)
             + path("M38 10H62V20H38Z M38 81H62V90H38Z",WOOD,2)
             + "".join(circle(50,y,3.6,INK,0) for y in range(30,80,12))
             + path("M40 20Q18 31 23 51L34 47Q25 34 40 20Z",SAGE),38)
CHIME = (pair(path("M10 14H18V88H10Z M5 84H25V91H5Z",WOOD))
         +path("M5 17H95V27H5Z",WOOD,2.4)
         + "".join(path(f"M{x} 26V43",width=3) + circle(x,69,4,BARK)
                   + path(f"M{x-10} 68q3 -4 3 -19q7 -18 14 0q0 15 3 19Z",GOLD,2)
                   + light(f"M{x-4} 53v6",2) for x in (28,50,72)))
INSTRUMENTS = {"lyre":lyre(), "chime":CHIME, "flute":FLUTE, "instrument":lyre()}


def finish(icons):
    icons.update(INSTRUMENTS)
    icons["recall"] = scale(icons["fish"], 0, 18, .80) + scale(icons["undo"], 42, 0, .57)
    icons["archive"] = scale(icons["codex"],0,12,.86)+scale(icons["story"],54,3,.46)
    icons["stop"] = path("M21 21H79V79H21Z", SAGE, 2.6)+scale(STAR,33,33,.34)
    icons["play_story"] = scale(icons["story"],0,0,.95)+scale(icons["resume"],41,36,.59)
    icons["lock_story"] = scale(icons["story"],3,3,.87)+scale(icons["locked"],41,39,.585)

