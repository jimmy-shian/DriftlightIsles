"""夥伴動作、物種與花草的小圖鑑。"""
from journal import path, circle, light, scale, pair, spoke, turn, STAR, LEAF, NEXT, HOUSE, SAGE, GREEN, GOLD, HONEY, CLOUD, WOOD, ICONS as BASE, INK, CLAY
from field import PAW, DROP, WATER, fish, ICONS as FIELD
from wayfinder import PEN, WATCH

HEART = (path("M50 88C31 72 1 54 10 28Q23 3 50 27Q77 3 90 28C99 54 69 72 50 88Z",CLAY,2.4)
         + light("M18 38Q20 22 32 23",3))
HAND = (path("M30 72L9 44Q5 34 16 33L29 46L20 21Q19 11 29 12L40 36L38 13Q41 4 49 10L54 34L59 16Q65 8 70 18L67 43L79 32Q91 29 87 42L74 66L69 79L43 86Z",HONEY,2.3)
        +path("M31 47Q53 48 55 66",width=2)+path("M33 78L72 69L76 83L36 92Z",SAGE)+light("M43 83L64 78",2))
PAT = (path("M15 55L12 29L35 42Q46 38 57 42L77 30L74 55Q86 80 46 90Q7 84 15 55Z",CLAY,2.6)
       +path("M16 65Q36 65 46 77Q57 65 75 65Q74 82 46 89Q20 84 16 65Z",CLOUD,1.6)
       +path("M23 59Q29 66 36 59M55 59Q62 66 68 59",width=3)
       +path("M40 73Q46 70 52 73L46 79Z",SAGE,1.8)
       +path("M86 19L63 15Q56 13 47 18L29 31Q25 37 33 39L48 34L41 40Q37 48 47 47L65 38L84 40Z",HONEY,2.4)
       +path("M77 13L91 16L87 44L72 41Z",SAGE,2.2)+light("M81 19L78 34M37 31L50 23",2)
       +scale(HEART,4,0,.30))
WAVE = (scale(turn(HAND,-8),7,7,.90)
        +path("M66 12Q80 14 87 27M72 5Q85 8 93 20M9 55Q11 68 22 73",width=3.7,color=SAGE)
        +light("M34 50Q42 52 46 60",2.1))
SADDLE = (path("M12 28L30 19Q46 47 74 16L86 27L80 43H18Z",WOOD,2.6)
          +path("M27 43L20 60Q50 82 80 60L73 43Z",SAGE,2.3)
          +pair(path("M27 43L21 77M11 81L21 62L31 81Z",HONEY,2.2))
          +scale(STAR,36,40,.28))
FIRE = (path("M42 6Q75 25 68 42L79 31C114 86 51 104 24 80Q5 65 21 34L32 51Q51 31 42 6Z",CLAY,2.4)
        +path("M54 36Q70 58 62 65L73 56Q74 89 46 85Q21 78 34 58L41 66Z",HONEY,1.6)
        +scale(STAR,39,53,.28))
SEED = (path("M11 81Q18 59 35 66Q50 50 64 66Q83 62 89 81Z",WOOD,2)
        +path("M50 66Q47 41 62 24",width=3,color=SAGE)+scale(LEAF,43,1,.51)
        +'<g transform="translate(58 20) scale(-.53 .49)">'+LEAF+'</g>'+light("M24 74L33 71M48 65L58 69",2))
STEM = (path("M50 90V40",width=3.6,color=SAGE)+pair(path("M50 86Q25 85 18 60Q43 58 50 86Z",GREEN,2)
        + light("M29 69L46 82",1.6)))
BLOOM = (spoke(path("M48 51Q23 38 49 10Q76 31 52 51Z",CLAY,2),5)+circle(50,50,11,GOLD,2.2))
REED = path("M43 87Q49 66 43 26M52 87Q55 40 73 25M40 86Q31 45 18 40",width=3,color=SAGE)
FROND = path("M50 92Q55 48 31 8",width=3,color=SAGE)
for i in range(4):
    FROND += scale(path("M36 27Q18 30 7 10Q30 8 36 27Z M36 27Q33 4 55 4Q53 22 36 27Z", GREEN,2),i*3,5+i*16,1)
ICONS = {
    "life_write": scale(path("M9 14H75V85H9Z",CLOUD,2.4)+path("M18 31H55M18 47H40M18 63H32",width=3,color=SAGE),0,1,1)+scale(PEN,22,14,.79),
    "life_suggest": (path("M18 30L53 14L81 30V70L49 87L18 70Z",HONEY,2.5)+circle(35,42,6,SAGE)+circle(49,55,6,SAGE)+circle(62,68,6,SAGE)+scale(STAR,58,0,.43)),
    "life_name": path("M9 28L31 13H90V80L32 83L9 66Z",HONEY,2.2)+circle(22,47,6,CLOUD)+scale(PAW,31,23,.51),
    "life_pet": PAT, "life_greet": WAVE,
    "life_follow": scale(turn(PAW,-13),0,39,.63)+scale(turn(PAW,14),42,0,.57),
    "life_stay": scale(PAW,0,0,.8)+circle(72,69,21,SAGE)+path("M66 59V79M78 59V79",width=5),
    "life_home": scale(HOUSE,1,-1,.86)+scale(PAW,46,41,.56),
    "life_settle": scale(HOUSE,0,5,.86)+scale(HEART,41,37,.60),
    "life_store": scale(PAW,3,-2,.94)+path("M10 47Q50 65 90 47L82 83Q50 92 18 83Z",SAGE,2.4)+scale(STAR,36,55,.28),
    "life_ride": SADDLE, "life_dismount": scale(SADDLE,-3,-1,.79)+scale(turn(NEXT,90),37,25,.72),
    "life_form": scale(PAW,0,7,.87)+scale(STAR,49,0,.53)+scale(STAR,68,47,.26),
    "life_normal": scale(PAW,3,20,.78)+scale(BASE["undo"],22,-4,.69),
    "life_ice": scale(DROP,2,12,.81)+scale(FIELD["cold"],28,1,.73),
    "life_fire": FIRE, "life_breed": scale(HEART,20,0,.60)+scale(PAW,1,34,.64)+scale(PAW,53,48,.45),
    "life_plant": SEED, "life_starbloom": STEM+scale(turn(STAR,28),9,-3,.77)+circle(48,35,7,CLOUD),
    "life_meadow": STEM+scale(BLOOM,0,21,.52)+scale(BLOOM,33,-1,.66),
    "life_fern": FROND+scale(turn(FROND,47),39,27,.54),
    "life_plume": STEM+path("M50 64Q24 55 41 12L48 19L54 6Q72 29 62 35L70 33Q65 55 50 64Z",HONEY,2.2)
                  +path("M51 62L52 20M52 41L43 29M52 51L63 42",width=2,color=WOOD),
    "life_reed": REED+path("M36 14Q41 4 46 13L50 41L39 43Z M71 13Q82 6 83 19L69 44L60 40Z M8 32Q9 21 19 27L33 51L23 56Z",WOOD,2.1)
                 +pair(path("M47 87Q21 80 13 63Q40 64 47 87Z", GREEN)),
    "life_uproot": scale(SEED,0,-1,.81)+scale(turn(NEXT,-90),40,14,.64)+path("M9 84L30 80L71 87",width=3,color=WOOD),
    "life_offline": scale(WATCH,0,0,.88)+scale(LEAF,40,42,.59),
}
for i in range(4):
    ICONS[f"life_fish_{i}"] = fish(i)


def face(color, ears="", muzzle="", mask=""):
    return (pair(ears) + path("M50 23C3 21 2 86 50 86C98 86 97 21 50 23Z",color,2.4) + mask
            + pair(circle(31,54,4,INK,1)+circle(30,53,1.3,CLOUD,0)) + muzzle)


NOSE = path("M44 65Q50 62 56 65L50 71Z M50 71V75", INK,2)
ICONS.update({
    "life_sheep": face(WOOD,path("M28 36Q9 23 6 43Q18 56 28 45Z",WOOD),NOSE,
        path("M16 48Q-1 31 21 27Q17 8 38 16Q50 1 61 16Q83 8 79 27Q101 31 84 48Q68 51 64 40Q52 53 36 40Q31 51 16 48Z",CLOUD,2.3)),
    "life_deer": face(WOOD,path("M35 37Q12 28 19 10M24 24L10 21M28 28L30 10",width=5,color=WOOD)+path("M23 46Q6 47 6 32L25 35Z",HONEY),NOSE,
                      pair(circle(37,39,3,CLOUD,0)+circle(42,32,2,CLOUD,0))),
    "life_crane": (path("M12 39L50 30C58 9 84 14 84 37Q82 54 68 58L77 86H54Q44 61 60 45Z",CLOUD,2.3)
                   +path("M8 39L55 30V42Z",GOLD)+path("M53 27Q56 13 75 19L72 26Z",CLAY)
                   +circle(64,33,4,SAGE)+path("M80 38Q70 60 67 51L71 81",width=4,color=SAGE)),
    "life_penguin": (pair(path("M28 46Q8 51 5 74Q24 74 35 61Z",INK))
                     + path("M50 10C12 9 6 88 50 89C94 88 88 9 50 10Z",INK,2)
                     + path("M50 38C28 9 10 86 50 86C90 86 72 9 50 38Z",CLOUD,0)
                     + pair(path("M30 47Q35 40 41 47",width=3.5)
                            + path("M37 78Q18 81 26 91L45 87Z",GOLD))
                     + path("M41 51L50 47L59 51L50 58Z",GOLD)),
    "life_bear": face(WOOD,circle(23,27,15,WOOD)+circle(23,27,9,HONEY),circle(50,68,15,CLOUD)+NOSE),
    "life_fox": face(CLAY,path("M16 45L11 9L42 26Z",WOOD,2.3)+path("M21 35L17 17L34 28Z",HONEY),
                     NOSE,pair(path("M50 83Q22 84 15 58Q34 58 50 72Z",CLOUD,1.1))),
    "life_beetle": (pair(path("M43 28L24 9M26 48L8 36M26 62L7 66M30 74L18 86",width=3))
                    +circle(50,31,18,SAGE)+path("M50 34C7 32 19 94 50 89C81 94 93 32 50 34Z M50 35V88",GREEN,2.3)
                    +pair(circle(37,55,6,HONEY)+light("M26 56L32 44"))),
})
