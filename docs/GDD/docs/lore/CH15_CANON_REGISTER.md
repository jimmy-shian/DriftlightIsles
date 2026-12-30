---
title: 《浮光群島》第十五章｜世界觀正史與候選清單
project: Floating Islands / 浮光群島
version: 1.0.0
updated: 2026-11-13
coverage: Q428-Q451
status: 企劃方向正式確認；創作正史細節待核准；所有實機驗收 NOT_RUN
language: zh-TW
---

# 正史（Lore Canon）與候選清單

> 本章確認的是文化／時間／樂器／文字的結構性決策，**不是已經完成的原創文明年表或正式命名**。標籤 `CANON_FRAMEWORK` 與 `CANON_FACT` 不同：前者是可靠的製作契約，後者需具體名稱、年代與因果經使用者核准。

## A. 已確認的世界觀架構

| ID（工程暫定／可調） | 規則 | 權威決策 | 生效狀態 |
|---|---|---|---|
| `canon.culture.multi_region` | 多地區多時代，地方自治聚落；曾有歷史統一政權 | Q428C/D、Q429A/D | CANON_FRAMEWORK |
| `canon.culture.interaction` | 各島可獨立、有交流／共同源流及其他島的環境影響 | Q438ABCD | CANON_FRAMEWORK |
| `canon.culture.relationships` | 可互助、競爭或長期隔離；未選人口遷徙融合 | Q440ABD | CANON_FRAMEWORK |
| `canon.culture.region_types` | 森林、水域、高空、山岩文化可並存 | Q431ABCD | CANON_FRAMEWORK |
| `canon.history.local_timeline` | 各地歷史不同步；統一政權是跨區事件 | Q430AD、Q447ABCD | CANON_FRAMEWORK |
| `canon.ecology.history` | 自然與文明可能互相改變；冰雪化須由證據核對，不預設原因 | Q430自訂、Q439ABCD、Q448ABCD | CANON_FRAMEWORK |
| `canon.daily_life` | 自然生活、藝術／音樂／知識是已選重點，不強制工匠行會與交易制度 | Q432AD | CANON_FRAMEWORK |
| `canon.buildings` | 自然石造、階梯、自然融合及少量大型地標 | Q433ABCD | CANON_FRAMEWORK |
| `canon.ancient_craft` | 少量失落技術／核心關聯可存在，但自然敘事優先 | Q434ABCD、Q449自訂 | CANON_FRAMEWORK |
| `canon.swiss_tool.origin` | 玩家多功能瑞士刀**不繼承古文明**，與古代工具史無關聯 | Q449自訂 | CANON_FACT |
| `canon.nature.myth` | 自然起源、神聖景觀與地方／精靈傳說，不人格化日神／月神 | Q435ABCD、前章Q421/425 | CANON_FRAMEWORK |
| `canon.story.tonality` | 溫暖、悲傷與重新開始；不強制犧牲英雄主題 | Q437ABD | CANON_FRAMEWORK |
| `canon.writing.presentation` | 注音字串用精靈文 Elffont 外觀，預設顯示、可讀繁中 | Q436自訂、Q443D與自訂、Q444BD與自訂 | CANON_FRAMEWORK（授權待確認） |
| `canon.music.items` | 可探索取得／擺放／攜帶／自由點按演奏的樂器，地方旋律與自然回應 | Q432自訂、Q441ABCD、Q442ACD、Q450ABCD | CANON_FRAMEWORK |
| `canon.world.islands` | 1家園主島＋4～6探索島、可自由改造、世界歷史不強制線性解鎖 | 前章Q404/426與Q308～331 | CANON_FACT |

## B. **待使用者核准**的正史項目

| 欄位 | 提案狀態 | 不得擅自決定 |
|---|---|---|
| `civilization.umbrella_name` | `NOT_REQUIRED / null` | Q446A未選，不預設存在一個跨所有時代的文明總稱 |
| `regime.names[]` | `PENDING_CANON_REVIEW` | 雖已確定歷史上曾有統一政權，國號、統治區、年代均未命名 |
| `local_culture.names[]` | `PENDING_CANON_REVIEW` | 森林、水域、高空、山岩文化有職能，未核准專用地名與稱謂 |
| `timeline.calendar_system` | `PENDING_CANON_REVIEW` | 已要求先建編年框架，仍未選定年號、起算點、年長度、正式曆法 |
| `timeline.era_dates[]` | `PENDING_CANON_REVIEW` | 不假設某一年完成興盛／統一／衰退；各島不同步 |
| `world.imbalance.root_cause` | `PENDING_CANON_REVIEW` | 自然變化／文明干預／天體循環的真正根因與責任未核准 |
| `region.ice_history.cause` | `PENDING_CANON_REVIEW` | 冰雪因文明活動而形成只是可能的故事候選，不是確定正史 |
| `sun_moon.origin` | `PENDING_CANON_REVIEW` | 同一天體設定已確認，但起源、機制及核心關係未選定 |
| `spirit.ancient_relation` | `PENDING_CANON_REVIEW` | 不推定精靈創造世界核心或造成衰敗 |
| `island.names[] / layouts[]` | `PENDING_CANON_REVIEW` | 4～6島可以混合四種內容職能；不硬命名六島 |
| `events.characters[]` | `PENDING_CANON_REVIEW` | 重要人物姓名、事件具體日期、保管權與因果待創作後核准 |
| `instrument.catalog[]` | `PENDING_CANON_REVIEW` | 笛子、弦樂、敲擊樂只是種類示例，具體數量／音高／音色待實作規格 |
| `elffont.package_permission` | `LICENSE_REVIEW_REQUIRED` | 商用使用與重新散布／字型嵌入是不同授權問題 |

## C. 禁止以「提案」偽裝正史

- Q446 未選 A，因此 `civilization.umbrella_name` 可以永遠留空，不可由 Codex／其他 Agent 自動補「XXX族」作唯一文明總稱。
- Q430 未選 B/C：繁盛與統一可以是實際發生的事件或文化特徵，但不得強制建立「官方繁盛時代」「官方統一時代」兩個固定階段。
- Q440 未選 C：不要自動寫出跨島移民潮和文化融合成為已確認歷史。
- Q437 未選 C：不要建立犧牲英雄、救世獻祭為必要主題；自然失衡與居民經歷可以有悲傷。
- Q443 未選 A/B/C：不強制設計注音特殊排列、獨立精靈語音語法、原創字母；只採既有注音與指定字型的**顯示層方案**。
- Q444 未選 A/C：不得因此章新建「摸到石碑就自動解碼／自動加入文字百科」的必備功能。
- Q442 未選 B：沒有被核准的長按／滑動特殊演奏，不要當作必備模式。
- Q449 自訂：玩家多功能瑞士刀與古文明無歷史關聯，禁止透過「傳承」「遺跡解鎖工具原型」反向硬接。

## D. 正史核准 Gate

1. `SOURCE_RESEARCH`：至少記載可信來源與何者屬史實、傳說、創作靈感。
2. `PROPOSAL_DRAFT`：新增具體名稱／年代／因果提出至少兩個不同候選，明示是否可能撞名與創作風險。
3. `CANON_REVIEW`：跨章一致性審查（島嶼、精靈、故事、存檔、天體、瑞士刀）。
4. `USER_APPROVED`：僅使用者明確選定的文字才有權建立正式 `CANON_FACT`，並賦予穩定 ID／版本。
5. `IMPLEMENTATION_PENDING`：設計定稿不代表模型、場景或程式碼完成。
6. `ENGINEERING_VERIFIED`：實測後有測試證據才可從 `NOT_RUN` 轉 PASS；不允許以檔案存在代替測試。
