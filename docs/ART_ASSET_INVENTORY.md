# 《浮光群島》Driftlight Isles 完整美術資產總清冊（Master Art Asset Inventory）

> 版本：v1.0（純 2D 概念與設計規範階段）  
> 盤點來源：GDD v2.4（`CH00～CH15` 與 Q1～Q451）、已核准決策 `D-001～D-027`、程式碼 11 大分類實作與全倉 217 份 GLB／14 份 `manifest.json`。  
> 拆分原則：依實際遊戲物件與物理功能獨立建檔，茶具與魚缸、石燈與風鈴、斗篷與展開滑翔翼、竹笛與石托座、石磬與木槌、古碑底座／原件／補本／封蓋皆各自拆分為獨立資產。

## 資產設計與 3D 製作狀態圖例
- **2D 設計狀態**：
  - `已核准原型（凍結）`：已有創作者核准定版圖（旅人三套原畫或主島概念圖）。
  - `代表圖已產出（待核准）`：本輪六大類代表圖已繪製並入庫，待創作者風格核准。
  - `待繪製（全量階段）`：已納入清冊並規劃視圖，於風格核准後分批繪製。
  - `僅 2D UI 圖示（無獨立 3D）`：不可於場景獨立擺放之料理、種子袋、原料素材或純介面視覺。
- **後續 3D 製作狀態**：
  - `官方已鎖定（凍結）`：`player_traveler/` 三套 R8 官方旅人，嚴禁無授權修改。
  - `既有 W9 暫留（待對圖）`：本輪 W9 已產製並暫時保留之生物 GLB，待全案 2D 概念圖核准後統籌比對。
  - `既有舊版 GLB（待與 2D 核對）`：目前執行期已載入之 `unified_kit` / `lookdev_v2` / `world_v2` / `stylized_kit` 模型，進入 3D 階段時依核准 2D 逐項校對。
  - `待新建 3D`：GDD／D-018／D-011 核准或程式碼中僅以程式幾何存在、尚無專屬 GLB 之物件。
  - `規格指定程序化 Mesh`：依 `ASSET_PIPELINE_SPEC.md` 採執行期動態切割或流體求解網格。

---

## 第一類：生態生物、精靈、魚類與鳥類（Creatures, Spirits, Fish & Birds）

| Asset ID | 資產名稱 | 所屬類別與功能 | 對應 GDD 規格 | 概念圖檔案位置 | 設計狀態 | 需要的視圖及造型變體 | 後續 3D 製作狀態 |
|---|---|---|---|---|---|---|---|
| `CREA-01` | 雲坡綿羊 (`meadow_sheep`) | 陸行食草生態動物；可命名為長期夥伴，溫和互動無戰鬥 | `00_VISION §4.1`、`07_ECOLOGY §3` (Q261)、`08_COMPANIONS` (Q284)、`12_ART_AUDIO §6` | `assets/art_bible_concepts/01_creatures/sheet_01_creatures_pilot_3x3.png` (`singles/CREA-01_meadow_sheep.png`) | 已依回饋修正（光點眼） | 3×3 正交（正／側／背）；已補齊溫柔發光圓點眼＋腮紅、圍巾銅鈴；無嘴縫／無瞳孔 | 已完成 V10 3D 重建 (`LOD0/LOD1` 1024px Cycles AO) |
| `CREA-02` | 光影林鹿 (`glow_deer`) | 森林／草坡優雅食草動物；可命名夥伴，夜間鹿角微光 | `D-011`、`SCENE_STYLE_ELEMENT_CONTRACT §4`、`07_ECOLOGY §3` | `assets/art_bible_concepts/01_creatures/sheet_02_creatures_land_3x3.png` (`singles/CREA-02_glow_deer.png`) | 已產出三視圖（完成對圖） | 3×3 正交（正／側／背）；發光圓點眼、青金發光鹿角、星點背斑與正背對位 | 已完成 V10 3D 重建 (`LOD0/LOD1` 1024px Cycles AO) |
| `CREA-03` | 暖焰靈狐 (`ember_fox`) | 零營養級自然火系精靈；可施展「暖焰燎草」引發安全燃燒 | `08_COMPANIONS §1/§6.3` (Q284B, Q304)、`12_ART_AUDIO §4` (Q383C)、`D-018` | `assets/art_bible_concepts/01_creatures/sheet_01_creatures_pilot_3x3.png` (`singles/CREA-03_ember_fox.png`) | 已核准方向（正背已修正） | 3×3 正交（正／側／背）；發光小圓點眼、膨鬆暖焰尾尖漸層；真 180° 背視圖 | 已完成 V10 3D 重建 (`LOD0/LOD1` 1024px Cycles AO) |
| `CREA-04` | 輕羽夜梟 (`cloud_owl`) | 飛行林鳥（第 2 級低衝突非血腥捕食者）；可命名夥伴 | `02_GAMEPLAY §5.3` (Q169)、`07_ECOLOGY §3` (Q270)、`D-027` | `assets/art_bible_concepts/01_creatures/sheet_02_creatures_land_3x3.png` (`singles/CREA-04_cloud_owl.png`) | 已產出三視圖（完成對圖） | 3×3 正交（正／側／背）；平靜棲息低多邊羽簇、心形柔盤臉、發光點眼 | 已完成 V10 3D 重建 (`LOD0/LOD1` 1024px Cycles AO) |
| `CREA-05` | 浮光雲鶴 (`sky_crane`) | 高空／水岸優雅大水鳥；可命名並於高空解鎖 `CREA-07` | `02_GAMEPLAY §5.3/§6.1` (Q167, Q169)、`07_ECOLOGY §3` (Q261)、`08_COMPANIONS §5` (Q288) | `assets/art_bible_concepts/01_creatures/sheet_02_creatures_land_3x3.png` (`singles/CREA-05_sky_crane.png`) | 已產出三視圖（完成對圖） | 3×3 正交（正／側／背）；優雅 S 頸站姿、青霧翼梢、金頂飾與發光點眼 | 已完成 V10 3D 重建 (`LOD0/LOD1` 1024px Cycles AO) |
| `CREA-06` | 寒霜精靈 (`frost_wisp`) | 零營養級原生冰系精靈；可真實凍結合法活水與維持冰屋 | `00_VISION §4.1`、`08_COMPANIONS §1/§6.2` (Q284B, Q290, Q297, Q304)、`D-011` | `assets/art_bible_concepts/01_creatures/sheet_01_creatures_pilot_3x3.png` (`singles/CREA-06_frost_wisp.png`) | 已核准代表圖 | 3×3 正交（正／側／背）；承接旅人圓潤精靈比例、冰晶光環與多層扇擺 | 已完成 V10 3D 重建 (`LOD0/LOD1` 1024px Cycles AO) |
| `CREA-07` | 乘風大鳥 (`sky_mount`) | `CREA-05` 於高空解鎖之可騎乘巨型飛行靈翼坐騎（含座點） | `02_GAMEPLAY §6.1` (Q158, Q167)、`07_ECOLOGY §7.2` (Q274)、`08_COMPANIONS §5` (Q288, Q295, Q303) | `assets/art_bible_concepts/01_creatures/sheet_03_creatures_air_water_3x3.png` (`singles/CREA-07_sky_mount.png`) | 已產出三視圖（完成對圖） | 3×3 正交（正／側／背）；展示自然羽毛微凹背墊區（禁馬鞍韁繩） | 已完成 V10 3D 重建 (`LOD0/LOD1` 1024px Cycles AO) |
| `CREA-08` | 映天錦魚·野外 (`pond_koi`) | 淡水生態魚；可放生、收魚袋、放養魚缸或高空演化為 `CREA-09` | `02_GAMEPLAY §5～§7` (Q158～164)、`07_ECOLOGY §4` (Q265, Q272)、`D-021` | `assets/art_bible_concepts/01_creatures/sheet_03_creatures_air_water_3x3.png` (`singles/CREA-08_pond_koi.png`) | 已產出三視圖（完成對圖） | 3×3 正交（正／側／背）；圓潤繪本錦魚、發光小圓點眼與流蘇雙尾 | 已完成 V10 3D 重建 (`LOD0/LOD1` 1024px Cycles AO) |
| `CREA-09` | 有翼魚形態 (`winged_fish`) | 映天錦魚於天空解鎖之空中陪伴奇幻形態（不可騎乘） | `02_GAMEPLAY §6.1` (Q166, Q174)、`07_ECOLOGY §7.2` (Q274)、`08_COMPANIONS §5～§6` (Q288B, Q289, Q296) | `assets/art_bible_concepts/01_creatures/sheet_03_creatures_air_water_3x3.png` (`singles/CREA-09_winged_fish.png`) | 已產出三視圖（完成對圖） | 3×3 正交（正／側／背）；流線水空體態與柔亮翅鰭展開比例 | 已完成 V10 3D 重建 (`LOD0/LOD1` 1024px Cycles AO) |
| `CREA-10` | 魚類冰雪形態 (`frost_fish_form`) | 命名魚類於雪地解鎖之可自由切換冰雪演化形態 | `02_GAMEPLAY §6.1～§6.2` (Q174, Q175)、`08_COMPANIONS §6.2` (Q289, Q297) | `assets/art_bible_concepts/01_creatures/sheet_04_creatures_cold_micro_3x3.png` (`singles/CREA-10_frost_fish_form.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；半霧冰晶鰭緣、冰星額紋與霜雪配色 | 待新建 3D |
| `CREA-11` | 天空遠景盤旋飛鳥 (`sky_bird_flock`) | 天幕雲海高空盤旋之極簡白鳥群剪影 | `01_WORLD §7.1`、`12_ART_AUDIO §6` (Q384)、`D-015` | `assets/art_bible_concepts/01_creatures/sheet_04_creatures_cold_micro_3x3.png` (`singles/CREA-11_sky_bird_flock.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；純白金邊飛翼與發光點眼 | 既有舊版 GLB（待與 2D 核對） |
| `CREA-12` | 苔光甲蟲／水生微蟲 (`moss_beetle`) | 食物鏈第 3 級分解者與池塘微生態群落 | `07_ECOLOGY §3～§4` (Q265B, Q270B, Q272B, Q277A) | `assets/art_bible_concepts/01_creatures/sheet_04_creatures_cold_micro_3x3.png` (`singles/CREA-12_moss_beetle.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；鵝卵石般圓潤青苔殼＋3 枚琥珀微光點 | 待新建 3D（目前僅規則層） |
| `CREA-13` | 寒地原生企鵝 (`cold_penguin`) | 寒地島原生非戰鬥海岸／冰雪野生動物（D-018 核准物種） | `D-018` (`Driftlight_Isles_World_Story_Review_v0.2 §1.2`) | `assets/art_bible_concepts/01_creatures/sheet_05_creatures_d018_3x3.png` (`singles/CREA-13_cold_penguin.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；圓潤霧藍灰羽背、暖點眼與零寫實羽細節 | 待新建 3D |
| `CREA-14` | 寒地原生雪熊 (`cold_bear`) | 寒地島原生大型溫馴野生動物（D-018 核准物種，非戰鬥） | `D-018` (`Driftlight_Isles_World_Story_Review_v0.2 §1.2`) | `assets/art_bible_concepts/01_creatures/sheet_05_creatures_d018_3x3.png` (`singles/CREA-14_cold_bear.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；憨厚低多邊形雲白雪熊＋發光點眼靜氣質 | 待新建 3D |
| `CREA-15` | 寒地白霜狐 (`cold_arctic_fox`) | 寒地島原生自然白狐（區別於精靈暖焰靈狐，D-018 核准） | `D-018` (`Driftlight_Isles_World_Story_Review_v0.2 §1.2`) | `assets/art_bible_concepts/01_creatures/sheet_05_creatures_d018_3x3.png` (`singles/CREA-15_cold_arctic_fox.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；雪白絨球尾＋淡冰灰耳尖＋清青點眼（不帶火紋） | 待新建 3D（可延伸 `CREA-03`） |
| `CREA-16` | 發光長耳小精靈 (`luminous_longear_spirit`) | D-011 視覺方向核准之森林／草地發光長耳生靈 | `D-011`、`SCENE_STYLE_ELEMENT_CONTRACT §4`、`08_COMPANIONS §1` (Q284B) | `assets/art_bible_concepts/01_creatures/sheet_06_creatures_spirits_3x3.png` (`singles/CREA-16_luminous_longear_spirit.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；不透明暖微光垂耳精靈＋鼠尾草葉披肩（禁止透明重疊外殼） | 待新建 3D |
| `CREA-17` | 漫天光蝶群 (`luminous_butterfly_flock`) | D-011 視覺方向核准之草花與夜間發光蝶群點綴 | `D-011`、`SCENE_STYLE_ELEMENT_CONTRACT §4`、`01_WORLD §7.1` | `assets/art_bible_concepts/01_creatures/sheet_06_creatures_spirits_3x3.png` (`singles/CREA-17_luminous_butterfly_flock.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；柔金漸層水青粉紫蝶翼與暖金點眼 | 待新建 3D |
| `FISH-01` | 魚缸觀賞魚：映天錦魚 (`fish.pond_koi`) | 釣魚取得與觀賞魚缸專用紅白錦魚（魚缸尺度 0.21 m） | `02_GAMEPLAY §5.3/§7` (Q159～164, Q170)、`D-021` | `assets/art_bible_concepts/01_creatures/sheet_07_fish_aquarium_3x3.png` (`singles/FISH-01_pond_koi.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；圓胖小型展示比例、三色花斑與發光點眼 | 既有舊版 GLB（待與 2D 核對） |
| `FISH-02` | 魚缸觀賞魚：翠溪銀魚 (`fish.brook_dace`) | 森林溪流釣獲與魚缸繁殖小魚（翡翠銀青） | `02_GAMEPLAY §5.3/§7`、`D-021` | `assets/art_bible_concepts/01_creatures/sheet_07_fish_aquarium_3x3.png` (`singles/FISH-02_brook_dace.png`) | 已依回饋修正（正視柔平嘴紋） | 3×3 正交（正／側／背）；正視下嘴弧已修平更柔順 | 既有舊版 GLB（待與 2D 核對） |
| `FISH-03` | 魚缸觀賞魚：雲潭星鰭 (`fish.cloud_fin`) | 天空／高空水域釣獲與魚缸專用雙紗尾觀賞魚 | `02_GAMEPLAY §5.3/§7`、`D-021`、`D-027` | `assets/art_bible_concepts/01_creatures/sheet_07_fish_aquarium_3x3.png` (`singles/FISH-03_cloud_fin.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；展示雙分叉柔光飄逸尾鰭與點眼 | 既有舊版 GLB（待與 2D 核對） |
| `FISH-04` | 魚缸觀賞魚：霜潭冷鱗 (`fish.frost_minnow`) | 寒地融池釣獲與魚缸專用冰藍小魚 | `02_GAMEPLAY §5.3/§7`、`D-021` | `assets/art_bible_concepts/01_creatures/sheet_06_creatures_spirits_3x3.png` (`singles/FISH-04_frost_minnow.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；冰藍雪花尾鰭與淡青點眼 | 既有舊版 GLB（待與 2D 核對） |

---

## 第二類：植物、樹木、作物、地被與採集自然節點（Flora, Trees & Harvestable Nodes）

| Asset ID | 資產名稱 | 所屬類別與功能 | 對應 GDD 規格 | 概念圖檔案位置 | 設計狀態 | 需要的視圖及造型變體 | 後續 3D 製作狀態 |
|---|---|---|---|---|---|---|---|
| `FLORA-01` | 星露白花 (`plant.starlight_blossom`) | 可栽種開花植物；採收花瓣與晨露、成熟夜光 | `00_VISION §5.2`、`07_ECOLOGY §5` (Q264)、`D-011` | `assets/art_bible_concepts/02_flora/sheet_01_flora_pilot_3x3.png` (`singles/FLORA-01_starlight_blossom.png`) | 代表圖已產出（待核准） | 3×3 正交（正／側／背）主展示成熟花叢 (`s3`)＋附 `s0～s2` 成長比例演變規範 | 既有舊版 GLB（待與 2D 核對） |
| `FLORA-02` | 青苔蕨叢 (`plant.moss_fern`) | 可栽種陰濕地被植物；採收香草與野果 | `07_ECOLOGY §5` (Q264, Q273)、`SCENE_STYLE_ELEMENT_CONTRACT §4` | `assets/art_bible_concepts/02_flora/sheet_02_flora_grow_a_3x3.png` (`singles/FLORA-02_moss_fern.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）成熟株 `s3` | 既有舊版 GLB（待與 2D 核對） |
| `FLORA-03` | 金穗麥草 (`plant.golden_wheat`) | 可栽種穀物農作；採收金穗小麥 | `02_GAMEPLAY §4` (Q154, Q172)、`06_BUILDING_HOME §7` (Q242) | `assets/art_bible_concepts/02_flora/sheet_02_flora_grow_a_3x3.png` (`singles/FLORA-03_golden_wheat.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）成熟株 `s3` 金黃麥穗 | 既有舊版 GLB（待與 2D 核對） |
| `FLORA-04` | 水岸蘆葦 (`plant.shore_reed`) | 可栽種水岸植物；採收荷露與晨露 | `07_ECOLOGY §4～§5` (Q265, Q272)、`D-017` | `assets/art_bible_concepts/02_flora/sheet_02_flora_grow_a_3x3.png` (`singles/FLORA-04_shore_reed.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）成熟株 `s3` | 既有舊版 GLB（待與 2D 核對） |
| `FLORA-05` | 雲羽金草 (`plant.cloud_feather_grass`) | 可栽種高空羽草；採收雲羽花蜜、成熟夜光 | `07_ECOLOGY §5` (Q264)、`13_WORLD_CONTENT_LORE §3.2` (Q405C) | `assets/art_bible_concepts/02_flora/sheet_03_flora_grow_b_3x3.png` (`singles/FLORA-05_cloud_feather_grass.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）成熟株 `s3` 羽尖金光 | 既有舊版 GLB（待與 2D 核對） |
| `FLORA-06` | 霜葉耐寒草 (`plant.frost_leaf_herb`) | 可栽種寒地耐霜草本；採收霜葉薄荷、成熟夜光 | `07_ECOLOGY §2.1/§5` (Q264, Q269)、`13_WORLD_CONTENT_LORE §3.2` (Q405D) | `assets/art_bible_concepts/02_flora/sheet_03_flora_grow_b_3x3.png` (`singles/FLORA-06_frost_leaf_herb.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）低矮蓮座葉冠 `s3` | 既有舊版 GLB（待與 2D 核對） |
| `FLORA-07` | 微風小樹苗 (`plant.breeze_sapling`) | 可栽種小果木；成熟成樹結野果 | `06_BUILDING_HOME §7` (Q242)、`07_ECOLOGY §5` (Q264) | `assets/art_bible_concepts/02_flora/sheet_03_flora_grow_b_3x3.png` (`singles/FLORA-07_breeze_sapling.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）成熟幼果樹 `s3` | 既有舊版 GLB（待與 2D 核對） |
| `TREE-01` | 森林焦點巨樹 (`focal_ancient_tree`) | 森林島地標「樹不樹很神」唯一宏偉古樹（可做樹屋依附主體） | `D-017` (`樹不樹很神`)、`D-011`、`07_ECOLOGY §5` (Q280) | `assets/art_bible_concepts/02_flora/sheet_04_trees_3x3.png` (`singles/TREE-01_focal_ancient_tree.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；巨根盤岩、柔和分層雲朵巨冠（禁樹神廟宇） | 待獨立拆分（目前內嵌 `forest_near`） |
| `TREE-02` | 草坡雲朵闊葉樹 (`tree_meadow_mature`) | 主島與森林標準平滑雲朵樹冠闊葉樹（對應 `07_home_island_concept.png`） | `D-011`、`D-015`、`SCENE_STYLE_ELEMENT_CONTRACT §4` | `assets/art_bible_concepts/02_flora/sheet_01_flora_pilot_3x3.png` (`singles/TREE-02_meadow_broadleaf_tree.png`) | 代表圖已產出（待核准） | 3×3 正交（正／側／背）；單直＋微傾 (`TREE-03`) 主幹變體 | 既有舊版 GLB（待與 2D 核對） |
| `TREE-03` | 傾身微風闊葉樹 (`tree_meadow_leaning`) | 主島池畔與丘陵邊緣微彎枝幹闊葉樹變體 | `SCENE_STYLE_ELEMENT_CONTRACT §4`、`D-027` | `assets/art_bible_concepts/02_flora/sheet_04_trees_3x3.png` (`singles/TREE-03_meadow_leaning.png`) | 已產出並併入 `sheet_04`（待審） | 3×3 正交（正／側／背）；斜伸枝態對齊 | 既有舊版 GLB（待與 2D 核對） |
| `TREE-04` | 圓潤疊層山坡松樹 (`tree_meadow_pine`) | 主島山坡與高地針葉樹（對齊 `07_home_island_concept.png` 圓角錐層） | `D-015`、`07_home_island_concept.png` | `assets/art_bible_concepts/02_flora/sheet_04_trees_3x3.png` (`singles/TREE-04_meadow_pine.png`) | 已產出並併入 `sheet_04`（待審） | 3×3 正交（正／側／背）；4 層柔和圓角錐冠（禁銳角刺片） | 既有 `lookdev_v2` / `style_probe_v2` |
| `TREE-05` | 主島聖壇粉櫻花樹 (`tree_home_sakura`) | 主島「靜水映天」北岸石室旁柔和粉櫻花樹（對齊 `07_home_island_concept.png`） | `D-015`、`07_home_island_concept.png` | `assets/art_bible_concepts/02_flora/sheet_05_wild_foliage_3x3.png` (`singles/TREE-05_home_sakura.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；柔雲層瓣粉冠配微曲暖褐幹 | 既有內嵌 `lookdev_v2_sanctuary`（待獨立） |
| `FLORA-08` | 環境草簇與草坡野花叢 (`meadow_grass_flowers`) | 五島廣域草海與四色野花地被變體（含主島／森林／水域／天空） | `D-015`、`SKY_SCALE_LOOKDEV_SPEC §3.1` | `assets/art_bible_concepts/02_flora/sheet_05_wild_foliage_3x3.png` (`singles/FLORA-08_meadow_grass_flowers.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；低模草葉叢＋五瓣白／淡紫／金花束變體 | 規格指定程序化 Mesh (`meadow.gd`) |
| `FLORA-09` | 水生睡蓮、水草與夜間光菇 (`aquatic_lily_glow_shroom`) | 池塘／魚缸水生指標植被＋陰暗／夜間微光菇與附壁青苔（Q273） | `01_WORLD §7.1`、`07_ECOLOGY §4～§5` (Q265, Q272, Q273) | `assets/art_bible_concepts/02_flora/sheet_05_wild_foliage_3x3.png` (`singles/FLORA-09_aquatic_lily_glow_shroom.png`) | 已產出待微修側視 | 3×3 正交（正／側／背）；額度恢復後補真實 90° 側視角 | 待新建 3D |
| `HARV-01` | 天然覆苔巨石採石點 (`harvest_boulder`) | 世界可採集岩石節點（產大／小石塊；4→0 充能縮放再生） | `05_MATERIALS §2～§3` (Q206, Q230)、`01_WORLD §5.2` (Q43) | `assets/art_bible_concepts/02_flora/sheet_06_harvest_a_3x3.png` (`singles/HARV-01_mossy_boulder.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；多面層理暖灰岩＋頂部厚苔 | 既有舊版 GLB（待與 2D 核對） |
| `HARV-02` | 可採集自然林木節點 (`harvest_tree`) | 世界可採集原木／木板／木屑資源樹（含樹苗、野果與風擺權重） | `05_MATERIALS §2` (Q206, Q207) | `assets/art_bible_concepts/02_flora/sheet_06_harvest_a_3x3.png` (`singles/HARV-02_harvest_timber_tree.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；與一般觀賞樹統一平滑雲冠 | 既有舊版 GLB（待與 2D 核對） |
| `HARV-03` | 茅草藤蔓叢節點 (`harvest_vine_thicket`) | 世界可採集屋頂與編織茅草藤（產 `thatch_vine` 與香草） | `05_MATERIALS §2` (Q206) | `assets/art_bible_concepts/02_flora/sheet_06_harvest_a_3x3.png` (`singles/HARV-03_harvest_vine_thicket.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；柔纏枝藤＋心形葉＋淡金苞 | 既有舊版 GLB（待與 2D 核對） |
| `HARV-04` | 河岸黏土層 (`harvest_clay_bank`) | 水域河岸台階赤陶黏土採集點（產 `clay_tile`） | `05_MATERIALS §2` (Q206) | `assets/art_bible_concepts/02_flora/sheet_07_harvest_b_3x3.png` (`singles/HARV-04_clay_bank.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；赭紅台階土層＋卵石鑲邊 | 既有舊版 GLB（待與 2D 核對） |
| `HARV-05` | 寒原冰岩露頭 (`harvest_ice_outcrop`) | 寒地島天然冰塊採集點（產 `natural_ice`；需與動態融冰並存） | `05_MATERIALS §2/§4` (Q206, Q209)、`D-022` | `assets/art_bible_concepts/02_flora/sheet_07_harvest_b_3x3.png` (`singles/HARV-05_ice_outcrop.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；淺冰藍鈍切冰柱＋雪丘基座 | 既有舊版 GLB（待與 2D 核對） |
| `HARV-06` | 空域浮晶簇 (`harvest_crystal_cluster`) | 天空／寒地飛行石晶採集點（產 `flight_crystal`；微光晶頂） | `05_MATERIALS §2` (Q206)、`06_BUILDING_HOME §4` (Q239, Q246) | `assets/art_bible_concepts/02_flora/sheet_01_flora_pilot_3x3.png` (`singles/HARV-06_crystal_cluster.png`) | 代表圖已產出（待核准） | 3×3 正交（正／側／背）；4 根不等高青金漸層結晶嵌於暖苔石座 | 既有舊版 GLB（待與 2D 核對） |
| `HARV-07` | 天體星輝原石脈 (`harvest_celestial_starstone`) | 日／月實體天體地表星石採集點（深藍星岩配金礦脈） | `05_MATERIALS §10` (Q206, Q214) | `assets/art_bible_concepts/02_flora/sheet_07_harvest_b_3x3.png` (`singles/HARV-07_celestial_starstone.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；白晝／星夜暖金發光 | 既有舊版 GLB（待與 2D 核對） |
| `HARV-08` | 自然竹叢節點 (`harvest_bamboo_grove`) | GDD 明確列舉竹材之獨立植物來源（呼應 `inst_wind_flute` 與 `bamboo_spout`） | `05_MATERIALS §2` (Q206 竹) | `assets/art_bible_concepts/02_flora/sheet_08_harvest_bamboo_3x3.png` (`singles/HARV-08_bamboo_grove.png`) | 已產出三視圖（待審） | 3×3 正交（正／側／背）；圓潤青竹簇＋柔和雲竹葉冠 | 待新建 3D |

---

## 第三類：旅人角色、服裝、展開滑翔翼與外觀配件（Traveler Character & Wearables）

| Asset ID | 資產名稱 | 所屬類別與功能 | 對應 GDD 規格 | 概念圖檔案位置 | 設計狀態 | 需要的視圖及造型變體 | 後續 3D 製作狀態 |
|---|---|---|---|---|---|---|---|
| `TRAV-01` | 晨光白金旅人（立姿閉翼、`dawn_light`） | 玩家預設官方光環旅人基礎服裝（含纏布頭巾、雙腳、光環與星芒） | `03_CHARACTER §1.2` (Q79, Q86)、`D-015`、`D-016`、`D-027` | `docs/Player and Storys/ChatGPT 圖像 2026年11月23日 下午02_39_02-1.png` | 已核准原型（凍結） | 已具正／側／背官方三視圖 | 官方已鎖定（凍結 `player_traveler/dawn_light.glb`） |
| `TRAV-02` | 草坡探索者旅人（立姿閉翼、`meadow_explorer`） | 官方外觀變體 2（灰綠肩披、草綠斗篷、斜背皮包；斜背包詳見 `TRAV-15`） | `03_CHARACTER §1.2` (Q79, Q86)、`D-016` | `docs/Player and Storys/ChatGPT 圖像 2026年11月23日 下午02_39_03-2.png` | 已核准原型（凍結） | 已具正／側／背官方三視圖 | 官方已鎖定（凍結 `player_traveler/meadow_explorer.glb`） |
| `TRAV-03` | 星夜旅人（立姿閉翼、`starlight_night`） | 官方外觀變體 3（深夜星月披風、雙色領巾與星光發光點綴） | `03_CHARACTER §1.2` (Q79, Q86)、`D-016` | `docs/Player and Storys/ChatGPT 圖像 2026年11月23日 下午02_39_05-3.png` | 已核准原型（凍結） | 已具正／側／背官方三視圖 | 官方已鎖定（凍結 `player_traveler/starlight_night.glb`） |
| `TRAV-04` | 晨光旅人：開翼滑翔翼展開態 (`dawn_light_glider`) | 旅人開翼飛行時維持封閉鐘形袍＋領口無袖純披肩向後展開之獨立結構設計 | `03_CHARACTER §4` (Q102～106)、`D-016`、`D-027`（R8 閉底無手純披肩） | `assets/art_bible_concepts/03_traveler/sheet_01_traveler_acc_pilot_3x3.png` (`singles/TRAV-04_dawn_light_glider.png`) | 已依回饋修正（純披肩無手） | 3×3 正交（正／側／背）；已移除手／袖洞，維持鐘形長袍＋純肩披展翼 | 既有舊版（R8 已實作於 `player_traveler`；對圖確認） |
| `TRAV-05` | 草坡探索者：開翼滑翔翼展開態 (`meadow_explorer_glider`) | 草坡探索者飛行開翼展開形態（草綠雙層斗篷展翼與金邊／內裡） | `03_CHARACTER §4`、`D-016`、`D-027` | `assets/art_bible_concepts/03_traveler/sheet_02_glider_states_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）＋ 俯視展幅裁面 | 既有舊版（對圖確認） |
| `TRAV-06` | 星夜旅人：開翼滑翔翼展開態 (`starlight_night_glider`) | 星夜旅人飛行開翼展開形態（夜空藍金星月紋雙面展翼與微光星邊） | `03_CHARACTER §4`、`D-016`、`D-027` | `assets/art_bible_concepts/03_traveler/sheet_02_glider_states_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）＋ 星夜發光區域標示 | 既有舊版（對圖確認） |
| `TRAV-07` | 旅人髮型預設組 A：後辮 (`hair:braid`) | 外觀自訂系統純視覺後方編辮（貼合不穿模） | `03_CHARACTER §1.2` (Q79, Q86)、`traveler_appearance.gd` | `assets/art_bible_concepts/03_traveler/sheet_03_hair_presets_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；依附旅人頭部相對錨點 | 既有程式簡單幾何（待升級為精緻 GLB） |
| `TRAV-08` | 旅人髮型預設組 B：頭頂雙翹毛 (`hair:crown_wisp`) | 外觀自訂系統頭頂兩束軟萌翹毛（貼合光環下方） | `03_CHARACTER §1.2` (Q79, Q86)、`traveler_appearance.gd` | `assets/art_bible_concepts/03_traveler/sheet_03_hair_presets_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背） | 既有程式簡單幾何（待升級） |
| `TRAV-09` | 旅人髮型預設組 C：短髮帽冠 (`hair:short_crop`) | 外觀自訂系統俐落深莓灰短髮（相容頭巾／露額表現） | `03_CHARACTER §1.2` (Q79, Q86)、`traveler_appearance.gd` | `assets/art_bible_concepts/03_traveler/sheet_03_hair_presets_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背） | 既有程式簡單幾何（待升級） |
| `TRAV-10` | 披風下擺滾邊三款：金／苔／暮 (`cloak:hem_gold / hem_moss / hem_dusk`) | 三套斗篷皆可混搭的純視覺下擺裝飾滾邊（星金、苔綠、暮紫） | `03_CHARACTER §1.2` (Q79, Q86)、`traveler_appearance.gd` | `assets/art_bible_concepts/03_traveler/sheet_04_trims_pins_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；展示三款邊緣繡紋對比 | 既有程式圓環（待細化紋樣） |
| `TRAV-11` | 星形髮夾 (`accessory:star_clip`) | 頭部側面金色星芒髮夾純視覺飾品 | `03_CHARACTER §1.2` (Q79, Q86)、`traveler_appearance.gd` | `assets/art_bible_concepts/03_traveler/sheet_04_trims_pins_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）獨立放大＋配戴位置 | 既有程式三角柱（待精雕 GLB） |
| `TRAV-12` | 葉形胸針 (`accessory:leaf_pin`) | 披風領口青葉形別針（不與主扣重疊） | `03_CHARACTER §1.2` (Q79, Q86)、`traveler_appearance.gd` | `assets/art_bible_concepts/03_traveler/sheet_04_trims_pins_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）獨立放大 | 既有程式方盒（待精雕 GLB） |
| `TRAV-13` | 微光腰墜 (`accessory:glow_charm`) | 繫於披風腰際散發柔和晨光的吊墜飾品 | `03_CHARACTER §1.2` (Q79, Q86)、`traveler_appearance.gd` | `assets/art_bible_concepts/03_traveler/sheet_05_hats_masks_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背） | 既有程式球體（待精雕 GLB） |
| `TRAV-14` | 背包環繞微光吊飾 (`prop_backpack_orbit_charm`) | 隨行背包 3D 外顯：身後環繞代表收納材／收藏品之星晶吊飾 | `03_CHARACTER §8.1～§8.2` (Q118～126)、`traveler_backpack_visual.gd`、`D-027` | `assets/art_bible_concepts/03_traveler/sheet_01_traveler_acc_pilot_3x3.png` (`singles/TRAV-14_backpack_orbit_charm.png`) | 代表圖已產出（待核准） | 3×3 正交（正／側／背）；展示晶核＋金色細軌道＋可染色核心區 | 既有舊版 GLB（待與 2D 核對） |
| `TRAV-15` | 旅人手工皮質小書包 (`traveler_satchel`) | 探索者側背小書包與收納取出脈衝動態背包造型（獨立於披風） | `03_CHARACTER §8.2`、`D-016`、`traveler_backpack_visual.gd` | `assets/art_bible_concepts/03_traveler/sheet_01_traveler_acc_pilot_3x3.png` (`singles/TRAV-15_traveler_satchel.png`) | 代表圖已產出（待核准） | 3×3 正交（正／側／背）；圓角暖棕軟皮書包＋古銅方扣＋微星吊牌 | 既有程式方盒（`traveler_backpack_visual.gd`，待建獨立 GLB） |
| `TRAV-16` | 原創帽子／斗笠與禮儀面具擴充組 (`hat_flower_cap / mask_dawn_ceramic`) | GDD Q79/Q86 明確列舉但未產出之帽子、面具收藏外觀（嚴守原創禁抄襲他作符號） | `03_CHARACTER §1.2` (Q79, Q86)、`D-015` | `assets/art_bible_concepts/03_traveler/sheet_05_hats_masks_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；含原創雲貝帽／花瓣編帽與極簡陶瓷光點面具 | 待新建 3D |
| `TRAV-17` | 古代「靈」記憶剪影變體 (`ancient_spirit_silhouette`) | `D-018` 正史故事繪本或短記憶中共用旅人比例、透過耳飾與陶／筆記區分文化 | `D-017`、`D-018` (`World_Story_Review_v0.2 §1.2/§4.3`) | `assets/art_bible_concepts/03_traveler/sheet_05_hats_masks_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；淡暖半透繪本記色＋素樸披巾＋手邊小物件示意（無常駐 NPC） | `PRESENTATION_ONLY`（共用旅人骨架） |

---

## 第四類：工具、樂器、流體出水道具與可拾取自然小物（Tools, Instruments, Water & World Props）

| Asset ID | 資產名稱 | 所屬類別與功能 | 對應 GDD 規格 | 概念圖檔案位置 | 設計狀態 | 需要的視圖及造型變體 | 後續 3D 製作狀態 |
|---|---|---|---|---|---|---|---|
| `TOOL-01` | 光之瑞士刀多功能杖 (`swiss_knife_tool`) | 玩家自帶全情境多功能創作手杖（選取/抓取/雕刻/採集/開洞/建造；Q449 非古文明遺物） | `05_MATERIALS §1/§4` (Q207, Q222)、`14_CIVILIZATION_CANON §2` (Q449) | `assets/art_bible_concepts/04_tools_props/sheet_01_tools_pilot_3x3.png` (`singles/TOOL-01_swiss_knife_tool.png`) | 代表圖已產出（待核准） | 3×3 正交（正／側／背）；手造溫木筆身＋銅環＋珍珠金柔光聚焦尖（禁遺蹟石雕風） | 待新建 3D（目前無手持實體） |
| `TOOL-02` | 溫木釣魚竿、浮標與水波環組 (`fishing_rod_bobber`) | 近水自動情境垂釣之釣竿、雙色浮標（等待／咬訊／高張力紅橘）與漣漪 | `02_GAMEPLAY §7.1` (Q170, Q179)、`D-026 R3` | `assets/art_bible_concepts/04_tools_props/sheet_02_tools_accessories_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）釣竿＋右側浮標三段色態標註 | 既有程式網格（`_float`／`_ripple`，待補手持釣竿） |
| `INST-01` | 林風竹笛 (`inst_wind_flute`) | 森林文化管樂器；可拾取、背負、落地或雙手橫吹演奏（含 15 音取樣） | `14_CIVILIZATION_CANON §6` (Q441B, Q450A)、`D-025`、`D-027` | `assets/art_bible_concepts/04_tools_props/sheet_02_tools_accessories_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；單純青竹笛身＋雙色流蘇（石托座獨立拆為 `INST-04`） | 既有舊版 GLB（待與 2D 核對） |
| `INST-02` | 雲翼星琴 (`inst_sky_lyre`) | 天空文化弦樂器；懷抱自由點按演奏（100% 原創造型，禁他作竪琴） | `14_CIVILIZATION_CANON §6` (Q441B, Q442, Q450A)、`D-025`、`D-027` | `assets/art_bible_concepts/04_tools_props/sheet_01_tools_pilot_3x3.png` (`singles/INST-02_sky_lyre.png`) | 代表圖已產出（待核准） | 3×3 正交（正／側／背）；新月雙弧淺木象牙琴框＋七弦暖金星紋 | 既有舊版 GLB（待與 2D 核對） |
| `INST-03` | 映水石磬 (`inst_stone_chime`) | 水域文化打擊樂器；懸掛於溫木架的柔玉石磬（木槌獨立拆為 `INST-05`） | `14_CIVILIZATION_CANON §6` (Q441B, Q450A)、`D-025`、`D-027` | `assets/art_bible_concepts/04_tools_props/sheet_02_tools_accessories_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；啞光 L 型青灰曲尺玉片＋原木吊架 | 既有舊版 GLB（待與 2D 核對） |
| `INST-04` | 林風竹笛：落地青苔石托座 (`flute_ground_rest`) | 竹笛放置於地面展示時的獨立托座（手持吹奏時不出現） | `instrument_visual_renderer.gd:424`、`D-027` | `assets/art_bible_concepts/04_tools_props/sheet_03_inst_parts_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；圓弧小青苔凹石托 | 既有程式網格（待統一獨立 GLB） |
| `INST-05` | 映水石磬：繫繩敲擊木槌 (`chime_mallet`) | 擺放與演奏石磬時搭配於旁的獨立敲擊木槌 | `instrument_visual_renderer.gd:432` | `assets/art_bible_concepts/04_tools_props/sheet_03_inst_parts_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；圓頭軟包木槌＋棉繩圈 | 既有程式網格（待統一獨立 GLB） |
| `FLUID-01` | 青石湧泉座 (`water_prop_stone_spring_basin`) | 可搬運自由放置水源 1：全向向上湧流 3 檔流量並注入真動態流體 | `01_WORLD §8` (Q77)、`D-017 #5`、`D-026 R2`、`D-027` | `assets/art_bible_concepts/04_tools_props/sheet_01_tools_pilot_3x3.png` (`singles/FLUID-01_stone_spring_basin.png`) | 代表圖已產出（待核准） | 3×3 正交（正／側／背）；純自然青灰圓石疊泉（無水龍頭或水管） | 既有舊版 GLB（待與 2D 核對） |
| `FLUID-02` | 晨露竹筧 (`water_prop_bamboo_spout`) | 可搬運自由放置水源 2：斜架竹管向 `-Z` 定向拋水灌溉 | `D-017 #5`、`D-026 R2`、`D-027` | `assets/art_bible_concepts/04_tools_props/sheet_04_water_props_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；雙叉木架＋斜切老青竹水流槽 | 既有舊版 GLB（待與 2D 核對） |
| `FLUID-03` | 苔陶流壺 (`water_prop_terracotta_pitcher`) | 可搬運自由放置水源 3：微傾暖赤陶小壺細流供小花園灌溉 | `D-017 #5`、`D-026 R2`、`D-027` | `assets/art_bible_concepts/04_tools_props/sheet_04_water_props_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；苔點赤陶壺身＋圓石支墊 | 既有舊版 GLB（待與 2D 核對） |
| `PROP-01` | 可搬運世界小物：青苔石 (`prop.moss_stone_01`) | 瑞士刀抓取／縮包／自由擺放之自然青苔圓石（與 `HARV-01` 巨石區隔） | `05_MATERIALS §2/§5` (Q207, Q219)、`swiss_knife_tool.gd:39` | `assets/art_bible_concepts/04_tools_props/sheet_04_water_props_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背） | 既有程式網格（待對應獨立 GLB） |
| `PROP-02` | 可搬運世界小物：浮木 (`prop.driftwood_01`) | 瑞士刀抓取／縮包／自由擺放之海蝕柔木幹 | `05_MATERIALS §2/§5`、`swiss_knife_tool.gd:40` | `assets/art_bible_concepts/04_tools_props/sheet_05_grabbable_props_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；空心微曲淡褐浮木 | 既有程式網格（待建獨立 GLB） |
| `PROP-03` | 可搬運世界小物：野外石燈 (`prop.stone_lantern_01`) | 瑞士刀抓取／擺放之古樸矮石燈（獨立於合成品 `DECOR-05` 暖石小提燈） | `05_MATERIALS §5`、`swiss_knife_tool.gd:41` | `assets/art_bible_concepts/04_tools_props/sheet_05_grabbable_props_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；方圓疊石笠蓋＋暖燈芯 | 既有程式網格（待建獨立 GLB） |
| `PROP-04` | 可搬運世界小物：野外花盆 (`prop.wild_planter_01`) | 瑞士刀抓取／擺放之圓陶野花盆（獨立於合成品 `DECOR-02` 溫潤木作花盆） | `05_MATERIALS §5`、`swiss_knife_tool.gd:42` | `assets/art_bible_concepts/04_tools_props/sheet_05_grabbable_props_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；素面陶盆＋五叢野綠葉 | 既有程式網格（待建獨立 GLB） |
| `TOOL-03` | 可選輕便飛行推進器／風翼飾件（預留擴充） | GDD Q80/Q93 預留探索收藏趣味加速道具，不取代核心飛翔且無升級樹 | `00_VISION §4.3`、`03_CHARACTER §1.2` (Q80, Q93, Q116) | `assets/art_bible_concepts/04_tools_props/sheet_03_inst_parts_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；小型輕量天然水晶風匣造型 | 待新建（未來擴充） |

---

## 第五類：自由建造構件、房屋模板、家園家具、工作台與手作擺設（Buildings, Furniture & Decors）

| Asset ID | 資產名稱 | 所屬類別與功能 | 對應 GDD 規格 | 概念圖檔案位置 | 設計狀態 | 需要的視圖及造型變體 | 後續 3D 製作狀態 |
|---|---|---|---|---|---|---|---|
| `BLDG-01` | 建造構件：起伏長木板 (`piece.irregular_plank`) | 自由建造基礎木構件（依長寬高切換地板或牆體，支援開洞與阻水） | `05_MATERIALS §4.1` (Q231)、`06_BUILDING_HOME §3` (Q237～238) | `assets/art_bible_concepts/05_buildings_furniture/sheet_02_build_pieces_a_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）含橫放地板＋直立牆板＋門窗開口範例 | 規格指定程序化 Mesh |
| `BLDG-02` | 建造構件：自然弧木梁 (`piece.curved_beam`) | 自由建造拱樑與屋架支撐木梁 | `05_MATERIALS §4.1` (Q231)、`06_BUILDING_HOME §3` | `assets/art_bible_concepts/05_buildings_furniture/sheet_02_build_pieces_a_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；弧曲原木＋中段木箍 | 規格指定程序化 Mesh |
| `BLDG-03` | 建造構件：粗石板 (`piece.rough_stone_slab`) | 自由建造石階、石台與鋪面石板（可挖洞與阻水） | `05_MATERIALS §4.1` (Q231)、`06_BUILDING_HOME §3` | `assets/art_bible_concepts/05_buildings_furniture/sheet_02_build_pieces_a_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；手作削邊圓角暖灰石板 | 規格指定程序化 Mesh |
| `BLDG-04` | 建造構件：自然柱 (`piece.tapered_pillar`) | 單根合法支撐大屋（Q239）；具「漸細原木柱」與「錯縫疊石柱」雙材質外觀 | `05_MATERIALS §4.1` (Q231)、`06_BUILDING_HOME §4.3` (Q239) | `assets/art_bible_concepts/05_buildings_furniture/sheet_03_build_pieces_b_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）並排標示木／石雙材質態 | 規格指定程序化 Mesh |
| `BLDG-05` | 建造構件：不規則石拱 (`piece.stone_arch`) | 自由建造微不對稱天然石拱門框 | `05_MATERIALS §4.1` (Q231)、`06_BUILDING_HOME §3` | `assets/art_bible_concepts/05_buildings_furniture/sheet_03_build_pieces_b_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；放射狀楔石＋突出拱心石 | 規格指定程序化 Mesh |
| `BLDG-06` | 建造構件：茅草斜屋頂 (`piece.thatch_roof`) | 雙坡厚疊篷鬆茅草頂，可構成雨雪遮蔽空間 | `06_BUILDING_HOME §1/§3` (Q237, Q247) | `assets/art_bible_concepts/05_buildings_furniture/sheet_03_build_pieces_b_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；山牆木梁＋分層厚草簷（去高頻刺絲） | 規格指定程序化 Mesh |
| `BLDG-07` | 建造構件：圓石牆 (`piece.cobble_wall`) | 錯縫疊石圍牆與攔水石堰（支援挖洞開門與防透光砂漿芯） | `05_MATERIALS §4.1` (Q231)、`06_BUILDING_HOME §3` | `assets/art_bible_concepts/05_buildings_furniture/sheet_04_build_pieces_c_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）含頂底青苔＋門洞過梁狀態 | 規格指定程序化 Mesh |
| `BLDG-08` | 建造構件：天然冰塊建材 (`piece.ice_block`) | 拼砌冰屋與防流冰牆之實體冰塊（微融圓角、會緩融成水、低摩擦滑動） | `02_GAMEPLAY §6.2` (Q175)、`05_MATERIALS §4` (Q219, Q225) | `assets/art_bible_concepts/05_buildings_furniture/sheet_04_build_pieces_c_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；冰藍柔邊透光切塊 | 規格指定程序化 Mesh |
| `BLDG-09` | 建造構件：飛行石 (`piece.flight_stone`) | 提供結構無燃料懸浮之關鍵魔法 Anchors（Q246 禁自航引擎/螺旋槳） | `06_BUILDING_HOME §4` (Q239, Q246, Q253) | `assets/art_bible_concepts/05_buildings_furniture/sheet_04_build_pieces_c_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；六爪暖石基座抱雙錐晶＋環繞微光環 | 規格指定程序化 Mesh |
| `BLDG-10` | 房屋模板：草坡自然木屋 (`house.meadow_timber_hut`) | 一鍵建造可進屋、可改建之自然木與茅草小屋（無縫室內外，門高 >= 2.25 m） | `06_BUILDING_HOME §1/§3` (Q237, Q247) | `assets/art_bible_concepts/05_buildings_furniture/sheet_01_home_pilot_3x3.png` (`singles/BLDG-10_meadow_timber_hut.png`) | 代表圖已產出（待核准） | 3×3 正交（正／側／背）；圓角暖石基礎＋手作木牆＋厚茅草斜頂 | 規格指定程序化 Mesh（另有 `stylized_kit` 靜態件） |
| `BLDG-11` | 房屋模板：苔石小屋 (`house.moss_stone_cottage`) | 圓石牆、不規則石拱門與青苔覆簷茅草屋快捷模板 | `06_BUILDING_HOME §1/§3` (Q237, Q247) | `assets/art_bible_concepts/05_buildings_furniture/sheet_05_house_templates_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背） | 規格指定程序化 Mesh |
| `BLDG-12` | 房屋模板：茅草涼棚 (`house.thatch_pavilion`) | 開放四柱景觀遮陽棚架快捷模板（適置工作台／茶席） | `06_BUILDING_HOME §1/§3` (Q237, Q247) | `assets/art_bible_concepts/05_buildings_furniture/sheet_05_house_templates_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背） | 規格指定程序化 Mesh |
| `BLDG-13` | 房屋模板：懸崖浮空露台 (`house.cliff_terrace`) | 下嵌「飛行石」支撐懸浮之自然木欄石平台模板 | `06_BUILDING_HOME §1/§4` (Q237, Q246, Q247) | `assets/art_bible_concepts/05_buildings_furniture/sheet_05_house_templates_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；明確展現下方懸浮石＋雙側弧木欄 | 規格指定程序化 Mesh |
| `FURN-01` | 原木休憩長椅 (`furn.timber_bench`) | 家具：坐姿休憩原木椅 | `06_BUILDING_HOME §7` (Q248)、`D-026 R2` | `assets/art_bible_concepts/05_buildings_furniture/sheet_06_furniture_3x3.png` (`singles/FURN-01_timber_bench.png`) | 已產出微寫實三視圖（完成對圖） | 3×3 正交（正／側／背） | 已完成 V10 微寫實手作 GLB (`LINEAR COLOR_0` AO) |
| `FURN-02` | 柔草休憩床 (`furn.woven_bed`) | 家具：原木框配 2.5 倍蓬鬆織枕草被臥床 | `06_BUILDING_HOME §7` (Q248)、`D-026 R2`、`D-027` | `assets/art_bible_concepts/05_buildings_furniture/sheet_06_furniture_3x3.png` (`singles/FURN-02_woven_bed.png`) | 已產出微寫實三視圖（完成對圖） | 3×3 正交（正／側／背）；米白棉被＋軟抱枕層次 | 已完成 V10 微寫實手作 GLB (`LINEAR COLOR_0` AO) |
| `FURN-03` | 木作閱讀桌 (`furn.reading_desk`) | 家具：互動開啟圖鑑與故事紀錄之閱讀木桌（桌置紙札與壓石） | `06_BUILDING_HOME §7` (Q248)、`D-026 R2` | `assets/art_bible_concepts/05_buildings_furniture/sheet_06_furniture_3x3.png` (`singles/FURN-03_reading_desk.png`) | 已產出微寫實三視圖（完成對圖） | 3×3 正交（正／側／背） | 已完成 V10 微寫實手作 GLB (`LINEAR COLOR_0` AO + UV2 微光) |
| `FURN-04` | 自然展示架 (`furn.display_shelf`) | 家具：多層開放展示木架（可陳列 3 件唯一收藏品或手作飾品） | `06_BUILDING_HOME §7` (Q248)、`D-026 R2` | `assets/art_bible_concepts/05_buildings_furniture/sheet_07_workbench_decors_a_3x3.png` (`singles/FURN-04_display_shelf.png`) | 已產出微寫實三視圖（完成對圖） | 3×3 正交（正／側／背）；分層木格與圓滑支柱 | 已完成 V10 微寫實手作 GLB (`LINEAR COLOR_0` AO) |
| `FURN-05` | 清澈觀賞魚缸 (`furn.glass_aquarium`) | 家具：獨立透明玻璃魚缸＋石陶底框＋水景背板（與 `DECOR-01` 茶具嚴格獨立） | `02_GAMEPLAY §5.3` (Q159～164)、`D-021`、`D-026 R2` | `assets/art_bible_concepts/05_buildings_furniture/sheet_01_home_pilot_3x3.png` (`singles/FURN-05_glass_aquarium.png`) | 代表圖已產出（待核准） | 3×3 正交（正／側／背）；展示澄澈玻璃壁、圓石水草底床與石陶底座 | 既有舊版 `stylized_kit` GLB（待搬移與對圖） |
| `FURN-06` | 自然木石工作台 (`furniture_cozy_workbench`) | 家園／外島可自建之手作／料理木石工作台（含夜間燭燈微光） | `02_GAMEPLAY §4` (Q172)、`06_BUILDING_HOME §7` (Q248)、`D-027` | `assets/art_bible_concepts/05_buildings_furniture/sheet_07_workbench_decors_a_3x3.png` (`singles/FURN-06_cozy_workbench.png`) | 已產出微寫實三視圖（完成對圖） | 3×3 正交（正／側／背）；胡桃木桌面＋石火爐角＋小瓶罐與小蠟燭 | 已完成 V10 微寫實手作 GLB (`LINEAR COLOR_0` AO + UV2 微光) |
| `DECOR-01` | 晨露花茶具組 (`recipe.morning_dew_tea`) | 可擺放 3D 茶席（壺、杯、托盤；嚴格獨立於 `FURN-05` 魚缸且茶水可結冰 Q175） | `02_GAMEPLAY §4/§6.2` (Q172, Q175) | `assets/art_bible_concepts/05_buildings_furniture/sheet_07_workbench_decors_a_3x3.png` (`singles/DECOR-01_morning_dew_tea.png`) | 已產出微寫實三視圖（完成對圖） | 3×3 正交（正／側／背）；素陶花茶壺＋雙茶杯＋圓木盤 | 已完成 V10 微寫實手作 GLB (`LINEAR COLOR_0` AO) |
| `DECOR-02` | 溫潤木作花盆 (`recipe.wooden_planter`) | 可擺放手作花盆飾品（獨立於野外撿取之 `PROP-04` 野花盆） | `06_BUILDING_HOME §7` (Q248)、`craft_recipe_catalog.gd` | `assets/art_bible_concepts/05_buildings_furniture/sheet_08_decors_b_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；木板拼箱＋白粉小花叢 | 既有舊版 GLB（待與 2D 核對） |
| `DECOR-03` | 星光風鈴 (`recipe.starlight_windchime`) | 可擺放浮晶吊飾風鈴（夜間高發光、微風搖擺與吸引夥伴） | `06_BUILDING_HOME §7` (Q248)、`craft_recipe_catalog.gd` | `assets/art_bible_concepts/05_buildings_furniture/sheet_08_decors_b_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；彎木小掛架＋垂掛多面藍金光晶（獨立於 `DECOR-05` 石燈） | 既有舊版 GLB（待與 2D 核對） |
| `DECOR-04` | 乾燥花束 (`recipe.dried_flower_bouquet`) | 可擺放手作花束飾品（星露白花、小麥穗與草藤綁束） | `06_BUILDING_HOME §7` (Q248)、`craft_recipe_catalog.gd` | `assets/art_bible_concepts/05_buildings_furniture/sheet_08_decors_b_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背） | 既有舊版 GLB（待與 2D 核對） |
| `DECOR-05` | 暖石小提燈 (`recipe.hearth_stone_lantern`) | 可擺放照明石燈（夜間強琥珀光＋地形光圈；嚴格獨立於 `DECOR-03` 與 `PROP-03`） | `06_BUILDING_HOME §7` (Q248)、`workbench_cooking_system.gd` | `assets/art_bible_concepts/05_buildings_furniture/sheet_01_home_pilot_3x3.png` (`singles/DECOR-05_hearth_stone_lantern.png`) | 代表圖已產出（待核准） | 3×3 正交（正／側／背）；穿孔暖灰石框＋木提把＋琥珀內焰光晶 | 已完成 V10 微寫實手作 GLB (`LINEAR COLOR_0` AO + UV2 微光) |

---

## 第六類：敘事遺物、古蹟、世界設施與天體物件（Narrative Props, Relics & Infrastructure）

| Asset ID | 資產名稱 | 所屬類別與功能 | 對應 GDD 規格 | 概念圖檔案位置 | 設計狀態 | 需要的視圖及造型變體 | 後續 3D 製作狀態 |
|---|---|---|---|---|---|---|---|
| `RELIC-01` | 風語古碑石座 (`relic_wind_monolith_plinth`) | 主島風語古蹟獨立基座（含 `socket_statue_mount` 承載 S0 或 S1） | `05_MATERIALS §8` (Q235)、`relic_world_controller.gd` | `assets/art_bible_concepts/06_world_islands/sheet_01_relics_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；八邊圓角疊石底座＋微苔與插槽凹口 | 既有舊版 GLB（待與 2D 核對） |
| `RELIC-02` | 風語古碑石像原件 S0 (`relic_wind_monolith_s0`) | 受保護唯一古蹟原件石雕（搬離後不會失去歸屬；嚴禁科幻或他作神壇紋） | `05_MATERIALS §8` (Q235)、`09_STORY_EVENTS §6` (Q311) | `assets/art_bible_concepts/06_world_islands/sheet_01_relics_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；溫潤風化暖灰立石鳥紋古碑 | 既有舊版 GLB（待與 2D 核對） |
| `RELIC-03` | 風語古碑限量補本 S1 (`relic_wind_monolith_s1`) | S0 移走後核心至多生成 1 份的可召回青玉補本（外觀明確區隔於 S0） | `05_MATERIALS §8` (Q235 唯一召回規則) | `assets/art_bible_concepts/06_world_islands/sheet_01_relics_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；青玉透明感切面＋發光星脈（嚴禁似金屬） | 既有舊版 GLB（待與 2D 核對） |
| `RELIC-04` | 古蹟密道封印石門 (`relic_passage_seal`) | 風語古碑旁隱藏探索密室之厚實石盤門蓋（開啟後可走迂迴隧道自修復進入） | `04_EXPLORATION §7.2` (Q196, Q203) | `assets/art_bible_concepts/06_world_islands/sheet_02_narrative_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；厚重環紋石封盤＋密閉／開啟態 | 既有舊版 GLB（待與 2D 核對） |
| `NARR-01` | 嵐序的雲海筆記 (`prop_lan_xu_cloud_notebook`) | 天空島「雲來是你」唯一正史記憶道具（純手工攤開手札） | `D-017` (`story.lan_xu.clouds`)、`D-018` | `assets/art_bible_concepts/06_world_islands/sheet_02_narrative_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）＋ 俯視雙頁淡筆雲朵筆記紋樣 | 既有舊版 GLB（待與 2D 核對） |
| `NARR-02` | 水落石出小魚刻石 (`prop_shore_fish_etching`) | 水域島「水落石出」天然淺灘刻度與小魚陰刻岸石 | `D-017` (`story.chen_shu.shore_echo`)、`D-018` | `assets/art_bible_concepts/06_world_islands/sheet_02_narrative_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；水位刻度橫線＋極簡陰刻雙魚紋 | 既有舊版 GLB（待與 2D 核對） |
| `NARR-03` | 空白風化記憶書籤石 (`prop_story_bookmark_stone`) | 四島故事記憶現場標記碑（網格禁烤死明文，依區域與歷史類別染色） | `09_STORY_EVENTS §4.2` (Q310)、`14_CIVILIZATION_CANON §5` | `assets/art_bible_concepts/06_world_islands/sheet_03_story_cold_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；雙層石座＋簡約雲捲石柱體（含地方綠／歷史金配色） | 既有舊版 GLB（待與 2D 核對） |
| `NARR-04` | 木鈴葉脈生活陶器組 (`mu_ling_leaf_pottery`) | 森林島「樹不樹很神」巨樹下呼應木鈴文化的樸拙手製印葉陶罐 | `D-017` (`story.mu_ling.leaves`)、`D-018` | `assets/art_bible_concepts/06_world_islands/sheet_03_story_cold_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；雙素陶罐＋印葉杯碟（含葉脈浮印） | 既有內嵌 `forest_near`（待獨立拆分） |
| `NARR-05` | 寒地探險者臨時疊石路標 (`prop_cold_explorer_cairn`) | 寒地島「洞方不拜」天然岩洞唯一允許之臨時路標（嚴守 D-018 無聚落） | `D-018` (`洞方不拜` 強制規範) | `assets/art_bible_concepts/06_world_islands/sheet_03_story_cold_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；大小冰雪石塊平衡疊石＋微藍冰晶（禁小屋爐具） | 既有 GLB（目前未使用，待對圖） |
| `NARR-06` | 寒地遠古巨獸抽象岩廓 (`story_cold_ancient_trace`) | 寒地島岩壁單一安靜抽象巨大輪廓彩蛋（嚴禁地球恐龍骨骼或全滅說） | `D-017 #3` (`WORLD_STORY_CANON_v1.0 §1.3`) | `assets/art_bible_concepts/06_world_islands/sheet_04_world_infra_a_3x3.png` | 待繪製（全量階段） | 風化淺浮雕概念剖面圖（模糊宏大背脊弧線與風雪） | 待補實物化細節 |
| `INFRA-01` | 主島核心控制台與光環 (`home_core_console`) | 島腹下沉核心室操縱主島航行／切割／光橋／核心視界之核心座 | `01_WORLD §4.1` (Q50, Q56)、`D-015`、`island_core_system.gd` | `assets/art_bible_concepts/06_world_islands/sheet_04_world_infra_a_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；低矮天然環石台＋懸浮核心水晶環 | 既有程式網格（待建精緻 GLB） |
| `INFRA-02` | 子島中央路標／核心石碑 (`prop_sub_island_waystone`) | 切割分離子島長出之核心紀念碑（無核心 → 成長發光 → 成熟三態） | `01_WORLD §4.4/§6.1` (Q37, Q60) | `assets/art_bible_concepts/06_world_islands/sheet_04_world_infra_a_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；對稱雙面星刻立石 | 既有舊版 GLB（待與 2D 核對） |
| `INFRA-03` | 光橋拱門落腳橋頭 (`arch_light_bridge_landing`) | 跨島可斷光橋起訖點銜接島嶼懸崖之石造弧門落台 | `D-020`、`D-027`、`island_core_system.gd` | `assets/art_bible_concepts/06_world_islands/sheet_05_world_infra_b_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）；寬拱石門框＋發光橋道銜接口 | 既有舊版 GLB（待與 2D 核對） |
| `INFRA-04` | 實體木拱／石拱跨島橋與懸鏈繩索 (`rigid_bridge_and_rope_tether`) | 實體剛性共航木石橋梁（淨寬 2.6 m）及柔性垂弧島嶼牽引繩索 | `01_WORLD §4.2` (Q51, Q57)、`D-020` | `assets/art_bible_concepts/06_world_islands/sheet_05_world_infra_b_3x3.png` | 待繪製（全量階段） | 3×3 正交（正／側／背）剛性雙軌石木橋面 ＋ 獨立粗編麻繩與錨環特寫 | 規格指定程序化 Mesh（對齊主島拱橋） |
| `INFRA-05` | 同一顆日／月實體天體與登陸星壇 (`celestial_body_and_platform`) | 可飛抵步行採集建造之雙面（暖陽／清月）天體球與厚石平台底座 | `05_MATERIALS §10` (Q214, Q215)、`13_WORLD_CONTENT_LORE §4.3` (Q420～427) | `assets/art_bible_concepts/06_world_islands/sheet_05_world_infra_b_3x3.png` | 待繪製（全量階段） | 正交＋日暖陽／夜銀月色溫雙態展示（獨立於主島星壇） | 既有舊版 GLB（待與 2D 核對） |

---

## 第七類：世界島嶼、地標建築與空域地形概念（Islands, Landmarks & Terrain Zones）

> 本大類採「等角鳥瞰主圖＋平面地標配置圖＋側視高低剖面圖」呈現，不強制九宮格。

| Asset ID | 資產名稱 | 所屬類別與功能 | 對應 GDD 規格 | 概念圖檔案位置 | 設計狀態 | 需要的視圖及造型變體 | 後續 3D 製作狀態 |
|---|---|---|---|---|---|---|---|
| `ISL-01` | 家園主島全貌 (`home`：「靜水映天」＋「倒懸青瀑」＋古石室＋符紋石壇＋島腹核心室) | 210×190 m 玩家中心島嶼；嚴守 D-015 零村莊農舍，含南岸石壇、北岸古石室與島底倒懸瀑布 | `01_WORLD §2.1/§4.1`、`D-015`、`D-017` | `assets/art_bible_concepts/06_world_islands/concept_01_home_island_approved.png` | 已核准原型（凍結） | 主島等角視覺＋後續補齊 `倒懸青瀑` 島底切面附圖與星夜暖光對比圖 | 既有 `lookdev_v2/*.glb`（以此圖為終極準繩） |
| `ISL-02` | 探索島 1：森林島 (`forest`：「溪哩糊塗」＋「樹不樹很神」) | 雙丘起伏森林、平滑雲朵樹冠、焦點巨樹下印葉陶器與古老蜿蜒石渠溪流 | `13_WORLD_CONTENT_LORE §3.2` (Q405A)、`14_CIVILIZATION_CANON §2`、`D-017` | `assets/art_bible_concepts/06_world_islands/concept_02_forest_island.png` | 代表圖已產出（待核准） | 等角鳥瞰主圖＋平面配置縮圖＋側視高低剖面 | 既有 `world_v2/forest_*.glb`（待對圖） |
| `ISL-03` | 探索島 2：水域島 (`water`：「院地沉默」「院來如此」「風生水起」「水落石出」) | 寬闊淺湖、沉沒古代石庭院（含水下封閉內室）、搖曳蘆葦岸與小魚刻石 | `13_WORLD_CONTENT_LORE §3.2` (Q405B)、`D-017` | `assets/art_bible_concepts/06_world_islands/concept_03_water_island.png` | 待繪製（全量階段） | 等角鳥瞰＋水下沉沒庭院剖面視圖＋平面配置 | 既有 `world_v2/water_*.glb`（待對圖） |
| `ISL-04` | 探索島 3：高空島 (`sky`：「雲來是你」＋「崖力山大」) | 層疊淡黃象牙崖嶺、高空風廊峭壁與雲海觀測石臺（置嵐序筆記，不抄主島星環） | `13_WORLD_CONTENT_LORE §3.2` (Q405C)、`D-017` | `assets/art_bible_concepts/06_world_islands/concept_04_sky_island.png` | 待繪製（全量階段） | 等角鳥瞰＋陡峭層次側視剖面＋雲廊配置 | 既有 `world_v2/sky_*.glb`（待對圖） |
| `ISL-05` | 探索島 4：山岩寒地島 (`cold`：「洞方不拜」＋「池之以恆」) | **嚴守 D-018**：咖啡灰岩、冰融池、天然封閉冰雪岩洞＋臨時探勘石堆（絕對零村莊房屋） | `13_WORLD_CONTENT_LORE §3.2` (Q405D)、`D-017`、`D-018` | `assets/art_bible_concepts/06_world_islands/concept_05_cold_island.png` | 待繪製（全量階段） | 等角鳥瞰＋「洞方不拜」天然岩洞內部切面視圖 | 既有 `world_v2/cold_*.glb`（待對圖） |
| `ISL-06` | 航線浮空小碎島 (`prop_floating_islet`) | 航線廊道 18 座天然覆草碎岩中繼小島（多峰錐根底盤、非死黑圓盤） | `01_WORLD §2.1` (Q27)、`D-027` | `assets/art_bible_concepts/06_world_islands/concept_06_floating_islet_variants.png` | 待繪製（全量階段） | 3 款高低變體三視＋等角漂浮群落節奏圖 | 既有舊版 GLB（待與 2D 核對） |
| `ISL-07` | 玩家切割獨立子島範本 (`split_sub_island`) | 依玩家地形挖穿產生的獨立可航浮空子島（配對 `INFRA-02` 路標與踏腳石圈） | `01_WORLD §4.3～§4.5`、`D-020` | `assets/art_bible_concepts/06_world_islands/concept_06_floating_islet_variants.png` | 待繪製（全量階段） | 切割前後剖面＋與母島牽引／光橋／繩索連動概念圖 | 規格指定程序化 Mesh |

---

## 附錄：2D UI 道具圖示、材料、料理、特效與既存 3D 稽核提醒

### A. 2D 介面專用項目（不需製作獨立 3D 三視圖，保留於圖示與 UI 規範核對）
- **9 種背包材料圖示 (`material_inventory.gd`)**：`big_stone` 大石塊、`small_stone` 小石塊、`timber_plank` 自然長木板、`timber_post` 粗木條、`wood_chip` 木屑、`thatch_vine` 茅草藤蔓、`natural_ice` 天然冰塊、`clay_tile` 黏土瓦、`flight_crystal` 飛行石晶（已具 `assets/ui/icons/mat_*.png`）。
- **8 種植物食材圖示 (`plant_catalog.gd`)**：`ing.golden_wheat`、`ing.star_petal`、`ing.morning_dew`、`ing.forest_berry`、`ing.wild_herb`、`ing.lotus_dew`、`ing.cloud_nectar`、`ing.frost_mint`（已具 `assets/ui/icons/ing_*.png`）。
- **5 款不可擺放手作與料理圖示 (`craft_recipe_catalog.gd`)**：`recipe.warm_wheat_flatbread` 暖香麥餅、`recipe.forest_berry_tart` 林間野果塔、`recipe.lotus_dew_soup` 清潭荷露湯、`recipe.frost_mint_infusion` 霜葉薄荷飲、`recipe.nature_seed_pouch` 自然種子袋（已具 `assets/ui/icons/recipe_*.png`）。
- **既有繪本故事插畫與介面元件**：35 張故事插畫（`assets/ui/story_illustrations/`）、108 枚 UI 圖示、5 份羊皮紙 UI 底圖與日夜天候粒子／水流波紋著色器。

### B. 盤點對帳之既有 3D／Manifest 差異記錄（供核准後進入 3D 製作階段統一清理）
1. 歷史文件 `docs/ASSET_REINVENTORY.md` 已不存在，本清冊即為唯一完整美術與資產盤點主檔。
2. `game/assets/player_traveler_v2/` 與 `game/assets/player_traveler/` 逐位元組重複且未於匯出清單排除；`stylized_kit/` 內僅 `glass_aquarium(_lod1).glb` 仍於執行期載入，其餘 44 份舊版 GLB、5 份 `style_probe/` 與 22 份 `style_probe_v2/` 為早期廢棄或探針複製品。
3. 現行 `unified_kit/world_props/prop_cold_explorer_cairn.glb` 磁碟雖存在，但程式碼仍暫用結晶代替，進入 3D 階段應改回專用石堆並維持 `D-018` 命名無聚落紀律。
4. 現行 `unified_kit/fluid/` 與 `unified_kit/instruments/` 缺少 `manifest.json`，且部分既有 `manifest.json` 的三角形上限／材質槽名稱欄位需於後續 3D 階段一併對齊 `verify-asset-integrity.py`。
5. 本階段已補齊 `02_flora` 全部 22 項、`FISH-02` 正視微笑弧微修，以及 6 項微寫實手作家具／茶具 2D 三視圖；並已完成 9 隻執行期生物 (`CREA-01..09`) 與 7 件微寫實手作家具擺設 (`FURN-01..04/06`, `DECOR-01/05`) 之 V10 GLB 重建與雙視角對圖。其餘 2D／3D 項目保留既有清冊狀態待後續批次推進。
