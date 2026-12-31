# 開發進度

只寫現況。做過什麼看 git 提交紀錄，重要決定看 [決策紀錄](DECISIONS.md)，測試結果看 [驗收現況](TEST_MATRIX.md)。

更新日期：2026-12-31

## 已完成（桌面測試通過，手機未驗證）

| 項目 | 現況 |
|---|---|
| 世界 | 主島、森林、溼地、高空、洞穴、寒地共六座島；水流、瀑布、天氣、四個時段 |
| 移動 | 走、跑、跳、飛行、懸停、降落、游泳、潛水；掉出島外改為懸停 |
| 生活 | 釣魚、採集、挖地、採礦、建造、養魚、三件樂器 |
| 動物 | 14 種造型定版；作息、避障、取名、跟隨、騎乘 |
| 故事 | 35 則故事與故事石、演出、群島復甦 |
| 旅人 | 晨光、草野、星夜三套服裝定版 |
| 介面 | 砂岩陶板與扇形排版；地圖、圖鑑、背包、設定、存檔；封面滿版輪播與載入進度條；匯入前的世界可還原 |
| 聲音 | 配樂、環境聲、樂器、按鈕、腳步與建造音效 |

## 未驗證

- 手機幀率，目標是中階 Android 穩定 30 FPS。
- 手機檔案選擇器的匯出與匯入、手機載入時間。
- 觸控手感、聽感、動物動作自不自然。

## 已知問題

- Godot 4.7.2 偶爾在關閉時閃退，`test_grove.gd` 最常遇到。原因是引擎關閉清理時讀到已釋放的腳本，不影響存檔與測試結果。
- 風島 `l12` 故事石底座壓到旁邊石頭；蝴蝶偶爾穿過樹葉。
- 木板腳步聲是替代音。

## 改美術時要注意

- 改動灌木、樹、石頭、古蹟或地形後，要重新烘焙動物避障地圖：
  `D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe --headless --path game --script res://tests/bake_thicket.gd`
- `grove.json`、`flora.json` 已移除被埋住的植物。重新產生後，用 `test_pierce.gd` 與 `test_clipping.gd` 檢查。
- 下列模型是直接修改 GLB，從 Blender 重新匯出會蓋掉修正：`coldland_green`、`coldland_far_green`、`wetland_green`、`windland_turf_8`、`turf`、`clutter_near`、`isle_ground`、`falls`、`water`。
- 動物外觀由 `assets/blender/creatures/build_creatures.py` 產生。姿勢在 `game/shaders/creature.gdshaderinc`，改了會影響腳步對地。
- 按鈕圖示原圖在 `assets/art_masters/ui_sources/`，用 `tools/cut_icons.gd` 切圖。

## 使用者定下的美術方向

- 圖示先出樣張，確認後才放進遊戲。
- 圖示用風與雲的意象，不畫旅人、不用羽毛，不要寫實。
- 動物眼睛要小、輪廓不要多、外形圓滑、上色細緻。
- 畫面不要偏灰。手機左側整區都能操控移動。
