"""存檔、操作與探索符號。向外與向內、標記與收藏都以不同輪廓識別。"""
from journal import path, circle, light, wash, scale, pair, spoke, turn, STAR, LEAF, NEXT, BOOK, CHECK, SAGE, GREEN, GOLD, HONEY, CLOUD, WOOD, PALE, ICONS as BASE, BLUE, CLAY, BARK
from field import DROP, RUIN, WAVES, WATER, ICONS as FIELD
from compositions import lyre

PAD = (path("M13 38Q17 20 36 22Q50 27 64 22Q84 18 88 41L94 70Q94 86 80 82Q75 81 64 68H36Q26 82 19 83Q3 85 7 66Z",SAGE,2.6)
       +wash("M14 42Q19 20 35 24Q50 29 65 24Q83 21 86 42L89 56Q79 47 66 58Q50 55 34 59Q20 49 11 57Z",BLUE)
       +light("M15 43Q20 24 33 27M68 27Q79 23 83 39",2.1)
       +path("M23 32H33V40H42V50H33V59H23V50H14V40H23Z",HONEY,2.2)
       +circle(65,50,6.3,GOLD,2)+circle(78,39,6.3,CLAY,2)
       +path("M44 61H56",width=3,color=HONEY))
HORN = (path("M17 39Q32 37 52 17Q57 13 58 21Q53 49 58 79Q58 86 51 82Q34 64 17 62Z",GOLD,2.4)
        +wash("M20 44Q36 42 52 26L51 45Q32 53 20 52Z",HONEY)
        +wash("M20 57Q34 55 51 61L54 80Q35 62 20 60Z",WOOD)
        +path("M11 36H24V65H11Q5 50 11 36Z",SAGE,2.2)+light("M13 40L13 53",2)
        +path("M52 17Q54 12 60 16Q68 50 60 84Q53 88 52 81Q46 51 52 17Z",HONEY,2.2)
        +path("M70 35Q82 50 70 65M79 22Q102 50 79 78",width=4.6,color=SAGE)
        +light("M28 40L42 31M55 22Q52 36 53 55",2.4))
WINDOW = (path("M13 81V44C12 -2 87 -2 87 44V81Z",WOOD,2.6)
          +path("M20 77V44C20 7 80 7 80 44V77Z",PALE,2)
          +circle(61,37,10,HONEY,1.9)+light("M25 42Q31 39 40 41M67 52H76",2.5)
          +path("M20 62L36 42L61 76H20Z",GREEN,1.8)
          +wash("M28 55L36 44L47 59L37 54L33 57Z",CLOUD)
          +path("M20 71Q38 73 54 60Q66 50 80 59V77H20Z",SAGE,1.8)
          +light("M39 70Q47 69 57 62M18 41Q19 21 39 15",2.1)
          +path("M9 77H91L88 86H12Z",GOLD,2.2)+light("M16 80H78",1.8))
LEDGER = (path("M19 21Q19 12 30 12H79L84 19V81Q84 86 77 86H28Q17 86 17 77Z",WOOD,2.5)
          +path("M20 74H79V84H26Q18 84 20 74Z",CLOUD,1.8)+path("M30 79H74",width=1.3,color=GOLD)
          +path("M56 73H69V93L62 88L56 93Z",CLAY,2)
          +path("M17 24Q17 13 27 12H80V72H25Q19 73 17 78Z",SAGE,2.4)
          +path("M27 13V72Q19 72 17 78V22Q17 14 27 13Z",GOLD,1.8)
          +light("M32 17H73M22 22V51",1.8)
          +path("M46 24H59V42H72L53 62L33 42H46Z",HONEY,2.2)+light("M50 28V46H42L52 56",2))
TABS = {"controls": PAD, "sound": HORN, "display": WINDOW, "save": LEDGER}

TRAY = (path("M12 50H26V69H74V50H88V85H12Z", SAGE,2.4)
        + path("M12 69H88M40 69V78H60V69Z",GOLD,1.6) + light("M16 55V65M84 55V65M19 74H33"))
PAGE = (path("M18 11H66L82 27V89H18Z",CLOUD,2.5) + path("M66 12V28H81M30 36H60M30 46H68M30 56H48",width=2.5,color=SAGE))
WATCH = (circle(50,50,38,SAGE,2.4)+circle(50,50,31,CLOUD)+spoke(path("M50 22V27",width=3),4)
         + path("M50 31V50L67 56",width=4)+circle(50,50,4,GOLD))
SHIELD = (path("M50 8Q69 21 85 18L82 56Q78 79 50 92Q22 79 18 56L15 18Q31 21 50 8Z",SAGE,2.5)
          + path("M50 16Q64 26 78 25L75 55Q71 73 50 84Q29 73 25 55L22 25Q37 26 50 16Z",width=2,color=GOLD))
WARN = (path("M45 13Q50 5 55 13L92 78Q94 85 85 85H15Q6 85 9 78Z",CLAY,2.6)
        + path("M50 32L50 57",width=5)+circle(50,70,4.4,BARK))
LENS = (path("M8 31H29L35 19H64L71 31H91V83H8Z",SAGE,2.3)+circle(50,56,23,HONEY)+circle(50,56,17,BLUE)
        +circle(44,51,5,CLOUD,1)+circle(79,41,4,GOLD)+light("M15 36H26M57 68L63 61"))
WIND = (path("M9 38H65C85 40 74 11 62 24M17 52H80Q100 51 86 34M8 67H51C72 70 57 94 46 80",width=5,color=SAGE)
        +scale(LEAF,9,1,.34)+scale(STAR,64,54,.36))
CLIMB = (path("M8 87V56H30V33H53V11H84V87Z",WOOD,2.2)+path("M9 56L29 72M54 33L66 52L82 56",width=2)
         +light("M13 61H35V39H59V16H78",2.6)+scale(turn(NEXT,-90),36,24,.74))
SETTINGS = {
    "save_export": TRAY+scale(turn(NEXT,-90),16,0,.68),
    "save_import": TRAY+scale(turn(NEXT,90),16,0,.68),
    "save_snapshot": scale(PAGE,-2,0,.92)+scale(WATCH,38,40,.6),
    "save_verify": SHIELD+scale(CHECK,22,21,.57),
    "save_error": scale(PAGE,-2,0,.94)+scale(WARN,35,37,.64),
    "save_version": scale(PAGE,-2,-1,.85)+scale(PAGE,15,16,.84)+scale(STAR,47,48,.42),
    "save_recover": scale(WATCH,10,1,.82)+scale(BASE["undo"],-1,29,.76),
    "save_space": (path("M23 17H77L91 59V81H9V59Z",PALE,2.3)+path("M9 59H91V81H9Z",SAGE)
                   +circle(74,70,5,HONEY)+light("M17 70H43",3)+scale(WARN,25,10,.50)),
    "ledge": CLIMB, "unstuck": scale(BASE["platform"],0,6,.96)+pair(path("M9 47V17H24V43Z",WOOD)),
    "wind_limit": WIND + path("M50 4H92",width=4,color=WOOD),
    "camera": LENS, "music_track": scale(lyre(),0,1,.84)+scale(BASE["note_blossom"],43,26,.63),
    "quality": (scale(BASE["display"],0,6,.86)+scale(STAR,48,-1,.52)+scale(STAR,59,49,.39)),
    "fps": (path("M11 71A42 42 0 1 1 89 71L77 66A29 29 0 1 0 23 66Z",SAGE,2.2)
            +path("M45 54L77 28L55 62Z",GOLD,2)+circle(50,58,7,HONEY)+path("M27 82H73",width=4)),
    "weather": scale(FIELD["sky"],6,-3,.88)+path("M28 70L21 82M48 74L40 89M68 70L61 82",width=4,color=SAGE),
    "time": scale(WATCH,-2,6,.86)+scale(STAR,57,0,.43),
    "ruin_guard": scale(RUIN,-1,0,.92)+scale(SHIELD,48,47,.51)+scale(STAR,60,58,.27),
}

PIN = (path("M50 91C44 75 17 62 17 39C17 -3 83 -3 83 39C83 62 56 75 50 91Z",CLAY,2.6)
       +circle(50,38,22,SAGE,2)+scale(STAR,29,17,.42)+light("M26 31Q31 18 43 16",2))
PEN = (path("M16 71L66 17L84 34L32 86L8 92Z",GOLD,2.2)
       +path("M66 17L75 8Q83 6 93 23L84 34Z",CLAY)+path("M62 22L79 39M16 71L32 86L9 92Z",CLOUD)
       +path("M10 91L14 80L21 88Z",SAGE)+light("M24 69L63 28",3)+path("M42 89Q54 79 65 86T92 83",width=2.5,color=SAGE))
STREAM = (path("M6 66L30 24L47 48L68 17L94 66Z",GREEN,2.2)
          +path("M42 46C79 49 45 59 50 63Q53 71 89 73L63 89C10 79 19 63 40 58Q57 51 32 50Z", WATER)
          +light("M44 63Q28 72 60 79M62 33L67 24L74 36",2.5))
OWL = (path("M16 13L36 26Q50 22 64 26L84 13L80 47Q95 87 50 87Q5 87 20 47Z",WOOD,2.3)
       +pair(circle(34,44,17,HONEY)+circle(36,44,9,SAGE)+circle(33,41,3,CLOUD,0)
             +path("M36 66L41 71L46 66",width=2.1,color=CLOUD))
       +path("M44 54H56L50 63Z",GOLD)+path("M14 87H86",width=4,color=SAGE))
EXPLORE = {
    "map_pin": PIN, "map_add": scale(PIN,-3,0,.93)+circle(74,68,20,SAGE)+path("M62 68H86M74 56V80",width=4.6),
    "map_name": PEN, "map_favorite": path("M25 10H75V89L50 72L25 89Z", SAGE,2.4)+scale(STAR,19,11,.62),
    "map_unfavorite": scale(PIN,-2,2,.88)+circle(74,70,19,WOOD)+path("M63 70H85",width=4.6),
    "map_layers": (path("M8 64L50 44L92 64L50 87Z",WOOD)+path("M8 49L50 28L92 49L50 72Z",GOLD)
                   +path("M8 34L50 12L92 34L50 56Z",SAGE,2.3)+light("M24 34L50 20L74 34",2.2)),
    "map_group": scale(PIN,-2,24,.72)+scale(PIN,33,0,.72),
    "codex_recent": scale(BOOK,0,7,.93)+scale(WATCH,41,39,.60), "owl": OWL,
    "story_event": scale(BASE["story"],0,3,.85)+scale(BOOK,32,36,.68)+scale(STAR,52,48,.28),
    "story_clue": scale(BOOK,1,4,.95)+scale(BASE["zoom_out"],26,4,.74)+scale(STAR,43,21,.24),
    "revive": scale(RUIN,0,17,.84)+scale(LEAF,34,0,.65)+scale(STAR,2,4,.36),
    "stream": STREAM, "swim": (circle(66,31,11,HONEY,2.4)+path("M7 59L44 39L29 30L19 46L11 39L27 16L63 44L52 62Z",SAGE,2.2)+WAVES),
    "water_path": scale(DROP,2,7,.76)+scale(NEXT,35,29,.64)+WAVES,
}
