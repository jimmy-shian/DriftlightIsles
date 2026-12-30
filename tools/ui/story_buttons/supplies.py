"""建造盤的原料、加工與藍圖。依 BuildRaw 和 OreNodes 的材質配色，輪廓也各自不同。"""
from journal import path, circle, light, wash, scale, pair, turn, STAR, LEAF, WOOD, SAGE, GREEN, GOLD, CLOUD, HONEY, BLUE, PALE, BARK, CLAY, LILAC, SHALE
from field import STONE, WOODCUT


def earth(sand):
    fill, top, low = (HONEY, HONEY, WOOD) if sand else (WOOD, SAGE, BARK)
    turf = "M9 42Q10 32 21 32Q57 11 81 32Q91 33 91 46Q57 32 9 49Z" if sand else "M9 45L13 28L35 31L44 25L63 28L77 24L91 30V49L73 42L67 50L45 42L27 48Z"
    return (path("M9 44L19 32H83L91 46V74Q89 82 79 82H17Q9 81 9 74Z",fill,2.5)
            + wash("M11 73L38 69L72 74L89 62V75Q88 80 77 80H19Z",low)
            + path(turf,top,2) + light("M19 37L31 38M46 33L61 34",2)
            + (circle(30,65,3,HONEY,1)+path("M34 51Q49 44 65 58M17 74Q27 67 40 75",width=2,color=HONEY)
               if sand else scale(LEAF,32,0,.38)+circle(42,55,4,WOOD)))


def gem(edge, top, side, face):
    return (path(edge,face,2.4) + path(top,CLOUD,1.6) + path(side,BARK if face==LILAC else SAGE,1.7)
            + light("M28 52L32 64M46 39L47 71",2.4) + scale(STAR,66,6,.27))


def ore(vein, metal):
    return (STONE + path(vein,metal,2) + light("M37 48L49 39M63 65L69 60",2)
            + path("M15 73L20 67L27 69L26 76H15Z",metal,1.6))


BRICK = (path("M12 22H88V78H12Z M12 50H88 M36 22V50 M66 50V78", SHALE,2.6)
         + path("M16 26H32M41 26H83M16 54H61M70 54H83",width=3,color=CLOUD)
         + path("M16 45H31M43 44H67M29 73H61M70 72H83",width=3,color=BARK))
PLANK = (path("M9 22H91V78H9Z M9 50H91", WOOD,2.6) + light("M13 26H87M13 54H87")
         + wash("M10 39Q40 40 89 26V47H10Z M11 66Q40 78 89 59V77H11Z",BARK))
THATCH = (path("M13 32L20 27L19 18L30 21L36 12L46 17L50 9L60 19L69 12L75 24L84 21L80 34L63 56L77 84L55 81L49 88L33 81L21 84L36 56Z",GOLD,2.2)
          + path("M30 26L44 56L35 76M45 22L51 55L50 80M67 23L57 57L65 75",width=2.5,color=CLOUD)
          + path("M31 47H69V61H31Z",SAGE) + circle(50,54,5,HONEY))
PLAN = (path("M14 19H86Q79 42 85 77H15Q20 49 14 19Z",SAGE,2.5)
        +wash("M20 25H79L53 50L22 64Z",SAGE)
        +path("M12 13Q5 18 12 26H85Q94 18 85 13Z M14 74Q6 81 14 88H87Q94 81 87 74Z",HONEY,2.2)
        +path("M17 14Q11 20 17 25M81 75Q87 81 81 87",width=2,color=WOOD)
        +light("M22 17H80M18 78H76",2)
        +path("M26 51L51 32L74 51M32 48V66H68V47M44 66V53H55V66",width=3)
        +path("M61 40V34H67V45",width=2.2))
SEALED = (turn(path("M29 12Q48 5 66 12V86Q50 95 29 86Z",SAGE,2.4)
               +wash("M33 15L48 12V86L32 84Z",BLUE)
               +path("M28 11Q48 4 67 11V19Q49 13 28 19Z M28 81Q50 87 67 81V89Q50 95 28 89Z",HONEY,2.1)
               +light("M36 22V74M59 24V70",2)
               +path("M28 43H68V55H28Z",CLAY,2.2),36)
          +path("M47 56L42 84L54 77L61 86L64 59L73 81L78 71L90 74L71 48Z",CLAY,2.2)
          +circle(59,50,19,GOLD,2.2)+circle(59,50,15,HONEY,1.3)
          +path("M49 50L57 57L69 42",width=4.9,color=SAGE))
JOIN = path("M10 33H42V70H10Z",WOOD,2.3)+path("M58 33H90V70H58Z",GREEN,2.3)
ARROWS = pair(path("M10 21L42 21M29 10L43 21L30 30",width=3.9))
ICONS = {
    "raw_soil": earth(False), "raw_sand": earth(True),
    "raw_stone": STONE + path("M15 42L29 24L49 20L56 27L39 28L33 39L18 39Z",GREEN),
    "raw_wood": (path("M26 25L84 23Q97 49 83 77H25Z",WOOD,2.4)+light("M43 32L78 30M50 49H74M39 69L73 68",2.1)
                 + path("M47 42L82 38M50 57L83 60",width=2.3)+scale(WOODCUT,-1,17,.66)),
    "raw_quartz": gem("M17 69L23 31L44 9L69 25L78 66L52 90Z","M24 31L44 10L68 25L43 39Z","M68 26L78 65L59 73L55 34Z",CLOUD),
    "raw_amethyst": gem("M13 50L20 30L33 39L44 7L62 35L76 27L86 56L52 91L26 77Z","M33 39L44 8L62 35L45 43Z","M58 38L76 28L82 51L55 81Z",LILAC),
    "raw_copper_ore": ore("M24 48L45 30L57 39L43 57L31 58Z M51 65L67 49L78 63L58 75Z",CLAY),
    "raw_iron_ore": ore("M20 50L40 32L63 36L72 57L53 71L36 60L50 53L48 45L31 56Z",BARK),
    "raw_jade": (path("M14 48L27 24L59 11L84 35L87 57L60 83L27 78Z",SAGE,2.4)
                 + path("M27 42L56 20L75 37L61 68L36 68Z",PALE) + light("M34 45L56 27L65 34M39 62L50 39",3)),
    "raw_ore_chip": (path("M8 73L23 44L38 55L40 80Z M35 40L47 13L72 21L61 48Z M52 72L77 41L93 64L83 83H62Z",GOLD,2.3)
                     + light("M16 70L24 52M43 36L50 21L62 24M62 69L76 52",2.6)),
    "flight_stone": (pair(path("M39 42Q22 44 6 23Q3 49 17 51L9 52Q17 67 36 64Z",CLOUD,2.1)
                           + path("M12 40L29 52M19 56L31 59",width=2,color=GOLD))
                     + path("M50 10L75 47L50 87L25 47Z",BLUE,2.2)
                     + wash("M50 17L72 47L50 82Z",SAGE)+scale(STAR,31,28,.38)),
    "plank": PLANK, "brick": BRICK, "thatch": THATCH,
    "convert": scale(PLANK,0,0,.62) + scale(BRICK,38,42,.62)
               + path("M66 19Q88 22 82 48L71 35H77Q78 29 66 26Z M35 82Q10 79 17 48L28 64H22Q21 72 35 74Z",SAGE),
    "glue": JOIN + ARROWS + scale(STAR,28,33,.44),
    "split": JOIN + pair(path("M40 21L8 21M22 10L8 21L21 30",width=3.9)) + path("M53 9L45 40H54L46 64",width=4,color=SAGE),
    "blueprint": PLAN, "blueprint_save": SEALED,
    "stack": scale(BRICK,4,30,.92) + scale(PLANK,19,2,.62),
    "cost": scale(THATCH,0,2,.85) + scale(PLANK,35,40,.63),
}
