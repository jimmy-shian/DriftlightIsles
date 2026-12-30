---
title: 《浮光群島》第十五章｜原創文明、編年、Elffont、樂器與世界內容原型驗收
project: Floating Islands / 浮光群島
version: 1.0.0
updated: 2026-11-13
coverage: Q428-Q451
status: 企劃方向正式確認；創作正史細節待核准；所有實機驗收 NOT_RUN
language: zh-TW
---

# 第十五章原型／文件驗收案例

> 所有案例均 **`NOT_RUN`**，本文只是驗收規格，不是執行結果。`DECISION` 類可以先用文件審查執行，但此處沒有實際 QA 審核報告；其餘 Godot、Blender、Android／字型授權測試更沒有 PASS 證據。**不把ZIP解壓成功等同功能測試通過**。

## 記錄格式

每個案例執行時應記錄 `test_id`、`date`、`tester`、`build_sha`、`Godot_version`、`Android_device`、`OS`、`world_save_schema`、`region_pack_versions`、`action_steps`、`expected`、`actual`、`artifact_evidence`、`status`。測試狀態允許 `NOT_RUN`、`BLOCKED`、`PASS`、`FAIL`；授權待確認可用 `BLOCKED`，但本包尚未執行，一律維持 `NOT_RUN`。

| ID | 類別 | 測項 | 操作／檢查 | 預期結果 | 狀態 |
|---|---|---|---|---|---|
| CH15-001 | DECISION | Q428選項忠實度 | 檢查第十五章選項紀錄 | 僅C/D被勾選，A/B列未選 | `NOT_RUN` |
| CH15-002 | DECISION | Q429社會關係 | 檢查自治與政權歷史 | 僅A/D，無必備聯盟或自然交流共同體制度 | `NOT_RUN` |
| CH15-003 | DECISION | Q430時代劃分 | 檢查正式時代標籤 | 只有原始聚落A、衰退D列已選；繁盛B／統一時代C不強制設紀元 | `NOT_RUN` |
| CH15-004 | DECISION | Q431四文化類型 | 檢查森林水域高空山岩資料 | A/B/C/D皆可存在且不等同必有四島 | `NOT_RUN` |
| CH15-005 | DECISION | Q432日常生活 | 檢查生活文化提案 | 自然生活／音樂知識為主，未選工匠行會／大型交易社群 | `NOT_RUN` |
| CH15-006 | DECISION | Q433建築風格 | 檢查區域建築列表 | 自然石造／階梯／自然融合／少量紀念建築皆支援 | `NOT_RUN` |
| CH15-007 | DECISION | Q434自然工藝 | 檢查古代技術分配 | 少量失落核心裝置，不改成科技主題 | `NOT_RUN` |
| CH15-008 | DECISION | Q435神話 | 檢查自然與精靈傳說 | 多版本地方傳說，無必須日月神祇 | `NOT_RUN` |
| CH15-009 | DECISION | Q436文字自訂優先 | 檢查故事文字系統 | 不得創造新字母／語言，注音外觀優先 | `NOT_RUN` |
| CH15-010 | DECISION | Q437情感基調 | 檢查故事主題 | 溫暖悲傷希望；未選C犧牲與傳承不強制主線 | `NOT_RUN` |
| CH15-011 | DECISION | Q438四項交流方向 | 檢查文明互動策略 | 自治／交流／共同源流／環境影響方向可共存 | `NOT_RUN` |
| CH15-012 | DECISION | Q439歷史解釋 | 檢查冰雪化因果記錄 | 多說法待核准，不強制文明造成冰雪 | `NOT_RUN` |
| CH15-013 | DECISION | Q440未選C | 檢查跨島歷史草稿 | A/B/D保留；沒有把大規模人口遷徙融合寫成確定正史 | `NOT_RUN` |
| CH15-014 | DECISION | Q441樂器物件 | 檢查樂器設計清單 | 可探索取得、攜帶、擺放、不同類型及特殊樂器 | `NOT_RUN` |
| CH15-015 | DECISION | Q442未選B | 檢查演奏手勢規格 | 點按／自由演奏／發現旋律；長按滑動非必備 | `NOT_RUN` |
| CH15-016 | DECISION | Q443僅D | 檢查Elffont設計 | 只D，沒有把A/B/C補選成新語言規範 | `NOT_RUN` |
| CH15-017 | DECISION | Q444僅BD | 檢查文字探索 | 語境理解與不限制探索；未強制接觸自動記錄或新解碼圖鑑 | `NOT_RUN` |
| CH15-018 | DECISION | Q445資料結構 | 檢查Lore資料清單 | 有穩定ID/版本/研究與正史分離/模組套件 | `NOT_RUN` |
| CH15-019 | DECISION | Q446未選A | 檢查文明總稱欄位 | 跨時代文明總稱可以空值，政權與地名候選可自訂 | `NOT_RUN` |
| CH15-020 | DECISION | Q447先有編年 | 檢查時間線框架 | 每島相對事件與年代區間先建立，具體年代未硬填 | `NOT_RUN` |
| CH15-021 | DECISION | Q448自然地層 | 檢查地層與環境記錄 | 地層/舊水路/古代設施/不同說法存在，玩家可改現況 | `NOT_RUN` |
| CH15-022 | DECISION | Q449瑞士刀無關 | 全文搜尋瑞士刀／遺產連結 | 玩家瑞士刀絕對不設定成古代傳承或來源 | `NOT_RUN` |
| CH15-023 | DECISION | Q450樂器與歷史 | 檢查樂器文化和旋律 | 地方音色／生活記憶／輕量自然回應／非強制 | `NOT_RUN` |
| CH15-024 | DECISION | Q451交付狀態 | 檢查文件與原型狀態 | 必要文件存在，未核准名字／日期不冒充正史，QA全NOT_RUN | `NOT_RUN` |
| CH15-025 | TIMELINE | Chronology event DAG | 載入相對事件依賴圖 | 能表示先後／同時／未知，拒絕自相矛盾的有向環 | `NOT_RUN` |
| CH15-026 | TIMELINE | Region time independence | 設定兩座島不同比例年代 | 不將所有地區衰退硬同步到一個年份 | `NOT_RUN` |
| CH15-027 | TIMELINE | Regime coverage period | 設定跨島政權關聯事件 | 僅在有明確記錄的島嶼／年代產生關聯，不替全部島改紀年 | `NOT_RUN` |
| CH15-028 | TIMELINE | Unset calendar anchor | 讓calendar起算欄位為null | 沒有Year0或虛構年號出現在正史 | `NOT_RUN` |
| CH15-029 | TIMELINE | Proposed calendar review | 建立一個候選紀年起算點 | 狀態仍PROPOSAL，核准前不反映在故事正文 | `NOT_RUN` |
| CH15-030 | TIMELINE | Occured vs recorded | 為古物寫入古代發生與當代發現兩個日期 | 兩者分開保存不相互覆蓋 | `NOT_RUN` |
| CH15-031 | TIMELINE | Time region edit stability | 切割並移動有遺跡的地塊 | 物件ID和時間事件關係不隨世界坐標變更 | `NOT_RUN` |
| CH15-032 | TIMELINE | No migration assumption | 開啟未經核准的跨島遷徙草稿 | 不自動進入CANON | `NOT_RUN` |
| CH15-033 | TIMELINE | Two histories conflict | 設定兩座遺跡對冰雪化提出不同說法 | 兩者作CLAIM與證據，未知原因仍未知 | `NOT_RUN` |
| CH15-034 | TIMELINE | Lore review approval | 使用者核准後才給政權名稱 | 核准記錄具有版本與來源，不會補全其他名稱 | `NOT_RUN` |
| CH15-035 | TIMELINE | Story discovery order | 先發現晚期遺跡再發現早期遺跡 | 獨立事件仍可各自完成，完成晚期不代完成早期 | `NOT_RUN` |
| CH15-036 | TIMELINE | Historical artifact custody | 搬走古物到主島後重查故事 | 古物唯一，歷史來源和目前持有者均可追溯 | `NOT_RUN` |
| CH15-037 | TEXT | Elffont LICENSE | 閱讀Elffont專屬授權並存檔 | 允許商用／禁止未經許可修改重製，不用一般授權冒充專用授權 | `NOT_RUN` |
| CH15-038 | TEXT | APP embed permission | 發行APK/AAB前確認字型嵌入授權 | 無書面明確回覆則正式發行流程BLOCKED，不把OTF打包 | `NOT_RUN` |
| CH15-039 | TEXT | Atlas redistribution | 檢查從OTF生成字形圖集及發佈方式 | 取得適用授權確認或不使用；不擅自重製散布 | `NOT_RUN` |
| CH15-040 | TEXT | Font bytes absent | 掃描正式文件ZIP | 沒有.ttf/.otf/.woff或字形貼圖庫 | `NOT_RUN` |
| CH15-041 | TEXT | Chinese source canonical | 顯示一段精靈文故事後切繁中 | 故事權威繁體中文不變，顯示狀態可切 | `NOT_RUN` |
| CH15-042 | TEXT | Zhuyin rendering | 給Elffont樣式輸入注音字串 | 正確渲染，漢字不被誤當可直接套用成注音 | `NOT_RUN` |
| CH15-043 | TEXT | Polyphonic disambiguation | 注音轉換含破音字與地名 | 離線轉換能校對／修正而不改故事語意 | `NOT_RUN` |
| CH15-044 | TEXT | No generated alphabet | 審查精靈文UI和文件 | 沒有新字母、新語音語法或強制文字學習門檻 | `NOT_RUN` |
| CH15-045 | TEXT | Skip reading safely | 完全不讀精靈文進入可探索區 | 仍能自由挖掘、飛行、互動和完成合法環境事件 | `NOT_RUN` |
| CH15-046 | TEXT | Font missing fallback | 在裝置缺字型資產的測試分支啟動 | 安全顯示繁體中文，文字/故事事件不損壞 | `NOT_RUN` |
| CH15-047 | TEXT | Font UI layout | 更改文字縮放、螢幕比例與Android手勢導航 | 字形不裁切／不遮擋安全警告／不阻塞選單 | `NOT_RUN` |
| CH15-048 | MUSIC | Instrument pickup | 從遺跡拾取一件樂器 | 穩定instrument ID、物件所有權與背包可追蹤 | `NOT_RUN` |
| CH15-049 | MUSIC | Instrument placement | 將樂器從背包放置在家園 | 可搬可拾，世界保存實體數量一致不複製 | `NOT_RUN` |
| CH15-050 | MUSIC | Instrument play UI | 打開點按式音階面板並演奏 | 每次點按出正確音，不依賴長按滑奏 | `NOT_RUN` |
| CH15-051 | MUSIC | Free-play non-score | 任意次序演奏而不配合譜 | 不受評分或通關強制門檻限制 | `NOT_RUN` |
| CH15-052 | MUSIC | Melody discovery | 發現一段古代旋律線索 | 可學習／試聽／自願演奏，不影響其他故事完成標記 | `NOT_RUN` |
| CH15-053 | MUSIC | Instrument audio buses | 同時演奏與切換背景音樂 | 樂器音效和背景BGM分開管理，避免雙重場景BGM | `NOT_RUN` |
| CH15-054 | MUSIC | Instrument audio focus | 切Android背景再恢復演奏 | 不中斷後持續卡音、不搶佔通話音訊焦點 | `NOT_RUN` |
| CH15-055 | MUSIC | Creature response non-persistent | 在特殊棲地演奏並使生物靠近 | 可發生短暫動作反應，不創造永久生物或改角色ID | `NOT_RUN` |
| CH15-056 | MUSIC | Instrument pointer cleanup | 多指點按中立即退出演奏面板 | 觸控唯一所有者已轉移，飛行／鏡頭／工具操作不會卡住 | `NOT_RUN` |
| CH15-057 | MUSIC | Audio assets licensing | 將新增音源加入遊戲資源清單 | 記錄來源、版本、商用／遊戲再散布／署名條件 | `NOT_RUN` |
| CH15-058 | MUSIC | No Sky assets copied | 檢查樂器UI音色曲目與素材 | 僅借鑑操作體驗，不複製Sky音色、音符圖示或譜面 | `NOT_RUN` |
| CH15-059 | MUSIC | Instrument tool separation | 遊戲呈現古代樂器與玩家瑞士刀 | 不把瑞士刀寫成古文明傳承，也不以樂器帶出工具來源劇情 | `NOT_RUN` |
| CH15-060 | WORLD | Four-to-six world scale | 載入主島與主要探索島內容 | 初期1主島＋4～6探索島，額外小島不算主要探索島 | `NOT_RUN` |
| CH15-061 | WORLD | Mixed role islands | 在一座島同時放森林與水域職能 | 不強制一島只對應一類文化 | `NOT_RUN` |
| CH15-062 | WORLD | Real terrain editing | 在有文明遺跡的島挖洞、切割、搬移 | 遵守既有可改造規則、不出現故事禁挖牆 | `NOT_RUN` |
| CH15-063 | WORLD | Real water and ice | 改道水流後施放冰能力 | 真實水冰狀態與地貌改變對應，非只有視覺動畫 | `NOT_RUN` |
| CH15-064 | WORLD | Named creatures persist | 在命名生物棲地更新RegionPack | 個體不消失不複製，特殊形態資料不重置 | `NOT_RUN` |
| CH15-065 | WORLD | Historical layer remains | 改造現有冰雪區後閱讀遺跡歷史 | 歷史記錄保留，不因環境改造自行完成其他事件 | `NOT_RUN` |
| CH15-066 | WORLD | Unique ancient artifact | 搬走特殊S0後反覆核心復原 | 至多補出一個S1，不能每次重新增生 | `NOT_RUN` |
| CH15-067 | WORLD | Player builds protected | 環境事件要改變已由玩家建造的地面 | 變化安全延後／取消，不偷改玩家建築 | `NOT_RUN` |
| CH15-068 | WORLD | Save exit atomicity | 完成區域改造後正常退出並重新載入 | 完整提交並驗證，不出現地形/物件/事件半套狀態 | `NOT_RUN` |
| CH15-069 | WORLD | Crash recovery | 於古物／樂器交易中途模擬終止 | 恢復上一個有效版本，無半提交或重複道具 | `NOT_RUN` |
| CH15-070 | WORLD | 4/3/3 UI budget | 大地圖、樂器面板與風場生態共存測試 | 實測觸控延遲渲染與物理負載，4/3/3不硬當CPU配額 | `NOT_RUN` |
| CH15-071 | WORLD | Device performance | 至少一台中階Android代表裝置跑高速飛行 | 測量P95/P99幀時間、RAM、發熱、功耗，沒有證據不得PASS | `NOT_RUN` |
| CH15-072 | WORLD | No forced story stage | 跳過任意古代政權／編年資訊直接進入其他探索島 | 可自由探索、不強制按正史年代順序通關 | `NOT_RUN` |

## 案例統計

- 總數：**72**
- `NOT_RUN`：**72**
- `PASS`：0
- `FAIL`：0
- `BLOCKED`：0

> **實際發行門檻**：Elffont 直接嵌入與字形再散布的權限，須以權利人具體書面回覆為準。尚無授權者不打包字型；即使文字 UI 的功能測試將來通過，也不能取代授權檢查。
