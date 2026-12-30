# AGENTS.md — 《浮光群島》 Driftlight Isles 專案規則

本檔案由 Grok Build 每個工作階段自動載入。以下規則優先於任何內部記憶或推測。

## 專案概述

Low-poly 3D 浮空群島探索／自由建造遊戲，第三人稱，Android 優先。
引擎：Godot 4.7.2（GDScript）；資產：Blender → glTF (.glb)。

## 開發環境（絕對路徑，不得改動）

| 工具 | 路徑 |
|---|---|
| Godot CLI（headless 驗證用 console build） | `D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe` |
| Godot GUI（開發用） | `D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64.exe` |
| Android Studio | `D:\Android\Android Studio` |
| Android SDK / NDK | `D:\Android\Sdk` |
| AVD | `D:\Android\avd\Medium_Phone.avd` |
| Blender | `D:\Blender\blender-4.5.16-windows-x64\blender.exe`（4.5.16 LTS） |
| Grok 專案根 | `D:\DriftlightIsles` |
| Godot 專案根（project.godot 所在） | `D:\DriftlightIsles\game` |

## 規格唯一正式依據（最高優先級）

1. `docs/GDD/` = **GDD v2.4（第一階段封存規格）**：15 章（`docs/GDD/docs/00_VISION.md` ~ `14_*`）＋ `docs/GDD/docs/decisions/` 的 451 項已確認決策。
   - 實作任何系統前，**必須先讀對應章節**。
   - GDD 與程式碼衝突時，**以 GDD 為準**，並在 `docs/DECISIONS.md` 記錄處理。
2. `docs/Stage2/` = 第二階段世界編年與設定細化。
   - **未經使用者核准的內容不得視為正史、不得寫入遊戲**（文明名稱、年代、事件因果皆不得實作）。
3. GDD 是規格的唯一正式依據。**不得因「記憶中有另一個版本」而偏離**；Grok workspace memory（`~/.grok/memory`）只用於跨工作階段的開發上下文，不是規格來源。

## 四種記憶紀律

| 類型 | 存放位置 | 更新時機 |
|---|---|---|
| 企劃記憶 | `docs/GDD/` + `docs/Stage2/`（僅核准部分） | 僅使用者核准後由人主導更新 |
| 架構記憶 | `docs/ARCHITECTURE.md` + 程式碼本體 | 每次架構級變更 |
| 開發記憶 | `docs/DEVELOPMENT_STATUS.md`（只寫現況，歷程看 git 提交） | 現況改變時直接改寫，不累加 |
| 驗收記憶 | `docs/TEST_MATRIX.md`（只留最新結果） | 測試結果改變時直接改寫，不累加 |

## 開發流程強制規則

1. **必讀規格與 Skills**：接手任務先讀 GDD 相關章節、`docs/DEVELOPMENT_STATUS.md`，以及全域 `%USERPROFILE%\.gemini\config\skills\first-principles\SKILL.md`（第一性原理拆解）。
2. **小步前進**：一次只完成一個可驗證功能，不混入無關重構。
3. **完成定義（Definition of Done）**，全部滿足才能標記「完成」：
   - GDScript parse 檢查通過：`powershell -File tools\verification\verify-scripts.ps1`
   - 專案匯入無錯誤：`D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe --headless --path game --import --quit`
   - 相關 `game/tests/` 測試通過
   - 已更新 `docs/DEVELOPMENT_STATUS.md` 與 `docs/TEST_MATRIX.md`
   - 飛行手感、碰撞視覺結果、Android 實際幀率屬**主觀／實機項目**：未經遊戲執行或裝置測試驗證的功能只能標記「部分完成（未驗證）」，**不得**標記完成。
4. **不得擅自修改 GDD 或正史**。設計變更需使用者核准，核准後寫入 `docs/DECISIONS.md`（日期、原因、影響範圍）。
5. 驗證一律使用上述 console build；headless 產生的 `.godot/` 不進 git。

## 記憶體使用規範（Grok Build memory，已啟用）

- 階段結束用 `/flush` 固化作法與決策上下文；重要事實用 `/remember`。
- 定期 `/dream` 整理記憶主題。
- workspace memory 與此 git repo 綁定（worktree 之間共享）。

## Godot 專案慣例

- 專案根：`game/`；場景 `game/scenes/`、腳本 `game/scripts/`、資源 `game/resources/`、測試 `game/tests/`
- 命名：場景／腳本 `snake_case`，`class_name` 用 PascalCase，常數 UPPER_SNAKE
- 目標平台：Android（GL Compatibility）優先；Windows 桌面版僅用於快速驗證
- 資產管線：Blender 製作 → 匯出 glTF 2.0 (`.glb`) 至 `game/assets/`；低多邊形風格，單位公尺，紋理自帶
- Android 匯出前需安裝 export templates（Editor → Manage Export Templates，首次會從 D:\Godot 下載）

## 回應語言

使用者以繁體中文溝通；回覆、程式註釋、文件一律使用繁體中文。

## Blender 製作與驗收（長期適用）

- 使用者負責創意與美感，代理負責技術、測試與回退。每次先讀 docs/BLENDER_WORKFLOW.md。正式建模、複雜模擬或批次前先做小樣，確認視覺及資源。長時間全片渲染須另取得使用者明確確認，禁止拆批繞過。
- 維持完整三維世界及獨立可用的資產。依空間分區連結、按需載入；禁止依單一鏡頭刪除背面、破壞原件。分開管理模型、材質、場景、燈光、動畫、攝影機、渲染、後期、聲音，依賴使用相對路徑。共用網格、材質、動作、實例及烘焙快取。只重算受影響模組及缺損幀。
- 動工前檢查 RAM、顯存、磁碟與其他工作，重型工作同時限一個。按實測估算峰值，不足先縮小樣本、分區或暫停，不關閉其他程式。管理面數、貼圖、修改器、毛髮、粒子與模擬成本，警示不等於美術限制。
- 互動製作時用 tools/blender/watch_scene.py 監看當次 .blend，批次產出和每次重要變更後必跑 tools/blender/preview.py 指定工程。未通過禁止交付、匯出或擴大。比較前版，異常先定位；所有最佳化均須同條件畫面及效能前後比對，不自動降畫質或刪資產。
- 版本化保存原始素材與可回退工程，僅整理確認可再生且無引用的暫存。遇通用問題更新規則、檢查及回歸測試，不擴充無關工具。
