# 《浮光群島》Claude 工作入口

@AGENTS.md

## 方向

- 用 Blender 製作資產，用 Godot 4.7.2 製作 3D 開放世界，Android 優先。
- 2026-12-24 專案重新開始。舊程式、舊 3D 資產與 Three.js 原型都不合格，不沿用。
- 規格基準：`docs/`。造型與美術基準：`assets/art_bible_concepts/`、`assets/art_masters/`。
- `assets/ink_wash/` 是淡墨水彩參考，用途見 `assets/README.md`。
- 3D 畫面與 UI 採水彩日式淡系風格，比照故事插圖（D-044，取代 D-037 第 4 項與 D-038 第 2 項）。造型仍依 D-037 柔和版 D。

## 不可違反

- 無戰鬥、無體力條、探索無懲罰、命名生物永不死亡、完全離線。
- 不改 `docs/GDD/` 與 `docs/Stage2/`。未核准內容不進遊戲。
- 主島依 D-015 採自然草丘與古石室，沒有村莊、歐式小屋或風車。
- 刪除、覆寫、大規模搬移前先列清單並取得確認。
- 手感、美感、實機幀率沒有實測就標「未驗證」。

## 與 AGENTS.md 衝突時以這裡為準

- 規劃與回覆前先讀 `.agents/skills/first-principles-zh-tw/SKILL.md`。
- 程式碼零註解。
- `tools/blender/preview.py` 與 `watch_scene.py` 已不存在，改用 Blender 命令列算圖後目視檢查。
- `/flush`、`/remember`、`/dream` 只屬於 Grok。

## 舊文件

下列文件描述的是已移除的舊專案，只能查歷史，不能當現況：

- `docs/ARCHITECTURE.md`
- `docs/ASSET_PIPELINE_SPEC.md`、`docs/ASSET_PRODUCTION_PLAYBOOK.md` 中的舊工具指令
- `docs/ART_ASSET_INVENTORY.md` 中的 3D 完成狀態

## 文件規則

- `docs/DEVELOPMENT_STATUS.md` 與 `docs/TEST_MATRIX.md` 只寫現況，直接改寫，不累加歷程。
- 驗收截圖與過程紀錄不進倉庫，做過什麼寫在 git 提交訊息。
- 不寫使用者名稱、信箱與個人路徑。

## 第一個里程碑

一座直徑約 200 m 的主島加一座探索島，驗證走、跳、飛、懸停、降落與手機幀率。通過後才加建造、挖地、存檔、生態與故事。

GDD 的初始測試值：

| 項目 | 數值 |
|---|---|
| 主島直徑 | 150～300 m |
| 島與島的飛行時間 | 20～60 秒 |
| 慢走、奔跑 | 2～3.5、4.5～6 m/s |
| 跳躍高度 | 1.2～1.8 m |
| 閉翼、開翼、推進 | 3～5、8～12、12～18 m/s |
| 效能 | 中階 Android 穩定 30 FPS |

## 依任務讀取 skill

`.agents/skills/` 不會自動載入。開始該類工作前先讀對應的 `SKILL.md`。

| 工作 | 讀取 |
|---|---|
| 3D 場景與相機 | `godot-3d-essentials`、`camera-systems` |
| 光影、材質、水墨著色器 | `godot-3d-lighting`、`godot-3d-materials`、`godot-shaders` |
| 移動、飛行、碰撞 | `godot-physics`、`input-systems`、`game-feel` |
| 地形、島嶼、動線 | `procedural-gen`、`level-design` |
| 串流、LOD、幀率 | `performance-optimization`、`godot-platform-mobile` |
| 3D 資產與動畫 | `blender-lpm-skill`、`ai-3d-animator-skill`、`create-game-assets`、`godot-animation` |
| 生物與生態 | `game-ai` |
| 建造、採集、背包 | `survival-crafting`、`godot-inventory-system` |
| 存檔 | `save-systems`、`godot-resources` |
| 介面 | `game-ui-ux`、`godot-ui-control` |
| 故事 | `dialogue-systems` |
| 音訊 | `audio-design`、`godot-audio` |
| GDScript 結構 | `godot-gdscript`、`godot-nodes-scenes`、`godot-signals-groups` |
| 測試、截圖、匯出 | `godot-gdscript-headless-testing`、`godot-agent-vision`、`godot-export` |

## 驗證

- `D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe --headless --path game --import --quit`
- `powershell -File tools\verification\verify-scripts.ps1`
- `build_apk.bat` 產生 `build\android\driftlight_isles_debug.apk`
