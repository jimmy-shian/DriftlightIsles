---
title: 浮光群島｜音樂素材、Godot、Blender、MCP 與 Android Skills 工程工具索引
project: Floating Islands / 浮光群島
version: 1.0.0
updated: 2026-11-08
status: 已查找參考網址與候選工作流程；尚未安裝連線／執行
coverage: Q386, Q389, Q393-Q403 and subsequent MCP/Blender supplement
language: zh-TW
---

# 第十三章附錄｜美術／配樂／Blender／Godot／MCP／Android Skills 工具鏈

> **用途**：供 Coding Agent 及美術製作流程查找可核對的來源、安裝方式、安全限制與交付驗收。列入本表的 URL 已檢索相應專案或官方介紹，但**未安裝、未執行、未驗證與目前 Godot／Blender／Android SDK 版本相容**；第三方服務價格、API、授權可能改變，使用前再次查最新版。**MCP 是開發工具，不是遊戲玩家或 APK 的必要執行依賴。**

## 1. 先看：推薦工具分類與優先順序

| 優先 | 類別 | 核實參考連結 | 推薦用途與判定 |
|---:|---|---|---|
| P0 | Blender 官方 | [Blender](https://www.blender.org/)；[Blender 手冊](https://docs.blender.org/manual/en/latest/) | Low Poly 3D、共用骨架／動畫、材質／模型原始檔；**穩定可重現的批次腳本優先於不可追蹤的AI操作** |
| P0 | Blender glTF 匯出 | [Blender 5.1 glTF 2.0 手冊](https://docs.blender.org/manual/zh-hant/5.1/addons/import_export/scene_gltf2.html) | 將低多邊形模型、貼圖、骨架與動作匯出 `.glb`／`.gltf` 給 Godot；選擇與本機版本相符的手冊 |
| P0 | Godot 官方動畫 | [AnimationTree](https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html) | 動作狀態轉場、群體共用語意與個別適配；內容規格見 `../12_ART_AUDIO.md` |
| P0 | Godot 官方音訊 | [Audio Buses](https://docs.godotengine.org/en/stable/tutorials/audio/audio_buses.html)；[AudioStreamPlayer3D](https://docs.godotengine.org/en/stable/classes/class_audiostreamplayer3d.html) | `Music/Ambience/SFX/UI` 分流、音量、3D環境聲，手機背景與音訊焦點另驗證 |
| P0 | Godot 官方資源包 | [PCK／ZIP 與修補](https://docs.godotengine.org/en/stable/tutorials/export/exporting_pcks.html) | 新增地區／故事／美術／音樂內容；**資源包可含腳本，不是天然沙箱** |
| P0 | Godot 官方 Android | [Exporting for Android](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html) | 匯出APK／AAB、SDK/JDK與簽署、原型建置；以對應穩定Godot版本文件為準 |
| P0 | Android 官方 Skills | [android/skills GitHub](https://github.com/android/skills) | AI Agent 的 `SKILL.md` 專用知識與流程，**是 Skills，不是 MCP server** |
| P0 | Android Studio MCP | [Android Studio 新增 MCP 伺服器](https://developer.android.com/studio/gemini/add-mcp-server) | Android Studio Agent 可連接部分 MCP；目前官方文件說明**不支援 `stdio` MCP**，須確認各伺服器 HTTP 方式是否支援 |
| P0 | Android 效能工具 | [Android Studio Profiler](https://developer.android.com/studio/profile) | CPU/RAM/電池／卡頓量測，對照4／3／3工作排程與30FPS原型目標 |
| P1 | Blender 第三方 MCP | [ahujasid/mcp-for-blender](https://github.com/ahujasid/mcp-for-blender) | AI 透過 MCP 操作 Blender 場景／物件／材質／Python；**非 Blender 官方，預設應限制權限** |
| P1 | Godot 社群 MCP | [Godot Editor MCP（Godot Asset Library）](https://godotengine.org/asset-library/asset/5434) | 社群外掛：編輯器場景、節點、腳本、測試、執行期檢視；非 Godot 官方內建 MCP，安裝前核對插件版本與範圍 |
| P1 | Godot 另一社群 MCP | [Funplay MCP for Godot](https://store.godotengine.org/asset/funplay/funplay-godot-mcp/) | 編輯器內本機伺服器與局部路徑控制；與上一候選**擇一試用**以降低衝突，非兩者皆必裝 |
| P1 | GitHub 官方 MCP | [github/github-mcp-server](https://github.com/github/github-mcp-server)；[伺服器安全／唯讀設定](https://github.com/github/github-mcp-server/blob/main/docs/server-configuration.md) | 閱讀 repository、issues、PR；初期以唯讀／限制權限為原則，寫入及合併需審查 |
| P1 | MCP 參考檔案工具 | [Filesystem MCP](https://github.com/modelcontextprotocol/servers/blob/main/src/filesystem/README.md) | 可限制**唯一工作目錄**／開唯讀模式，適合檢查與產生素材清單；官方參考實作不等同正式生產安全保證 |
| P1 | Android ADB 操作 MCP（第三方） | [iksnerd/adb-mcp](https://github.com/iksnerd/adb-mcp)；[qalvinahmad/android-mcp](https://github.com/qalvinahmad/android-mcp) | 在測試用模擬器／手機操作點擊、滑動、擷取螢幕、讀 logcat；可高權限操縱設備，**不可接含私人資料的日常手機或任意執行清資料命令** |
| P1 | Playwright MCP（Microsoft） | [Playwright MCP](https://github.com/microsoft/playwright/blob/main/docs/src/getting-started-mcp.md) | AI 操作**網頁與測試網站 UI**，適合檢查文件／素材授權頁及開發者後台流程；不可代替遊戲內3D畫面或Android原生觸控測試 |
| P2 | MCP 官方規格與註冊表 | [MCP Documentation](https://modelcontextprotocol.io/)；[MCP Registry](https://registry.modelcontextprotocol.io/) | 查找介面、伺服器來源與維護狀態；註冊表收錄不保證安全 |

### 1.1 注意 MCP 客戶端的實際差異

- **Claude Code、Codex、Cursor**：可透過各自支援的 MCP 本機 `stdio` 啟動第三方 Blender／Godot 伺服器；實際參數須參照各自官方與外掛 README，不能把不同客戶端的 `mcp.json` 視為通用。
- **Android Studio（Gemini）**：官方 MCP 文件的連線支援有額外限制，列出 HTTP 方案且說明 `stdio` 不支援，因此本機 Blender MCP **不是直接複製一份 `uvx` 設定就能在 Android Studio 裡執行**。Android Studio 使用不受信任第三方 MCP 需自有合法中介或改用有適合傳輸的方案，不能任意對公網開埠。
- **Blender MCP 版本**：`mcp-for-blender` 為維護中的專案包名，過去可能看到 `blender-mcp` 舊教學；以當下主倉庫 README 與發行版本為準，不直接混用新舊安裝指令。

## 2. 建議的資產製作鏈（先決定誰能改什麼）

| 階段 | 輸入 | 合適工具／MCP | 輸出與人工驗收 |
|---|---|---|---|
| A. 風格基準 | 世界規格、角色／植物／古蹟輪廓要求 | Blender及手工原型；Blender MCP 僅輔助 | `.blend` 原始檔、單位／朝向、原點、材質規格，色彩與來源確認 |
| B. 生物共用動畫 | 第九章的規則式行為＋Q389共用模組 | Blender 骨架／Action；Godot AnimationTree | 類別動畫接口、species profile、骨架轉接；不增加AI人格或改生態規則 |
| C. 匯出與匯入 | 審核後模型／動畫／貼圖 | Blender glTF 2.0／GLB；Godot 編輯器／社群 Godot MCP | `.glb` 等引擎可匯入資源、比例／法線／動作名稱驗證；不覆蓋原件 |
| D. 配樂與音效 | 合法免費／自行生成，授權憑證 | Godot Audio Buses、MusicCatalog／本機音源；可用 Python 清單工具 | `track_id` 與播放策略、來源及署名、無網路可播放、缺曲回退 |
| E. 內容包 | 模型＋動畫＋音樂＋故事事件ID | Godot PCK／ZIP 匯出與受控資源登錄 | 簽章／hash／version檢查、缺資源fallback、不含玩家無授權任意可執行腳本 |
| F. 確認與原型測試 | Godot場景、受控資源包 | Godot社群MCP可輔助跑編輯器、Android Studio／ADB／Profiler | 可重現的Godot/Android量測、失敗原因、`PASS/FAIL/BLOCKED`，不用演示截圖當效能證據 |

**重要界線**：Blender MCP／Godot MCP 可在「開發階段」操控編輯器，不應自動改寫 GDD 已定稿的世界生態、命名生物唯一ID、故事事件完成或玩家存檔。開發原件必須受 Git/備份保護；生成素材只能先放入候選／review 路徑，經核對才併入正式素材庫。

## 3. Blender 與 Godot MCP 工作方式與安全關卡

### 3.1 Blender MCP（第三方）

- [原始專案與安裝說明](https://github.com/ahujasid/mcp-for-blender)／[安裝檢查與資料政策](https://github.com/ahujasid/mcp-for-blender/blob/main/README.md)。目前 README 支援以 `uvx mcp-for-blender` 供多種 MCP 客戶端啟動，另需 Blender add-on 的本機連線啟動；以當次專案 README 版本為準。
- **嚴格限制**：能操作物件並執行 Blender Python，等同高權限腳本操作。原件先複製到測試資料夾；先讀場景、提出變更列表，確認後批次建立／修改；需保留源檔與匯出結果。
- 優先啟用專案提供的 safe mode（若現行版本支援 `BLENDER_MCP_SAFE_MODE=1`），但**安全模式不能取代作業系統檔案權限／沙箱**；預設只綁定 localhost，不把無驗證的遠端 Python 操作介面暴露公網。
- 現行專案對 telemetry 的設定請檢查其 README／Terms；不假定舊版預設與新版相同，輸出原始圖、私人模型或機密素材前先檢查外部資料流。
- 推薦任務：批次建立 5 種低多邊形樹幹、檢查尺寸與原點、為三類魚群建立通用游泳動作示例、匯出GLB前列出所有物件及材質。**不是**要求AI從頭操縱 Blender 製作整款遊戲而不經檢查。

### 3.2 Godot Editor MCP（社群）

- 候選一：[Godot Editor MCP（Asset Library）](https://godotengine.org/asset-library/asset/5434)，描述可以連動當前場景及 Godot 編輯器、節點、Script、執行測試。候選二：[Funplay Godot MCP](https://store.godotengine.org/asset/funplay/funplay-godot-mcp/)。**僅挑一個維護活躍且版本相容的先進行沙盒測試**。
- 推薦初階權限：`get_scene_tree`、`list_nodes`、`inspect_resource`、`run_tests` 等讀取／測試能力；真的建立節點或改腳本前，先審查變更 diff 並保有 git commit。上述工具名只是**概念示意**，不保證某個伺服器有完全相同命名。
- 安裝外掛前先核對 Godot 版本、license、維護活躍度與檔案存取範圍；正式世界存檔及簽署金鑰不得交給不可信的 MCP 工具。

### 3.3 GitHub MCP、Filesystem MCP、一般操作工具

- GitHub MCP 初期用來查詢 issue/PR、版本、CI與文件；[官方唯讀模式](https://github.com/github/github-mcp-server/blob/main/docs/server-configuration.md)可約束工具不修改 GitHub 資料。需要 PR 與 commit 寫入時，改用最小必要權限及人工審核。
- [Filesystem MCP](https://github.com/modelcontextprotocol/servers/blob/main/src/filesystem/README.md)支援以參數限定准許的本機目錄、可選唯讀；只給**專案必要的素材子目錄**，而非整個磁碟或系統資料夾。
- 一般 `shell/terminal` 或 ADB 等「能執行指令」工具比唯讀檢查工具危險；禁止無審查的一鍵刪除、覆蓋批量源檔、移除 keystore、清除真機 App 資料。**MCP server 不是經過安全審查就能任意給系統權限的保證**。
- 若工具能力不能提供 dry-run，應先在 git worktree／測試副本執行；驗證 `.blend` 檔可開啟、`.glb` 匯入成功、GDScript 檢查通過，再進行正式合併。

### 3.3.1 Android 裝置與瀏覽器操作 MCP（擇需安裝）

- **Android ADB 類 MCP（社群）**：例如 [iksnerd/adb-mcp](https://github.com/iksnerd/adb-mcp) 或 [qalvinahmad/android-mcp](https://github.com/qalvinahmad/android-mcp)，透過 Android SDK `adb` 可讀測試機／模擬器畫面、尋找 UI、模擬點按滑動及讀取 logcat。適合驗證第十二章虛擬搖桿、面板、音樂設定與Android背景返回；**不能視為真實多指操作的完整替代**，更不能使用未授權的私有手機。首次僅連接**乾淨模擬器**，禁用 ADB 任意 Shell／清資料／安裝外部 APK 等高權限能力，除非已明確核准。
- **Playwright MCP（Microsoft）**：[Playwright MCP 官方文件](https://github.com/microsoft/playwright/blob/main/docs/src/getting-started-mcp.md) 支援網站元件的結構化讀取和點擊，適合驗證網站素材授權資訊、專案文件頁或開發者網頁流程；**不能當成 Blender／Godot 3D 場景編輯器控制工具**。涉及 Google Play Console 修改產品設定、上架、購買及刪除等不可逆操作時要另行人工審核／授權；不要讓代理無確認自動發佈。
- 這些 MCP 是獨立客戶端能力，不需要一起安裝。實際提供哪種工具、何種傳輸方式、能否在 Android Studio MCP host 中使用，均需閱讀現行文件及測試；本附錄僅提供候選與權限準則。

### 3.4 本機 MCP 最小啟用步驟（僅作參考，不代表已安裝）

1. 從 [MCP for Blender 主專案](https://github.com/ahujasid/mcp-for-blender) 確認實際套件名稱、Blender 版本與 Python／`uv` 需求；**不要直接執行未讀過的網路一鍵安裝腳本**。先裝好 Blender 與 `uv`，保留候選 `.blend` 的原件備份。
2. 若採用目前 README 所示的獨立指令，進入 Blender MCP add-on 的安裝流程：

   ```shell
   uvx mcp-for-blender install-addon
   ```

   在 Blender 的 Add-ons 頁啟用相應外掛，3D View 按 `N` 開 MCP 面板並確認服務狀態。安裝後先**只讀取當前場景／列出物件**，不要第一個指令就刪除或改寫模型。
3. 以有支援本機 `stdio` 的工具為例，**選一個**客戶端做實驗（下列為當前專案 README 提供的命令樣式，尚未在本環境執行）：

   ```shell
   # Claude Code
   claude mcp add blender uvx mcp-for-blender

   # Codex CLI（另一個客戶端，擇一測試）
   codex mcp add blender -- uvx mcp-for-blender
   ```

   指令語法會隨 MCP 客戶端版本更新，若工具找不到 `uvx` 需使用正確路徑或重新啟動客戶端。
4. Godot MCP 不應與 Blender MCP 指令混用；先從 [Godot Asset Library 中的社群 MCP](https://godotengine.org/asset-library/asset/5434) 或 [Funplay MCP](https://store.godotengine.org/asset/funplay/funplay-godot-mcp/) 選定一個，依該外掛的**實際 README**設定，先限制成測試場景和唯讀探索，再逐步開啟建立節點或編輯腳本。
5. Android Studio 目前的 [MCP 連線指南](https://developer.android.com/studio/gemini/add-mcp-server) 另有限制（例如不支援 `stdio`），**以上本機 Claude/Codex 設定不可直接當 Android Studio 設定檔**；需按官方可用的 HTTP 方式選擇相容伺服器，或繼續使用 Claude Code／Codex 並以 ADB／Godot Android 匯出測試。

**執行前確認**：有本機工作副本、Git 可回復、外掛套件來源與網路連線範圍清楚；第三方 Blender MCP 可能執行 Python，任何遠端埠不應開向公網。建議第一次只測「列出物件 → 新增測試立方體 → 儲存候選場景 → 手工審核」的低風險流程。

## 4. 音樂、音效與3D素材來源：使用前要看的授權

| 來源 | 類別 | 授權參考 | 具體提醒 |
|---|---|---|---|
| [Poly Haven](https://polyhaven.com/) | HDRI、貼圖、模型 | [Poly Haven CC0 License](https://polyhaven.com/license) | 官方資產宣告 CC0，可商用；仍應記錄所用檔案與來源 |
| [Poly Pizza](https://poly.pizza/) | 低多邊形模型 | [Poly Pizza](https://poly.pizza/)（單件模型授權） | 各模型可能 CC0 或 CC BY；必須逐件檢查署名，不能以網站名稱代替授權紀錄 |
| [OpenGameArt](https://opengameart.org/) | 遊戲音樂、音效、美術 | 依每件作品顯示之 Creative Commons／其他授權為準 | 可能限制改作／署名等；商用前逐件核對實際條款，外部站點連線不保證可用 |
| [Freesound](https://freesound.org/) | 環境音、鳥鳴、水／風、操作音 | [Freesound FAQ](https://freesound.org/help/faq/) | CC0、CC BY、CC BY-NC 混合；NC 不適合未獲額外許可的商業遊戲；有些作品必須署名 |
| [Pixabay Music](https://pixabay.com/music/) | 免費候選音樂 | [Pixabay License Summary](https://pixabay.com/service/license-summary/) | 授權有禁止單獨轉售／散布等限制，實際單曲仍需查當時完整條款、音樂辨識爭議 |
| 自行生成配樂 | 背景音樂、短提示音 | 使用當下實際生成平台的方案／使用條款 | 保存提示詞、生成日期、模型／服務、授權版本、商用／散布範圍、是否有第三方取樣；不得宣稱全部AI作品必然具獨占著作權 |

**音樂檔案清單至少需保存欄位**：`track_id`、`asset_id`、`creator`、`source_url`、`license_name`、`license_url`、`attribution_required`、`commercial_use_allowed`、`redistribution_allowed`、`downloaded_at`、`source_license_evidence`（例如條款快照）、`version`、`local_file`、`checksum`、`fallback_track_id`。實際格式可選 JSON／Resource／CSV，但穩定 ID、授權文件與使用權必須可靠對應。

### 候選的最小配樂資源登錄資料（示意，不是已完成代碼）

```json
{
  "pack_id": "audio.base",
  "pack_version": "1.0.0",
  "tracks": [
    {
      "track_id": "bgm.cloud_meadow_01",
      "asset_id": "audio.bgm.cloud_meadow_01",
      "local_file": "res://audio/bgm/cloud_meadow_01.ogg",
      "environment_tags": ["open_sky", "daytime"],
      "license_record_id": "license.bgm.cloud_meadow_01",
      "fallback_track_id": null
    }
  ]
}
```

`asset_id` 和 `pack_id` 是**開發候選鍵名**，不暗示現成的 Godot class 或已存在的音樂素材；上列音樂檔只是示例不存在的檔案，不能當作可下載或已取得授權的配樂。

## 5. 可重現的最小 MCP／Blender → Godot → Android 開發原型

建議用**一項可重複的小測試**驗證整條鏈，不先打造整座大地圖：

1. 建立乾淨的 `prototype_assets/`、`generated_candidates/`、`reviewed_assets/`、`licenses/` 目錄；根資料夾以 Git 追蹤，將原 `.blend` 另備份。
2. Blender 先手工做出一株低多邊形樹＋一條可套用共用水生動畫的魚；若使用 Blender MCP，讓它**先檢查已存在的物件與尺寸**，在候選副本操作，再匯出 `glb`。記錄指令／模型來源。
3. 在 Godot 匯入並設定正確單位、軸向、材質、骨架與碰撞；驗證 `AnimationTree` 只讀取狀態機結果，不能直接增加魚或改寫生態狀態。
4. 建立 2 首有**已確認授權**的短 BGM 作占位；Godot Audio Bus 接入，設定自動與手選模式；測試地區事件要求換曲、手選不被覆蓋、缺曲回退靜音。環境聲獨立連續。
5. 整理每首曲目的 `track_id`＋來源授權，將通過審核的內容加入受控 `StoryPack` 或官方資產包資料；非必要不在執行期任意掃描外部不可信 PCK。
6. 如已選 Godot Editor MCP，先**唯讀**查場景樹、動畫參考與音源清單，再在開發分支上建立或修正節點；需保留可複現的腳本和 git diff。
7. 從 Godot 匯出 Android debug 原型，在至少一台代表性的中階手機測量操作延遲、P95/P99影格時間、RAM、同時聲源、音訊焦點、背景返回／耳機切換；**測試沒有跑就仍為 `NOT_RUN`**。
8. 新增／替換一首 BGM、新增一個有特化游泳節奏的魚種，再做一次完整回歸：不改舊存檔中 `named_creature_id`、事件 `event_id` 或玩家的 `selected_track_id`，缺資源時安全回退。

### 示例：MCP 作業前的檢查條件

- [ ] 目標工作目錄是否只包含待操作的測試專案？是否明確**排除** `keystore`、正式存檔、第三方私人資料？
- [ ] 是否已確認外掛來源、最近維護、當前授權、客戶端連線協定和版本？
- [ ] 是否已關閉不必要的外部資產下載、網路存取、Python／Shell 執行權限？
- [ ] 是否已有 git commit、原始 `.blend` 和編輯前檔案 checksum？
- [ ] AI 代理輸出的命令／新增依賴／修改清單是否經人檢查？
- [ ] 是否在**候選檔**而非正式世界資料上測試？
- [ ] 是否能打開 Blender 專案、匯入 Godot、跑最低限度測試、匯出 Android 原型？
- [ ] 是否為美術／音效每個下載素材留下可供日後上架查核的授權證據？

## 6. 新增工具的審核規則（供未來擴充使用）

新 MCP／Skill 應新增一筆紀錄：`tool_name / url / maintainer / category / maintained_version / license / client_transport / scope_of_permission / read_only_capability / code_execution_capability / local_vs_cloud / credential_usage / known_risks / fallback_tool / integration_test / approval_date`。**僅新增索引不等於正式採用與啟用**。

- 需要「控制 Blender、Godot、Android Studio 的圖形介面」：先檢查有無官方 CLI／自動化 API 或安全的 editor MCP，再考慮擷取畫面與 GUI 操作型代理；**MCP 本身不是能點擊任何視窗的通用遠端桌面工具**。
- 工具安裝與網路權限屬開發者環境選擇；不把 CI 金鑰、Play Console 憑證或玩家資料交由通用 MCP 任意讀取。
- 所有本章資源與技能查找日期：**2026-11-08**；實際接入前再次查最新版說明。
