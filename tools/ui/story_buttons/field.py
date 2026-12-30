"""水族袋、自然與圖鑑。四種魚共用正面的頭身骨架，以鰭形、鱗斑和尾部區分。"""
from journal import path, circle, wash, light, scale, pair, spoke, turn, STAR, HOUSE, LEAF, NEXT, WOOD, SAGE, GREEN, GOLD, CLOUD, INK, BLUE, PALE, BARK, CLAY, LILAC, SHALE, HONEY

NACRE = CLOUD
WATER = BLUE
MOSS = GREEN
MIST = PALE
ROCK = SHALE
OCHRE = WOOD
WAVES = (path("M7 74Q16 69 28 73T51 73T74 73T94 73M17 84Q27 80 38 83T62 83T83 83",width=2.6,color=SAGE)
         +light("M14 76Q22 74 29 76M52 76Q64 71 73 75",1.9))


def fish(i):
    skin,fin = [(CLOUD,BLUE),(HONEY,CLAY),(GREEN,SAGE),(LILAC,BLUE)][i]
    tail = (path("M50 65Q33 70 32 85Q43 86 50 80Q57 86 68 85Q67 71 50 65Z",fin) if i != 3 else
            pair(path("M50 64Q9 65 15 91Q36 81 50 88Z",fin,1.8)+light("M25 82L39 75")))
    wing = ["M33 43Q22 32 7 29Q8 53 30 58Z","M32 42Q4 22 8 52Q14 69 32 60Z",
            "M32 41L9 31L13 47L7 54L29 60Z","M33 44Q12 26 6 16Q6 51 23 62L13 66Q20 78 35 62Z"][i]
    body = (tail+pair(path(wing,fin,2)+light("M14 42Q18 48 28 51M19 51L26 54",1.5))
            +path("M40 26L50 6L60 26Z",fin,1.8)
            +path("M50 17C14 17 18 72 50 76C82 72 86 17 50 17Z",skin,2.2)
            +wash("M28 48Q50 58 72 48Q65 72 50 74Q35 72 28 48Z",NACRE)
            +pair(path("M28 44Q21 45 26 54Q29 60 36 59",width=1.6)
                  +circle(30.5,40,3.45,INK,1.2,HONEY)+light("M29 39L30 38",1.15))
            +path("M43 50Q50 48 57 50M46 53Q50 54 54 53",width=1.55,color=BARK)
            +light("M36 27Q46 19 58 24",2))
    if i == 0:
        body += scale(STAR,38,19,.24)+pair(path("M38 60Q38 66 45 64",width=1.4,color=fin))
    elif i == 1:
        body += pair(wash("M40 23L47 21L45 40Z M34 29L38 27L39 34Z",fin))+light("M49 22L50 35",2.5)
    elif i == 2:
        body += "".join(circle(x,y,r,fin,.7) for x,y,r in [(40,29,4),(49,38,4),(51,24,3),(60,30,3),(37,47,2),(65,47,2)])
    else:
        body += path("M40 24L50 39L60 24L50 31Z",fin,1)+pair(path("M41 60Q32 82 8 68",width=1.8,color=fin))
    return body


RIVER_FISH = (path("M34 36Q33 8 60 18L68 37Z M34 62Q37 89 53 82L52 63Z", CLAY,2.2)
              + path("M67 50Q84 28 96 30L88 50L95 69Q83 72 67 50Z", GOLD,2.4)
              + path("M5 49Q28 8 75 48Q44 90 5 55Z",SAGE,2.6)
              + wash("M7 53Q34 62 69 52Q43 84 7 53Z",HONEY)
              + path("M33 53Q43 45 55 50Q47 61 33 53Z",GOLD)
              + circle(21,46,5,INK,1.7,CLOUD)+circle(20,45,1.5,CLOUD,0))
SACK = (path("M35 9Q50 16 65 9L59 24C87 46 98 91 50 90C2 91 13 46 41 24Z",CLOUD,2.2)
        +path("M24 45Q35 38 49 44T76 45Q97 88 50 88Q3 88 24 45Z",WATER,1.5)
        +pair(light("M22 57Q17 69 30 79",2.5)+path("M36 23L28 26L23 20L41 21",GOLD))
        +path("M37 19H63V26H37Z",WOOD,1.7)+scale(fish(1),19,33,.62))
ISLAND = (path("M10 50L18 66L34 71L46 91L65 79L68 69L80 66L91 48Z",ROCK,2.2)
          +wash("M32 60L48 86L52 68L67 59Z",BARK)+path("M26 61L30 67M63 63L57 75",width=1.1)
          +path("M7 50Q16 35 36 41Q51 31 72 40L84 40L94 51Q49 68 7 50Z",GREEN,2.1)+light("M14 49Q38 58 64 54",1.6))
TREE = (path("M44 45L41 83H59L54 40Z",WOOD)+path("M45 64L37 48M54 54L63 39",width=3.2)
        +path("M19 51L9 35L23 17L49 7L76 15L91 39L78 53L51 59L27 56Z",MOSS,2.1)
        +wash("M13 35L27 18L48 10L73 19L55 34L35 30L24 46Z",SAGE)
        +path("M23 47L35 34L53 38L67 25",width=1.3,color=HONEY))
STONE = (path("M7 66L15 35L37 15L70 19L94 54L84 78L41 85L18 79Z",SHALE,2.2)
         +wash("M10 65L18 35L40 18L66 21L52 43L26 46Z",HONEY)
         +path("M15 70L28 46L57 43L77 72M56 43L69 25",width=1.45)
         +path("M46 70L61 62M20 60L27 51",width=2,color=HONEY))
WOODCUT = (circle(50,50,39,WOOD,2)+circle(50,50,32,HONEY)
           +path("M26 59Q19 26 49 24C86 20 81 74 52 76Q28 74 29 51C31 22 73 27 68 53Q64 72 47 66Q30 57 45 44Q55 36 59 52L53 57M72 26L61 37M33 79L40 66",width=1.8,color=BARK))
CRYSTAL = (pair(path("M44 83L18 72L8 40L19 29L40 47Z",SAGE)+light("M15 42L27 66"))
           +path("M50 9L71 34L62 78L50 89L35 78L29 34Z",WATER,2.3)
           +wash("M50 14L67 34L51 80Z",SAGE)+path("M31 34L50 43L69 34M50 43V81",width=1.55)+light("M36 31L48 16",2))
PAW = (path("M23 68Q50 18 77 68Q90 94 53 81Q48 79 41 82Q13 90 23 68Z",WOOD,2.2)
       +pair(path("M33 13C46 6 54 36 41 39C27 43 21 18 33 13Z M13 33C24 25 36 54 24 57C13 60 2 39 13 33Z",WOOD,2))
       +scale(STAR,35,49,.3))
DROP = (path("M50 7Q57 26 75 47C98 96 2 96 25 47Q44 24 50 7Z",WATER,2.3)
        +wash("M41 73Q76 69 62 35Q99 82 41 73Z",SAGE)+light("M31 58Q30 46 44 31",2.8))
RUIN = (pair(path("M16 32H34V77H16Z M11 27H39V36H11Z M13 71H38V81H13Z",ROCK,2)+light("M21 39V68"))
        +path("M8 29L50 10L92 29Z M7 81H93V90H7Z",HONEY,2.1)+scale(STAR,33,37,.34))
HOOK = (path("M52 16H61V62C61 91 10 99 11 52L7 56L12 33L29 51H22C20 81 52 78 52 61Z",BLUE,2.1)
        +circle(56,18,10,GOLD,2)+circle(56,18,4,SAGE)+light("M55 35V57")+scale(STAR,61,30,.34))
REEL = circle(50,50,39,WOOD,2)+circle(50,50,32,GOLD)+circle(50,50,25,SAGE)+spoke(path("M50 48V28",width=3.2,color=NACRE),6)+circle(50,50,9,NACRE)+path("M49 54L79 80L84 73L54 46Z",NACRE)+circle(81,78,7,WOOD)
POND = scale(HOUSE,8,-5,.84)+path("M9 66Q26 51 50 58Q80 54 91 66Q92 88 50 90Q8 88 9 66Z",WATER)+WAVES
ICONS = {
    "compass": circle(50,50,37,CLOUD)+spoke(path("M50 8L57 50H43Z",SAGE),4)+circle(50,50,8,GOLD),
    "forest":pair(scale(TREE,-1,19,.64))+scale(TREE,14,2,.72),
    "cold":spoke(path("M46 50V11L50 5L54 11V26L67 18V26L54 35V50Z",WATER,1.6),6)+circle(50,50,10,CLOUD),
    "sky":circle(57,35,23,GOLD,2)+path("M13 77C-5 70 11 45 27 51C25 26 63 20 68 50C97 38 103 76 80 77Z",MIST,2.2)+light("M32 48Q35 35 49 35",2.4),
    "plant":scale(LEAF,6,3,.93), "stone":STONE,"wood":WOODCUT,"mineral":CRYSTAL,
    "soil":path("M6 76Q14 54 31 53Q44 35 61 48Q81 47 94 76Z",WOOD,2)+path("M18 69L32 61M48 67L52 64M61 57L69 62",width=2,color=HONEY)+pair(scale(LEAF,47,9,.4)),
    "island":ISLAND+scale(TREE,22,0,.56),"animal":PAW,"water":DROP+scale(WAVES,0,6,1),"ruin":RUIN,
    "cave":STONE+path("M25 80L30 49L49 35L65 41L77 80Z",BARK,2)+scale(STAR,39,46,.22),
    "fish_species":fish(1),"fish":RIVER_FISH,"keep":SACK,"hook":HOOK,"reel":REEL,
    "release":scale(fish(0),12,-5,.76)+WAVES+scale(turn(NEXT,90),57,28,.43),
    "stock":POND+scale(fish(1),26,44,.48)
}
for i in range(4):
    ICONS[f"send_{i}"] = fish(i)+scale(NEXT,109,11,.78)+scale(POND,195,0,1)

