# 《浮光群島》統一 3D 美術資產製作與交換管線規格（v3）

> 具體 CLI 操作指令、四條製作路徑與四道強制驗收關卡請見永久操作手冊 [ASSET_PRODUCTION_PLAYBOOK.md](ASSET_PRODUCTION_PLAYBOOK.md)。

## 1. 總體架構

```text
[外部 CC0 模型] ────────┐
                        ▼
[Three.js Asset Studio] ⇄ [Blender 4.5 加工與灰模驗證] ──► [標準 GLB / glTF 2.0] ──► [Godot 4.7.2 UnifiedAssetLoader]
 (程序化生成/參數/預覽)     (雕刻/拓撲/UV/骨架/動畫/降規)        (零 object_id)            (Storybook Shader/碰撞/LOD)
```

- **Three.js 定位**：僅為開發期本機離線程序化建模與資產管理工作室（`tools/asset_studio/`），不將瀏覽器、Node.js 或 Three.js 納入正式 Android 遊戲依賴。
- **Blender 定位**：承接 Three.js 生成物與外部 CC0 模型，負責有機形體雕刻、拓撲整理、樹冠球面法線轉移、貼圖尺寸降規、骨架權重與 12 段動畫保留、零件拆分與無貼圖灰模六視角驗收。
- **Godot 定位**：唯一正式遊戲引擎；合格的 Three.js GLB、Blender 加工 GLB 或外部改編 GLB 皆可透過同一套 `UnifiedAssetLoader` 匯入並映射至既有 Storybook 柔光著色器。
- **執行期程序化物件**：動態地形塑形（`TerrainSculptSystem`）、動態流體與結冰（`DynamicFluidVisual`）、可變跨度光橋（`IslandCoreSystem`）與可自由切割建築（`BuildingVisualRenderer`）維持 Godot 原生 `ArrayMesh` 實作，並共用 JSON 參數與 Seed 規則。

---

## 2. 模組化目錄分工（區分原始、生成、可編輯、共用與正式資產）

| 目錄 | 職責分類 | 保護／版本規則 |
|---|---|---|
| `assets/external_raw/<vendor>/<pack>/` | **未修改原始外部資產** | 必含 `LICENSE.txt` 與 `PROVENANCE.json`（來源 URL、授權、下載時間、SHA-256），永不就地改寫 |
| `tools/asset_studio/` | **Three.js 離線程序化工作室與生成器** | 採 `src/core/`（noise／loft／sdf_mesh／mesh_ops）＋`src/generators/{nature,architecture,props}/`＋`presets/*.json`（schema v3，含 seed 與 generator_version）＋`cli/{export_all,serve_studio}.mjs` |
| `tools/asset_pipeline/` | **統一管線與驗證工具** | `fetch_external_cc0.py`、`ingest_megakits.py`、`exchange_schema.py`、`blender_bridge.py`、`render_clay_sheet.py`、`adapt_creatures.py`、`adapt_style_probe_env.py`、`metrics_report.py` |
| `assets/blender/<pack>/` | **Blender 可編輯母檔** | 每件經 Blender 編輯之 `.blend` 旁附 `.lock.json`（`edited_in_blender: true`），防止 Three.js 重新匯出覆蓋人工或自動加工成果 |
| `assets/art_masters/textures_3d/` | **原始手繪共用貼圖母檔** | 保留高解析度母圖，輸出至遊戲前依裝置預算降規 |
| `assets/generated_candidates/{threejs_raw,blender_processed,clay_sheets}/` | **中繼候選與灰模驗收產物** | 供 Three.js Asset Studio 載入比對、Blender 加工與灰模審查，不直接進遊戲 |
| `game/assets/style_probe_v2/` | **Style Probe v2 展示資產（待核准）** | 隔離主世界驗證；核准後依同規格遷入正式 `game/assets/stylized_kit/` |

---

## 3. 統一模型交換規格（`SCHEMA_VERSION = 3`）

所有在 Three.js、Blender、外部改編與 Godot 之間交換的 `.glb` 皆由 `tools/asset_pipeline/exchange_schema.py` 強制檢查：

1. **座標與尺度**：右手座標 `+Y` 朝上、`-Z` 朝前、單位公尺（m）；物件底部幾何中心接地於 `(0, 0, 0)`；角色錨點為 1.65 m 旅人。
2. **命名規範**：`asset_id` 採 `<category>_<name>` `snake_case`（如 `creature_ember_fox`、`arch_thatch_cottage`、`decor_morning_dew_tea`）；零件節點採 PascalCase（如 `ThatchRoof`、`DoorAssembly`、`TableFrame`）。
3. **材質槽契約**：統一使用 `sb_*` 前綴槽名（`sb_wood*`、`sb_thatch*`、`sb_plaster*`、`sb_stone*`、`sb_foliage*`、`sb_glaze*`、`sb_fox*`、`sb_window_glow*`、`sb_vertex_soft`），由 Godot `UnifiedAssetLoader` 自動綁定對應 Storybook 著色器並保留原 GLB 貼圖與頂點色 `COLOR_0`。
4. **骨架與動畫**：保留完整 `Skin`、骨骼命名與 `AnimationPlayer` 動畫軌（如赤狐 12 段動作），縮放一律於根節點套用且不破壞骨架權重。
5. **可編輯零件階層與碰撞**：建築與可組合家具保留獨立子節點（例如屋頂、牆體、門窗、煙囪、桌面、抽屜、爐台），並於中繼資料記錄 `editable_parts` 與 `collision_mode`（`convex`／`trimesh`／`capsule`／`none`），支援未來拆解、移動與切割玩法。
6. **LOD 策略**：靜態高面數物件（如樹、屋、岩、工作台）同步輸出 `_lod1.glb`；場地草花石板採 `MultiMeshInstance3D` 實例化；無物件時 0 draw call，探索島 >250 m 0 draw call。
7. **Stage A 紅線**：嚴禁任何 GLB `extras` 或 Godot 3D 節點帶入 `object_id` 鍵值，`exchange_schema.inspect_glb()` 與 Godot `UnifiedAssetLoader` 雙重強制檢查。
8. **防覆蓋鎖定**：`can_overwrite_target()` 檢查 `.lock.json`，標記 `edited_in_blender: true` 之資產禁止被 `threejs_raw` 批次腳本覆寫。

---

## 4. 雙向交換流程

- **Three.js → Blender**：Three.js Asset Studio 透過 `GLTFExporter` 或 `npm run export:all` 匯出 `assets/generated_candidates/threejs_raw/<id>.glb` ＋ `<id>.threejs_meta.json`；Blender 透過 `blender_bridge.py` 匯入加工、存檔 `.blend` 與 `.lock.json` 後輸出至 `blender_processed/` 與 `game/assets/`。
- **Blender → Three.js Asset Studio**：本機離線伺服器 `tools/asset_studio/cli/serve_studio.mjs` 直接掛載 `/assets/` 與 `/game_assets/`，Blender 加工或外部改編完成的 `.glb` 可即時載入 Three.js Asset Studio 檢視灰模、Wireframe、規格統計，並與原程序化模型並列比較（不需反向還原回生成器程式碼）。

---

## 5. 資產體積與效能分項統計規則

由 `tools/asset_pipeline/metrics_report.py` 獨立統計並輸出報表，絕不將數 KB 生成程式與最終資產體積混為一談：

1. 生成程式大小（KB）
2. JSON 參數檔大小（KB）
3. Three.js 原始 GLB 大小（KB）
4. 最終遊戲 GLB 大小（KB）
5. 共用貼圖大小（KB，依 512 px／1024 px 行動端降規後實測）
6. 估算 APK 壓縮增量（Deflate KB）
7. 離線生成耗時（ms）
8. 幾何規模（三角形數、頂點數、材質槽數、骨架／動畫數）
9. Godot GL Compatibility 實景執行成本（Draw Calls、Primitives、Static／Video Memory；目標中階 Android 穩定 30 FPS，實機項目未上真機前標註「未驗證」）
