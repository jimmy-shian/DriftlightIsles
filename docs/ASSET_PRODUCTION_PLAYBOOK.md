# 《浮光群島》3D 美術資產製作與驗證操作手冊（Playbook v3）

> 本手冊永久記錄經驗證之離線 CLI／API 3D 美術製作流程，對應 [ASSET_PIPELINE_SPEC.md](ASSET_PIPELINE_SPEC.md)、ASSET_REINVENTORY.md 與 [ARCHITECTURE.md](ARCHITECTURE.md)。全程採程式化與 CLI 執行，不依賴互動式瀏覽器點選操作。

---

## 1. 總覽與工具鏈路徑（固定環境）

```text
[外部 CC0 資產 (API/ZIP)] ────┐
                               ▼
[Three.js CLI 程序化生成] ⇄ [Blender 4.5.16 雕刻／加工／灰模] ──► [GLB / glTF 2.0] ──► [Godot 4.7.2 GL Compatibility]
 (tools/asset_studio/)        (tools/asset_pipeline/, tools/blender/)    (schema v3)        (UnifiedAssetLoader / 驗證)
```

| 工具 | 固定路徑 | 用途 |
|---|---|---|
| Python 虛擬環境 | `%USERPROFILE%\venv\Scripts\python.exe` | 紋理繪製、中繼資料檢查、體積統計、GPT-6.2 審查呼叫 |
| Node.js / npm | `tools\asset_studio\`（本機離線 `node_modules`） | Three.js 程序化幾何與 JSON v3 預設批次匯出 |
| Blender CLI | `D:\Blender\blender-4.5.16-windows-x64\blender.exe` | 角色與生物雕刻、外部 CC0 改編、骨架／動畫保留、灰模與線框渲染 |
| Godot Console CLI | `D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe` | 資源匯入、無頭語法與合約測試、Windows GL Compatibility 實景截圖 |
| 獨立視覺審查 CLI | `tools\codex_bridge.py` | 呼叫獨立 GPT-6.2 Sol High 進行兩階段審查（灰模 → 實景對照） |

---

## 2. 專案紅線與命名／目錄紀律

1. **禁止瀏覽器手工操作**：下載、生成、轉檔、灰模截圖、Godot 測試與視覺審查一律使用 API 或 CLI 腳本。
2. **正式規格不可篡改**：嚴禁修改 `docs/GDD/`，亦不得將未核准之 `docs/Stage2/` 寫入遊戲。
3. **隔離驗證後再替換**：新資產與角色重構先輸出至 `assets/generated_candidates/<pack>/` 與隔離測試目錄，經灰模、實景與審查核准後才遷入正式 `game/assets/`。
4. **防覆蓋鎖定**：凡經 Blender 加工或雕刻之 `.blend` 旁必附 `<name>.lock.json`（含 `"edited_in_blender": true`），批次腳本須透過 `exchange_schema.can_overwrite_target()` 檢查，避免 Three.js 重新匯出覆蓋成果。
5. **Stage A 契約**：任何 GLB `extras` 與 Godot 3D 節點嚴禁寫入 `object_id`。
6. **Android 零額外執行依賴**：Three.js、Node.js 與瀏覽器只於開發期使用，絕不納入 Android 匯出依賴。
7. **程式碼規範**：所有專案程式碼與腳本禁止文字註解；共用邏輯收斂至單一模組（如 `exchange_schema.py`、`unified_asset_loader.gd`）。

---

## 3. 四條標準製作路徑（可依物件特性混用）

### 路徑 A：Three.js 程序化建模與參數化變體（適合家具、器皿、建築、地形與規則有機體）

1. 在 `tools/asset_studio/src/core/` 複用幾何核心：
   - `loft.js`（沿曲線掃掠放樣）
   - `sdf_mesh.js`（3D Surface Nets 隱式曲面＋切角與 Taubin 平滑）
   - `mesh_ops.js`（Lathe／Tube／Extrude 與索引頂點焊接 `weldIndexedGeometry`）
   - `glb_exporter.js`（標準 glTF 2.0 匯出與 schema v3 檢查）
2. 在 `tools/asset_studio/src/generators/<category>/` 實作生成器，於 `tools/asset_studio/presets/<asset_id>.json` 定義版本化參數與 `seed`。
3. 執行離線批次匯出至 `assets/generated_candidates/threejs_raw/`：
   ```powershell
   Push-Location D:\DriftlightIsles\tools\asset_studio
   npm run build:studio
   npm run export:all
   Pop-Location
   ```
4. 雙向傳入 Blender 進一步加工（若不需 Blender 加工可直接進入路徑 D）：
   ```powershell
   D:\Blender\blender-4.5.16-windows-x64\blender.exe -b --python D:\DriftlightIsles\tools\asset_pipeline\blender_bridge.py -- --input <threejs_raw.glb> --output <target.glb> --blend <master.blend>
   ```

### 路徑 B：免費商用外部 CC0 資產引入與風格改編（適合自然樹石、村莊建材、帶骨架動畫生物）

1. 以腳本下載或解包合法 CC0 來源至 `assets/external_raw/<vendor>/<pack>/`，保留未修改原始檔，並強制產生 `LICENSE.txt` 與含 SHA-256 之 `PROVENANCE.json`：
   ```powershell
   & "$env:USERPROFILE\venv\Scripts\python.exe" D:\DriftlightIsles\tools\asset_pipeline\fetch_external_cc0.py
   & "$env:USERPROFILE\venv\Scripts\python.exe" D:\DriftlightIsles\tools\asset_pipeline\ingest_megakits.py
   ```
2. 禁止直接將外部貼圖或未規範模型丟進遊戲；須經 Blender 改編腳本（如 `adapt_creatures.py`、`adapt_style_probe_env.py`）：
   - 校正尺度（`+Y` 朝上、`-Z` 朝前、單位公尺、`Y=0` 接地，以 `1.65 m` 旅人為基準；帶骨架模型於根節點套用縮放以完整保留動畫）。
   - 將材質槽映射為 `sb_*`（如 `sb_fox_main`、`sb_wood_warm`、`sb_foliage_leaf`），樹冠轉移球面柔光法線，風動權重移至 `UV1.x` 並烘焙明亮乾淨 `COLOR_0`。
   - 依行動端預算將貼圖降規至 `512 px`／`1024 px`，靜態高面數物件同步輸出 `_lod1.glb`。
   - 寫出 `.blend` 母檔與 `.lock.json` 防覆蓋鎖。

### 路徑 C：Blender 原創角色與重點有機體雕刻（如《旅人》角色與專屬奇幻物件）

1. **先量測概念圖比例**：針對 `docs/Player and Storys/` 或核准概念圖先做像素比例量測（頭寬高比、頸領收束比、披風展開比、光環尺寸），不憑空以基礎球體／圓錐拼裝。
2. **實體立體構造優先**：頭巾邊緣厚度、內凹臉部平面、頭巾布褶、頸領包覆與內頸窩防穿幫結構、肩披滾邊與配件皆以真實 3D 拓撲塑造，不依賴平面貼圖假裝立體感。
3. **2× 超取樣繪製共用圖集**：紋理腳本（如 `paint_player_traveler_v2.py`）於 2× 解析度繪製柔和手繪水彩質感與細緻刺繡，再以 LANCZOS 降採樣至 `1024×1024`。
4. **嚴守骨架與遊戲合約**：旅人須完整保留 5 個 `MeshInstance3D`（`TravelerBody`、`LeftFoot`、`RightFoot`、`Halo`、`Sparkles`）、9 根骨骼名稱、`2500..5500` 三角形預算、`UV2`（布料動態與自發光遮罩）與單一圖集材質槽。
5. 存檔母檔至 `assets/blender/<pack>/` 並寫入 `.lock.json`，候選輸出至 `assets/generated_candidates/<pack>/`。

### 路徑 D：Godot 4.7.2 統一載入、著色器綁定與隔離驗證

1. 使用 `game/scripts/world/unified_asset_loader.gd`（`UnifiedAssetLoader`）載入一般環境／物件／生物 GLB，自動依 `sb_*` 槽名套用 Storybook 柔光著色器並保留原 GLB 貼圖、頂點色與骨骼動畫；旅人沿用 `traveler_appearance.gd` 與 `traveler_costume.gdshader`。
2. 建立隔離展示場景（如 `game/scenes/slices/style_probe_v2_showcase.tscn`、`traveler_v2_showcase.tscn`），在不更動 `driftlight_world.tscn` 的前提下進行多角度、姿態與標準／低畫質實景驗證。

---

## 4. 四道強制驗收關卡（未全部通過不得遷入正式目錄）

### 關卡 1：GLB Schema v3 與契約稽核
```powershell
& "$env:USERPROFILE\venv\Scripts\python.exe" -c "import sys; sys.path.insert(0, r'D:\DriftlightIsles\tools\asset_pipeline'); import exchange_schema; print(exchange_schema.inspect_glb(r'<path_to.glb>'))"
```
確認：`+Y` 朝上、`-Z` 朝前、`minY ≈ 0`、零 NaN、零 `object_id`、面數與骨架數符合預算。

### 關卡 2：無貼圖灰模＋線框六視角檢查（角色另加頭頸特寫）
```powershell
D:\Blender\blender-4.5.16-windows-x64\blender.exe -b --python D:\DriftlightIsles\tools\asset_pipeline\render_clay_sheet.py -- --input <path_to.glb> --out-dir <clay_out_dir>
```
**先看灰模與線框，再看貼圖**：若在純灰模狀態下輪廓僵硬、像基礎幾何拼貼、或角色頭型與脖子連接區域不夠柔和可愛，必須先回 Blender 修改拓撲，不可靠貼圖遮醜。

### 關卡 3：Godot 語法、匯入、GL Compatibility 實景與分項體積報表
```powershell
powershell -File D:\DriftlightIsles\tools\verification\verify-scripts.ps1
D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe --headless --path D:\DriftlightIsles\game --import --quit
D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe --path D:\DriftlightIsles\game --rendering-driver opengl3 --script res://tests/<test_gl_script>.gd
& "$env:USERPROFILE\venv\Scripts\python.exe" D:\DriftlightIsles\tools\asset_pipeline\run_style_probe_v2_metrics.py
```
分項體積統計必須分別列示：生成程式、JSON 參數、Three.js 原始 GLB、最終遊戲 GLB、共用降規貼圖、估算 APK Deflate 增量、離線耗時、幾何規模與 Godot 執行成本（Draw Calls／Primitives／VRAM／Static RAM）。實機幀率未上實體 Android 裝置前一律標示「未驗證」。

### 關卡 4：獨立 GPT-6.2 Sol High 兩階段 CLI 視覺審查
```powershell
& "$env:USERPROFILE\venv\Scripts\python.exe" D:\DriftlightIsles\tools\codex_bridge.py --prompt-file <prompt.txt> --images <clay_and_live_pngs...>
```
- **Pass 1**：僅附灰模與線框（角色加附頭頸特寫與官方三視圖參考），獨立批判形體、比例與接縫。
- **Pass 2**：同一會話續傳 Godot GL 實景圖（含舊版對照、動態姿態與同框比例），給出 0–100 分與 P0／P1 清單；凡有 P0 必當場返工重測。

---

## 5. 階段收尾記憶更新

每次完成資產套件或重點角色重構後，依序更新：
1. `docs/DEVELOPMENT_STATUS.md`（進度與已驗證／未驗證清單）
2. `docs/TEST_MATRIX.md`（測試指令、通過項次、Draw Calls／Primitives／記憶體實測）
3. `docs/ARCHITECTURE.md`（若有管線或載入架構級變更）
