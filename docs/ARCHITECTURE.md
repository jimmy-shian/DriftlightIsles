# Driftlight Isles 架構記憶（ARCHITECTURE）

## 2026-12-27　五組功能的整合與存檔邊界

- `Gameplay` 透過 `save_block` 群組呼叫 `save_key()`、`import_state(data)` 和 `export_state()`。目前有 `sky`、`blueprints`、`life`、`map_marks`、`story_events`。首次就緒或儲存前送入既有資料，各節點只接收一次。先匯出各區塊，讓生命系統完成結算，再擷取背包、家園魚與建物。頂層保留未知欄位，核心區塊另由 `SaveKeep` 合併未辨識的資料。
- `SaveStore` 處理主檔、寫入中斷的暫存檔、備份和三個快照；4 KB 以上以壓縮二進位加校驗碼保存。`Gameplay.request_save()` 合併操作並在背景寫入，`save()` 立即寫入並等待結果。舊版遷移與損毀救援都會保留來源，遇到較新的主檔會鎖定寫入。`SaveTransfer` 驗證外部備份格式、長度、內容及物件識別碼。確認匯入後，舊世界的自動復原候選移出輪替，另存原世界及新世界的首份快照。
- `BuildSystem` 依 `BuildCatalog` 計算扣料，`Inventory` 批次更新。原型建材與成品零件以 `mats` 保存已付物件，藍圖只存布局。`ItemCatalog` 集中原料與礦物資料，採集和挖礦共用 `GatherSystem` 的計時與物件識別碼處理。
- `LifeSystem` 管理名冊、跟隨與騎乘、族群、種植、冰火及離線結算。命名個體的長期資料由 `CompanionRoster` 持有，場景中只建立當下需要的個體。棲地尚未支援時保留原住處並收納。
- `StoryRegistry` 驗證各資料包和前置關係，`StoryFacts` 唯讀查詢，`StoryEvents` 記錄每個事件及效果，`Restoration` 依紀錄重建局部變化。`WaterBody` 提供統一的水深和流速查詢。正式世界的溪流與試做場景的格狀水量模擬分開維護。
- `game/scenes/lab/island_lab.tscn` 使用獨立的 `LabWorld` 和存檔。`LabChart` 負責選島，`LabHelm` 排除以橋繩相連的島，`LabHistory` 在確認還原前重新檢查預覽。正式世界的地形、存檔與入口維持原狀。

## 2026-12-26　正面圖示、手機介面與演奏

- 畫稿在 `tools/ui/story_buttons/`。以專案根目錄執行 `compose.py` 產生 `build/button_art/art.json` 和 `game/scripts/ui/story_regions.gd`。Godot 的離線 `bake.gd` 以固定種子加上紙紋、暈色，再寫入 `game/assets/ui/sandstone/journal/`。執行時 `SoftTheme` 共用兩張圖集和獨立底板，唱名、輔助名稱與圖案分開管理。
- `GameHud` 按安全區與展翼開關頂端分配直排間距，從操作側向內 24 像素。建造工具避開 `TouchControls.traveler_zone()`。飛行主鍵的中心、半徑與直式開關仍由 `TouchControls` 定位，離線製圖時依圖案實際範圍置中。依紅圈定位，主鍵中心距操作側 288、距底 136 像素，垂直距離隨有效縮放調整，展翼開關跟隨主鍵。
- `InstrumentPanel` 依低、中、高分配索引 0 到 20，顯示順序相反。前 15 鍵直接使用既有樣本。索引 15 到 20 共用第 14 號樣本，分別升 2、4、5、7、9、11 個半音。每次播放重設音高。手持樂器與旅人演奏姿勢也以 21 鍵的範圍計算。面板依紅框定位，安全區左側留 100、右側留 20、底部留 24 像素，面板高 414。
- `TravelerRig` 依既有的 `is_open_hovering()` 播放張開披肩的懸停姿勢。移動、碰撞與存檔均由原系統管理。

## 2026-12-26　故事畫風的材質與介面

- `TravelerRig` 在旅人網格副本的 UV2 記錄披肩靜止時的花紋位置。葉穗由 `traveler_cloth.gdshader` 繪製，光環使用 `traveler_halo.gdshader`。原始模型、骨架和動作資料保留。
- `GatherSystem` 建立花、石和木段各一份共用網格。樹木、草地、岩面和動物透過材質參數取用既有紙紋與水彩色塊。植物座標仍由 `flora.json` 及 `grove.json` 提供，重新產生擺放資料時要重驗古蹟與地面。
- `IslandWorld` 的主島池塘使用 `SoftMaterials.pond_paint()`。池塘與溪瀑共用 `water_paint.gdshaderinc`，只有 `home_pond.gdshader` 定義 `HOME_POND`、讀取深度並輸出透明度。魚群資料仍由 `FishingSystem` 維護。
- `MenuPanel.illustration()` 共用故事插畫淡邊。地圖的紙色由 `map_wash.gdshader` 提供。砂岩按鈕圖示由 `SoftTheme.glyph()` 依一般或按下狀態選取。魚種插畫由 `BagPanel.FISH_ART` 對應現有魚種 ID。魚種、袋內與池中數量並排，按鈕仍經 `_put_in_pond()` 呼叫原放養流程。

## 2026-12-26　樂器

`gameplay/instrument_play.gd` 監聽背包、管理演奏鏡頭與面板寬度。`player/held_instrument.gd` 掛在旅人骨架下，負責模型、弦振、磬晃、木槌、笛口微光。旅人姿勢在 `traveler_rig.gd` 的 `_play_*`。石磬與風笛由 `assets/blender/instruments/build_instruments.py` 產生。

## 2026-12-26　天空豎琴與按鈕圖示

- InstrumentStand 首次進入場景時以 SurfaceTool 產生一個高 1.458 公尺的 ArrayMesh。各部位共用頂點色材質，後續實例重用網格。SkyLyre 是顯示用子節點，演奏點仍由父節點提供。可見琴弦數不決定演奏鍵數。
- `assets/art_masters/ui/d_hud/` 保存三張透明母圖。從專案根以 Godot console 執行 `--headless --path game --script D:/DriftlightIsles/tools/cut_d_icons.gd` 可重切 27 枚 256×256 PNG，重新匯入後沿用原有資源路徑。母圖不隨遊戲載入。無框圖示共用 hud_ink，三枚面板圓章自帶邊框。

## 2026-12-26 D 融合樣式（取代下方試樣的預設值）

- DayWeather 依 D-054 預設選用 D。時段參數 gold 與其他光照值一起插值，天氣抑制暖光，出水恢復。高度霧以全域 Y 軸為準，攝影機從 22 公尺上升到 105 公尺時，D 的指數霧密度平滑降至 54%。水下另用深度霧。
- 世界的 Paper 畫布由 DayWeather 建立，位於第 -1 層。原始紙紋和島嶼調色共用一個 ColorRect，觸控與 HUD 各自繪製。遊戲參數 `-- --look=A`、`B`、`C`、`D` 或 `original` 僅切換光影，所有組別共用新物件材質及 UI。
- IslandWorld 提供雲材質，天空有明顯變化時同步雲色、日照方向和 ShaderFeed 的 reflected_sky。水面按視角混合地平線顏色。object_wash 和 plant_wash 分別提供物件與綠葉共用的暈染。魚群與落葉的 MultiMesh 變換改在固定物理步更新，葉片重用時重設插值。
- SoftTheme 共用按鈕圖示材質及色票。PaintedBox 在原範圍內繪製選取星標。GameHud 使用既有觸控事件設定按壓顏色，放開、取消、失焦時復原，不新增觸控接收者。

## 2026-12-26 光影試樣與撞擊回饋

- DayWeather.set_look 接受 A、B、C，空字串回到原版。用遊戲參數 `-- --look=B` 啟動。以時段設定重算光照和指數高度霧，水下沿用深度霧。第 -1 層的 island_grade 只處理 3D 畫面，原版啟動時不建立此層。
- 物理更新固定 60 Hz。Player 在 move_and_slide 後以撞牆法線速度判定，達 7.5 m/s 時發出 wall_impact，間隔至少 0.25 秒。TravelerRig 暫停姿勢，FollowCamera 累積震動，舒適模式會攔截震動。
- WaterFx 預建三組水花輪替使用。釣魚同一時間只能拋出一個浮標，FishingView 沿用單一常駐實例。

> 每次架構級變更後更新本檔。GDD（`docs/GDD/`）為唯一規格依據；決策見 `docs/DECISIONS.md`。

## 1. 技術棧與開發環境

| 項目 | 規格 |
|---|---|
| 引擎 | Godot 4.7.2 stable Win64（Console CLI：`D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe`） |
| 語言與渲染 | GDScript；GL Compatibility（Android 優先）；`Light3D <= 4` |
| 目標平台 | Android（`com.driftlight.isles`，`arm64-v8a`＋`x86_64`，無網路權限）＋Windows 驗證 |
| 主入口 | `game/scenes/main.tscn`（`MainGame`，`project.godot` `run/main_scene`） |
| 沙盒入口 | `game/scenes/sandbox/home_flight_sandbox.tscn`（`HomeFlightSandbox`） |
| 外部 CC0 原檔 | `assets/external_raw/`（Kenney Nature／Mini-Forest、Mint.gg CC0-1.0，附 `LICENSE.txt` 與 `PROVENANCE.json` SHA-256） |

## 2. 實際目錄與模組職責

| 路徑 | 職責 |
|---|---|
| `docs/GDD/` | GDD v2.4 封存規格（15 章＋451 決策，嚴禁修改） |
| `docs/Stage2/` | 第二階段世界設定（未經核准不得引入） |
| `game/scripts/core/` | Autoloads：`EventBus`（`game_event_bus.gd`）、`SaveManager`（`save_manager.gd`，原子寫入＋`.bak` 備援）、`TimeCycle`（`time_cycle.gd`）、`SettingsManager`（`settings_manager.gd`） |
| `game/scripts/audio/` | `AudioManager`（`procedural_audio.gd`，優先載入 `game/assets/audio/` `.ogg`，缺檔退回合成） |
| `game/scripts/world/` | `VoxelIsland`、`WorldManager`（7 座平滑 Surface Nets 浮空島、漂移、上升氣流、天空與 `64×64` 多頻雲海）、`SmoothTerrainMesher`、`IslandFloraBuilder` |
| `game/scripts/fluid/` | `FluidIceSystem`（水量守恆流動、水冰雙向相變與冰塊碰撞） |
| `game/scripts/gameplay/` | `InventorySystem`、`BuildingSystem`（8 建築模板＋6 程序家具＋家園主屋）、`home_cottage.gd`、`home_furnishings.gd`、`FishingGathering`、`CodexStory` |
| `game/scripts/ecology/` | `EcologyManager`（生態生物、雙形態解鎖、命名生物不死保護與離線補算） |
| `game/scripts/player_controller.gd` | 主線 `CharacterBody3D` 旅人控制（地面／閉翼懸停／開翼滑翔、滾轉與光軌）；優先掛載 `SandboxTravelerAppearance` R8 三套外觀（缺檔退回程序模型），提供 `set_posture()`／`clear_posture()`／`set_costume()` |
| `game/scripts/ui/` | `DriftlightUITheme`（`driftlight_ui_theme.gd`，集中柔霧色票、2× SVG 圓鈕底、SVG 線性圖示快取與安全區計算）、`MainMenu`（`main_menu.gd`，無框標題＋微透膠囊＋`FontAttributionLabel`）、`MainHUD`（`main_hud.gd`，桌面常駐右上單一星光圓鈕、手機地面淡環搖桿＋雙圓鈕、飛行態動態浮現輔助鍵、統一浮動面板含工具快選／5 分頁／底列 3 動作、`HUDVisibility` 隱藏與熱區保留）、`StoryReaderOverlay`（`story_reader_overlay.gd`，`layer=18`，羊皮紙 6 分頁、`精靈文・蕨 ↔ 繁體中文` 切換與署名頁尾） |
| `game/scripts/story/` | `ElffontFontLoader`（授權狀態、`ENABLE_ROCK_STYLE=false`、蕨／岩字型載入）、`LoreTextCatalog`、`LoreTextDisplay`、`StoryIllustrationCatalog`、`StoryJournalManager`（載入 4 份故事包與 35 張插圖、未發現不顯示、`export_state`/`import_state` 與 `CodexStory` 同步） |
| `game/scripts/sandbox/` | 可複用模組：`FurnitureCatalog`（18 件目錄＋4 色調）、`SandboxFurniturePlacer`（分層疊放、五點貼地、開合與燈具切換、`export_state`/`import_state`、`bind(player: Node3D)`）、`SandboxTravelerAppearance`（R8 9 骨外觀與姿態）、`SandboxPalette`（`unified_palette.gdshader` 工廠）、`SandboxAssetHelper`；以及沙盒場景專用 `HomeFlightSandbox`、`SandboxFlightPlayer`、`SandboxCreatures`、`SandboxMeadow`、`SandboxSkyStage`、`SandboxWaterfall`、`SandboxFoliage`、`FlightTunerPanel` |
| `game/shaders/` | `world/island_terrain.gdshader`、`world/island_water.gdshader`、`world/island_cloud.gdshader`、`sandbox/unified_palette.gdshader`（統一柔霧色票著色器）與 `lookdev_v2/` 著色器（含 `traveler_costume.gdshader`） |
| `game/assets/sandbox/` | 圓滑主島副本（`sanctuary_rounded.glb`、`distant_rounded.glb`）、`creatures/`（8 支復原綁骨 GLB）、`flora/`、`furniture/`（15 份正規化家具＋`normalized_metrics.json`）、`cc0_scene/`（Kenney 岩土＋2 款 Mint.gg 封閉流形低模積雲 `cc0_cumulus_cloud.glb` 與 `cc0_cumulus_wide.glb`＋`cc0_scene_manifest.json`） |
| `game/assets/player_traveler_v2/` | 官方核准 R8 旅人三套 GLB（`dawn_light.glb`、`meadow_explorer.glb`、`starlight_night.glb`） |
| `tools/blender/` | `adapt_cc0_cloud.py`（支援 `cumulus` 與 `wide`，`SOLIDIFY + VOXEL REMESH + SMOOTH + DECIMATE`）、`adapt_cc0_scene_props.py`、`normalize_furniture_kit.py`、`sandbox_round_rocks.py` |
| `tools/verification/` | `verify-scripts.ps1`（全專案 55 支腳本語法檢查） |
| `game/tests/` | `test_nature_resources.gd`、`test_full_game.gd`、`test_cottage_integration.gd`、`test_home_furnishings.gd`、`test_main_integration.gd`、`test_home_flight_sandbox.gd`、`test_sandbox_furniture.gd`、`test_story_elffont.gd`、`capture_sandbox_views.gd`、`capture_main_views.gd`、`capture_story_views.gd`、`capture_island_views.gd`、`capture_ui_views.gd` |

## 3. 核心契約與存檔結構

- **玩法紅線**：零戰鬥、零體力／能量、無懲罰探索、命名生物永不死亡。
- **存檔統一**：主線由 `SaveManager` 統一原子寫入（含 `.bak`）；`sandbox_furniture` provider 串接 `SandboxFurniturePlacer.export_state()`／`import_state()`，`story_journal` provider 串接 `StoryJournalManager.export_state()`／`import_state()`（並同步 `CodexStory` `story_fragments`），不再寫入獨立檔；`player` provider 併入 `costume` 鍵。
- **故事展示與授權**：`docs/Elffont授權使用.pdf`（2026-11-24 justfont 書面核准）涵蓋 `elffont-fern.otf` 與 `elffont-rock.otf`，預設僅啟用 `精靈文・蕨 ↔ 繁體中文`（保留一鍵啟用岩字型）；5 座島共設 6 顆自願互動書籤石（`StoryStones`、`prop_story_bookmark_stone.glb`，0 新 `Light3D`，半徑 `3.6m`），不更動地形／水量／生態狀態。
- **互動與姿態一致**：主線與沙盒在 `sit`／`lie` 狀態下皆將互動提示切換為起身（「按 E 起身」／「點擊起身」），並於移動／跳躍／起飛時自動解除姿態。
- **繪製與效能現況（Windows OpenGL 3.3 `1280×720`）**：
  - 沙盒 `home_flight_sandbox.tscn`：`64~136 draw_calls`、`113,737~182,729 primitives`。
  - 主線 `main.tscn`：`48~467 draw_calls`（其中 `WorldManager` `243` 網格、`EcologyManager` `169` 網格、`BuildingSystem` `12`、`SandboxFurniture` `12`、R8 `Player` `5`）。後續可將 `WorldManager`／`EcologyManager` 批次合併最佳化；另依使用者提醒「島嶼外觀需重製」列為下一階段。
- **Android 匯出**：`game/export_presets.cfg` 採 `gradle_build/use_gradle_build=true`；主線必須保留 `assets/player_traveler_v2/*`、`assets/textures/sb_wool_fabric.png`、`assets/sandbox/furniture/*`、`assets/stylized_kit/glass_aquarium.glb`、`assets/sandbox/cc0_scene/cc0_rock_largeA.glb`、`assets/sandbox/cc0_scene/cc0_stone_smallFlatA.glb`、`assets/fonts/elffont-*.otf`、`assets/fonts/ELFFONT_LICENSE.txt`、`resources/story_packs/*.json`、`assets/ui/story_illustrations/*`、`assets/ui/parchment_card.png`、`assets/ui/android_icon_*.png`、`assets/unified_kit/narrative/prop_story_bookmark_stone.glb`。

## 4. 標準驗證流程（Windows PowerShell 5.1，單程序串行）

1. `D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe --headless --path game --import --quit`
2. `powershell -File tools\verification\verify-scripts.ps1`
3. 零註解稽核與保護路徑查核：`git diff --stat -- docs/GDD docs/Stage2`
4. `game/tests/` 六支核心與整合測試（`test_home_flight_sandbox`、`test_sandbox_furniture`、`test_main_integration`、`test_full_game`、`test_cottage_integration`、`test_home_furnishings`）
5. OpenGL 實拍（`capture_sandbox_views.gd`、`capture_main_views.gd`）與 Codex `gpt-6.3-astra` 視覺審查
6. `build_apk.bat --no-pause`（設 `GRADLE_OPTS=-Dorg.gradle.daemon=false`）與 APK 內容／簽署檢查
