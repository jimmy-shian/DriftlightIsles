"""獨立原型的島嶼、連結、水路與天體。日夜是同一顆天體的兩種狀態。"""
from journal import path, circle, light, wash, scale, pair, turn, spoke, STAR, NEXT, SAGE, GREEN, GOLD, HONEY, CLOUD, WOOD, PALE, ICONS as BASE, BLUE, BARK, INK
from field import ISLAND, WAVES, DROP, WATER
from wayfinder import WIND, WATCH, PIN

HELM = (spoke(path("M46 47L45 11Q50 1 55 11L54 47Z",WOOD,2),8)
        +circle(50,50,30,"none",7,GOLD)
        +circle(50,50,15,SAGE,2.2)+scale(STAR,37,37,.26))
PAIR = pair(scale(ISLAND,-1,28,.53))
APART = (pair(path("M5 51L37 44L41 59L35 65L40 71L26 90L17 72L11 68Z", WOOD, 2.6)
              + wash("M13 58L34 56L26 85L19 68Z", BARK)
              + path("M5 50Q9 41 20 41L28 36L40 40L35 55Q21 61 5 50Z", GREEN, 2.2)
              + path("M15 63L19 62M19 69L23 67M26 80L29 75", width=1.45)
              + path("M41 20Q24 18 7 21M22 7L6 21L23 33", width=4.8)
              + path("M12 21L23 16V26Z", GOLD, 0))
         + path("M53 34L47 50L54 54L48 70", width=2.6, color=BARK))
FUSED = (path("M8 49L92 49L81 68L66 71L51 91L36 77L26 75Z", WOOD, 2.6)
         + wash("M23 56L47 61L51 87L37 74L30 72Z", BARK)
         + path("M6 48L21 39L38 43Q50 33 66 41L77 39L94 48Q82 59 51 59Q20 59 6 48Z", SAGE, 2.3)
         + path("M25 62L30 68M31 63L35 69M69 64L78 61", width=1.5)
         + pair(path("M6 20Q20 21 41 19M27 7L42 19L27 32", width=4.8)
                + path("M36 19L25 15V25Z", SAGE, 0))
         + path("M50 27Q52 43 70 47Q53 50 50 68Q47 50 30 47Q47 43 50 27Z", GOLD, 2.2, INK))
CORE = (circle(50,50,38,SAGE,2.4)+circle(50,50,31,"none",2.5,HONEY)
        +spoke(path("M47 13L50 6L53 13L50 25Z",GOLD,1.5),4)
        +path("M50 20L71 50L50 80L29 50Z",PALE,2.2)+scale(STAR,31,30,.39))
LINK = (path("M39 55L26 67C9 84 -2 56 15 45L31 30Q57 13 60 42L50 51Q53 31 37 40L21 55Q16 64 24 60L33 51Z",GOLD,2))
MOON = (circle(50,50,39,BLUE,2.3)+path("M53 17C17 34 46 84 79 58C66 96 15 79 18 43Q22 22 53 17Z",CLOUD,2)
        +scale(STAR,48,15,.34)+scale(STAR,37,37,.19))
SUN = (spoke(path("M44 21L50 6L56 21Z",GOLD),8)+circle(50,50,26,HONEY,2.4)+scale(STAR,27,27,.46))
ICONS = {
    "lab_cut": PAIR+path("M53 9L39 54L51 51L45 91L63 40L51 43L64 9Z",HONEY,2),
    "lab_separate": APART, "lab_fuse": FUSED,
    "lab_helm": HELM, "lab_sail": scale(ISLAND,0,7,.93)+scale(PIN,27,-1,.64)+scale(NEXT,55,15,.44),
    "lab_anchor": (circle(50,19,11,GOLD,2.3)+circle(50,19,5,SAGE)
                   +path("M45 29H55V38H69V46H55V75Q68 73 75 63L68 61L89 47L86 72L82 67Q72 85 50 92Q26 83 18 67L13 72L11 47L32 61L25 64Q31 74 45 75Z",SAGE,2.4)),
    "lab_drift": scale(ISLAND,0,14,.87)+scale(WIND,21,-2,.74),
    "lab_link": LINK + turn(LINK,180)+path("M36 63L66 36",width=4.2,color=SAGE),
    "lab_untie": pair(scale(LINK,0,11,.75))+path("M43 14L50 37L59 14M42 86L51 64L60 86",width=3.2,color=WOOD),
    "lab_bridge": (pair(path("M12 19H22V84H12Z",WOOD,2.4)+light("M15 24V78"))
                   +path("M7 57Q50 77 93 57V70Q50 89 7 70Z",GOLD,2.2)+path("M8 27Q50 58 92 27M35 42V65M50 45V67M65 42V65",width=3)),
    "lab_rope": (path("M13 81C55 90 96 52 68 26C39 0 8 22 12 47C15 74 65 78 62 42C59 22 28 24 27 44Q24 58 48 51L90 77",width=6.5)
                 +path("M13 81C55 90 96 52 68 26C39 0 8 22 12 47C15 74 65 78 62 42C59 22 28 24 27 44Q24 58 48 51L90 77",width=2.3,color=HONEY)
                 +path("M13 81L16 77M24 85L29 78M45 79L49 71M76 62L70 70M81 69L78 76",width=2.5)),
    "lab_core": CORE, "lab_restore": scale(CORE,20,1,.79)+scale(BASE["undo"],-4,25,.80),
    "lab_snapshot": scale(ISLAND,0,-3,.95)+scale(WATCH,39,4,.61),
    "lab_preview": path("M6 50Q50 -9 94 50Q50 109 6 50Z",CLOUD,2.5)+scale(CORE,17,17,.66),
    "lab_water": scale(DROP,0,4,.79)+scale(BASE["rotate"],41,16,.55)+WAVES,
    "lab_spill": (scale(ISLAND,-1,-6,.82)+path("M39 32Q70 25 70 47L74 81L54 77L57 50Q55 40 39 43Z",WATER,2)
                  +light("M62 43L65 69",2.6)+scale(WAVES,9,3,.96)),
    "lab_day": SUN, "lab_night": MOON, "lab_land": scale(ISLAND,3,2,.96)+scale(turn(NEXT,90),18,-1,.64),
    "lab_orbit": (scale(SUN,8,9,.82)+path("M25 39C-25 96 113 36 83 27Q109 31 74 53C22 85 -15 77 25 39Z",SAGE,1.6)+circle(19,68,7,PALE)),
}
