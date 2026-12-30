---
title: 浮光群島｜第一～十五章整合 GDD
project: Floating Islands / 浮光群島
version: 2.4.2
status: 十五章 Q1～451 企劃方向已確認；具體文明正史與地方編年仍待核准；Godot／Blender／Android／MCP 原型及驗收未執行
updated: 2026-12-26
language: zh-TW
---

# 《浮光群島》｜GDD v2.4（第一～十五章整合）

> 第一～十五章 **451 項正式確認決策（Q1～451）**。第十五章 Q428～451 **24題以實際多選結果為準**，不是全部 ABCD；Q443只D、Q444只B/D、Q442只A/C/D、Q440只A/B/D、Q446只B/C/D。明確自訂包括：**玩家瑞士刀不繼承古文明**、地方史先完成編年框架、Elffont精靈文外觀預設顯示且可切繁中、可自由點按演奏的樂器。具體文明名稱、精確年代、冰雪化根因仍待核准；字型內嵌授權待權利人書面確認，所有技術案例 `NOT_RUN`。

## 1. 章節與決策索引

| 章次 | 正式章節 | 主規格檔案 | 已確認題號 |
|---:|---|---|---|
| 01 | 核心願景 | `docs/00_VISION.md` | Q1～13 |
| 02 | 世界地形與運行 | `docs/01_WORLD.md` | Q14～78 |
| 03 | 角色與第三人稱操作 | `docs/03_CHARACTER.md` | Q79～149 |
| 04 | 自由玩法與生活循環 | `docs/02_GAMEPLAY.md` | Q150～181 |
| 05 | 世界探索與發現 | `docs/04_EXPLORATION.md` | Q182～205 |
| 06 | 材料、工具與加工 | `docs/05_MATERIALS.md` | Q206～235 |
| 07 | 建築、家園與浮島 | `docs/06_BUILDING_HOME.md` | Q236～259 |
| 08 | 自然生態 | `docs/07_ECOLOGY.md` | Q260～283 |
| 09 | 精靈、特殊生物與陪伴 | `docs/08_COMPANIONS.md` | Q284～307 |
| 10 | 古文明、復甦與故事拼圖 | `docs/09_STORY_EVENTS.md` | Q308～331 |
| 11 | 世界存檔、備份、串流與 Android 效能 | `docs/10_SAVE_RUNTIME.md` | Q332～355 |
| 12 | 介面、操作體驗與資訊呈現 | `docs/11_UI_UX.md` | Q356～379 |
| **13** | **美術、動畫、音樂、聲音與素材模組化** | **`docs/12_ART_AUDIO.md`** | **Q380～403** |
| **14** | **世界實際內容、古文明設定、探索區域與素材配置** | **`docs/13_WORLD_CONTENT_LORE.md`** | **Q404～427** |
| **15** | **原創文明、歷史編年、各島文化與樂器／精靈文** | **`docs/14_CIVILIZATION_CANON.md`** | **Q428～451** |

> **檔名前數字不是章次**：既有文件沿用原始命名避免破壞歷史連結，例如第四章對應 `02_GAMEPLAY.md`，第十三章對應 `12_ART_AUDIO.md`。

## 2. 本版新增正式文件（5份）

| 文件 | 用途 |
|---|---|
| `docs/12_ART_AUDIO.md` | Low Poly世界與地形、日夜天候、真實水冰火、生物共用動畫、分層聲景、自動／手動配樂與內容包 |
| `docs/decisions/CH13_DECISIONS.md` | Q380～403 共96項已選ABCD和 Q386/Q389 自訂原文，另收整體工具查找補充 |
| `docs/decisions/CH13_DEPENDENCIES.md` | 與前十二章玩法、事件、命名、生態、存檔、觸控與效能相依及禁止改寫清單 |
| `docs/qa/12_ART_AUDIO_ACCEPTANCE_TESTS.md` | 80項全部 `NOT_RUN`，涵蓋模型、動畫、音源、3D水冰火、內容包、MCP工具及Android效能 |
| `docs/guides/ART_AUDIO_MCP_TOOLCHAIN.md` | **音樂來源與授權、Blender、Godot內容包／MCP、GitHub MCP、Android 官方 Skills及 MCP 開發工具鏈** |

## 3. 第十三章正式優先規則

1. **視覺**：溫暖、神祕、遼闊 Low Poly；四時段日夜、同一顆可登陸的太陽／月亮天體；玩家切割／挖掘改造的真實地形近景不變。水冰火特效對應實際物理，未授權無限制全島野火不出現。
2. **生物動畫**：Q389 以**群體共用模組＋物種少量特化**達成多樣性，不要求每個個體都手動設定，也**不授權**首版生物 AI 人格生成。動畫／特效不觸發永久資料修改或同 ID 複製。
3. **音樂**：Q386 使用合法免費音樂或自行生成，集中替換、新增；設定中可選自動配樂或手動曲目。Q393 手選優先於普通日夜變化；Q394 稳定 track ID／集中登錄、缺曲安全退回；環境聲可單獨保留。
4. **授權**：免費不等於任意商用；Freesound CC BY-NC 等禁止未授權商業利用。每件檔案保存授權、署名、來源與版本；生成平台授權也需時點核實。
5. **內容包**：Godot PCK／ZIP、Blender匯出、共用素材清單為候選工程實作；玩家的真正世界、命名生物、故事事件 ID 不受美術素材升級影響。故事內容包模組化，不開放未確認的任意外部執行程式。
6. **MCP**：Blender 社群 MCP／Godot 社群 MCP／GitHub MCP／Filesystem MCP／Android Studio MCP／Android Skills 皆作**開發候選工具與資源索引**，不是玩家端依賴。採最小權限、先備份、審查 diff、實機驗證。
7. **效能**：按第十一章「4／3／3」（操作40%、畫面30%、物理邏輯30%為調度優先而非硬資源配額）、中階 Android 30FPS 原型目標；未驗證則所有案例維持 `NOT_RUN`。

## 4. 既有高優先限制繼續有效

- Q235：特殊古蹟原物 S0 搬離後第一核心還原最多生成一個補本 S1，後續僅召回 S1，不准動畫重放創造 S2；不適用普通玩家建築或命名魚。
- Q281 未選 C：離線生態投影不會偷偷大幅漂移或融合島嶼。Q292 僅 AB、Q293 生物日常首版不導入 AI 自主行為。
- 第三章已確認閉翼長按飛行鍵上升、按住往下滑下降、開翼長按推進、放開皆懸停、玩家主動切模式（D-057）；動畫不能更改手勢或碰撞。
- Q308／317：完成故事後期 C 不自動完成前期 A/B，真因果條件才需輕度引導；Q331 故事可用獨立模組維護擴充。
- Q333／348：近即時已完成操作保存，正常退出前驗證寫盤；約5分鐘有效快照防閃退，未持久操作可回退但不得半套交易。
- 第十二章：全隱藏HUD仍能操作、獨立觀景模式、必要資料安全訊息優先、世界介面可減速但UI觸控全速。

## 5. 建議閱讀路徑

1. **策劃與 Coding Agent**：`docs/12_ART_AUDIO.md` → `docs/decisions/CH13_DECISIONS.md` → `docs/decisions/CH13_DEPENDENCIES.md`。
2. **資產／工具操作**：`docs/guides/ART_AUDIO_MCP_TOOLCHAIN.md`（所有可核實 URL、社群 MCP 風險及具體工作流程）；**不是已安裝清單**。
3. **回歸測試**：`docs/qa/12_ART_AUDIO_ACCEPTANCE_TESTS.md` 全80項 `NOT_RUN`，再核對前章核心玩法測試與 `docs/decisions/CROSS_CHAPTER_STATUS.md`。
4. **歷史版本**：`CHANGELOG.md`，第一～十二章原有主規格／決策／QA 均沿用前版原始內容，不重新命名或為了整齊重寫。

## 7. 第十四章新增正式文件（6份）

| 文件 | 用途 |
|---|---|
| `docs/13_WORLD_CONTENT_LORE.md` | 主島、4～6座探索島、立體探索層、自然神話、古文明歷史方向、遺跡與區域內容包規格 |
| `docs/decisions/CH14_DECISIONS.md` | Q404～427 完整24題、96項 ABCD 勾選與整體自訂原文 |
| `docs/decisions/CH14_DEPENDENCIES.md` | 與前十三章世界、飛行、生態、命名夥伴、故事、存檔、素材與效能的相依審查 |
| `docs/research/ANCIENT_CIVILIZATION_RESEARCH.md` | 亞特蘭提斯、瑪雅、古埃及等首批可靠來源、研究定位與摘要 |
| `docs/research/ORIGINAL_LORE_TRANSFORMATION_GUIDE.md` | 研究材料如何抽象轉化為原創文明、避免直接挪用、正史審核流程 |
| `docs/qa/13_WORLD_CONTENT_ACCEPTANCE_TESTS.md` | 59項世界內容、古文明、資料安全與 Android 原型驗收，全部 `NOT_RUN` |

## 8. 第十四章正式優先規則

1. **自然神話優先**：風、水、雲、樹木、山石、動物與自然循環為主；科技／失落技術少量點綴，不做科幻機械都市。
2. **日月不人格化**：不設日神／月神；維持第二章既定「同一顆可登陸實體天體」規則。天體可有觀測、象徵與地方傳說。
3. **研究分層**：亞特蘭提斯按柏拉圖文本中的文學／哲學傳說研究；瑪雅、古埃及按有考古紀錄且有不同時代／地域的歷史文明研究；瑪雅當代社群仍存在，須尊重文化延續。
4. **原創轉化**：參考建築功能、環境適應、生活方式、水利、觀測、材料與社會記憶，不複製名稱、神祇、文字、專有符號或故事。
5. **歷史情感**：同時呈現失落、未完成修復等悲傷，以及互助、照護、生活記憶與希望；不以單一邪惡魔王解釋全部衰敗。
6. **未核准不算正史**：文明名稱、年代、失衡根因、責任、世界核心起源、天體關係、精靈歷史關係仍 `PENDING_CANON_REVIEW`。
7. **跨章不變量**：自由切島建造、獨立故事拼圖、命名生物永久唯一、Q235 S0/S1 有限補本、近即時存檔與 Android 4/3/3 優先原則持續有效。
8. **驗收狀態**：新增59項案例全部 `NOT_RUN`；沒有 Godot／Blender／Android 實機 PASS。

## 9. 閱讀路徑

1. 企劃主規格：`docs/13_WORLD_CONTENT_LORE.md`。
2. 逐題決策與相依：`docs/decisions/CH14_DECISIONS.md` → `CH14_DEPENDENCIES.md`。
3. 文史研究：`docs/research/ANCIENT_CIVILIZATION_RESEARCH.md` → `ORIGINAL_LORE_TRANSFORMATION_GUIDE.md`。
4. 原型驗收：`docs/qa/13_WORLD_CONTENT_ACCEPTANCE_TESTS.md`。

## 10. v2.3 歷史版本完整性承諾

本版以完整 `FloatingIslands_GDD_Ch01-Ch13_v2.2.zip` 為基礎；前十三章既有主規格、決策、相依、指南與 QA 保持原樣，僅更新 README／CHANGELOG／跨章狀態索引三份索引檔，並新增第十四章六份文件。整包預期共 **58份 Markdown**。建置會驗證 ZIP、題號、檔案數及既有檔案 hash；無 Godot／Blender／Android 原型、MCP 安裝或第三方連線成功的聲明。


---

## 11. GDD v2.4｜第十五章新增文件（8份）

| 文件 | 用途 |
|---|---|
| `docs/14_CIVILIZATION_CANON.md` | 第十五章主規格：文化差異、政治形態、環境變遷、編年先行、精靈文與樂器 |
| `docs/decisions/CH15_DECISIONS.md` | Q428～451逐題全部實際選擇、未選選項、使用者自訂原文與優先規則 |
| `docs/decisions/CH15_DEPENDENCIES.md` | 與前十四章的逐章相容性與關鍵覆蓋、排除未選功能 |
| `docs/lore/CH15_CANON_REGISTER.md` | 已確認框架與具體待核准正史的分層清單；禁造文明總稱 |
| `docs/lore/CH15_CHRONOLOGY_FRAMEWORK.md` | Q447要求「先訂好時間線」：區域相對編年框架、事件 DAG、待審紀年制式 |
| `docs/lore/CH15_ISLAND_CONTENT_MATRIX.md` | 主島及4～6探索島區域職能矩陣、資料欄位與素材／故事清單候選 |
| `docs/guides/CH15_ELFFONT_INSTRUMENTS.md` | justfont Elffont 的使用／嵌入授權注意事項、精靈文切中文、觸控樂器接口 |
| `docs/qa/14_CIVILIZATION_ACCEPTANCE_TESTS.md` | 72項第十五章驗收規格，全部 `NOT_RUN` |

### 第十五章避免的誤改

- **Q446未選 A：** 跨時代「文明總稱」非必填；政權與地方文化可各有名稱，需提案後核准。
- **Q443只選D** 且 Q436有明確自訂：精靈文採 Elffont 作字型外觀，不新創字母／語法；顯示預設精靈文，可切繁體中文。
- **Q444只選B/D**：不強制接觸石碑自動建文字圖鑑；看不懂文字也能探索。
- **Q442只選A/C/D**：可點按音階自由演奏，長按滑動非必備。
- **Q440只選A/B/D**：不能編造全世界大規模跨島移民融合正史。
- **Q437只選A/B/D**：不建立強制犧牲英雄主題。
- **Q449自訂**：玩家瑞士刀不是古文明繼承物，與古文明沒有關聯；自然敘事優先。
- **Q447自訂**：先建立區域歷史時間線框架，具體年號與年份仍需使用者核准。
- **Elffont**：免費商用不代表可無條件把字型檔再散布至APK／AAB；權利確認前不附字型檔或衍生可抽取字形庫。本包不含字型檔。
- **工程狀態**：新增第十五章72項 QA 全 `NOT_RUN`，沒有宣稱實際 Godot、Blender 或 Android 已通過。

## 12. v2.4 建置說明

從完整 v2.3 ZIP 重建，舊版 Markdown 除 `README.md`、`CHANGELOG.md` 與 `docs/decisions/CROSS_CHAPTER_STATUS.md` 三個索引外，保持逐位元不變；追加8份第十五章文件，合計預期 **66份 Markdown**。解壓、題號和檔案雜湊須經建置檢查。
