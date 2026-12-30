---
title: 《浮光群島》第十五章｜地方編年與歷史時間線先行規格
project: Floating Islands / 浮光群島
version: 1.0.0
updated: 2026-11-13
coverage: Q429/Q430/Q439/Q447/Q448
status: 企劃方向正式確認；創作正史細節待核准；所有實機驗收 NOT_RUN
language: zh-TW
---

# 地方編年與歷史時間線框架（先有時間線，後寫正式故事）

> **Q447 自訂**：「可以自訂編年之類的。要先訂好時間線」。本文件先提供嚴格可用的歷史資料框架與確認流程；不替尚未選定的文明指定年號、曆法、創世年、精確日期或單一歷史根因。

## 1. 時間軸分層

1. `WorldRelativeChronology`：記載跨所有島嶼的**相對先後事件圖**（DAG），只存足夠證據支持的先後、同時、區間重疊與未知；未知不能任意排序。
2. `RegionalChronology`：每座主要探索島各自的聚落、生活、自然變遷與衰退時間線；不假設各島同步。
3. `RegimePeriod`：統一政權有各自開始／終止與影響範圍；是**跨區事件／時段**，不是必須讓全部島嶼採用的唯一歷史年號。
4. `NaturalChangeRecord`：冰雪化、水道改變、棲地演化、浮島分離等地質與自然過程；`reported_at`（發現／記錄時）與 `occurred_at`（實際發生時）分開。
5. `LoreEvent`：故事事件可有古代的實際發生區間，也有玩家當代的發現／完成時間；不能把兩者混同。

## 2. 用來編排故事的確定層級

| 類別 | 內容 | 權威來源 | 目前能確認 | 不得補寫成事實 |
|---|---|---|---|---|
| `ERA_FORMATION` | 各地原始聚落形成 | Q430A | 存在早期聚落方向 | 每島同一年建村、哪位先民起源 |
| `EVENT_ANCIENT_GOVERNMENT` | 某歷史階段曾出現統一政權 | Q429D/Q447B | 曾存在跨部分地區的政權 | 政權姓名、持續年數、單一世界紀年 |
| `NATURAL_CHANGE` | 各島自然與文明活動互相影響 | Q439/Q448 | 存在不同層次的變遷證據 | 冰雪島的確切元凶與年份 |
| `ERA_DECLINE` | 各地有衰退與失落史 | Q430D/Q447C | 不同島衰退不同步 | 一天之內全島同時毀滅 |
| `ERA_PLAYER_PRESENT` | 玩家發現與復甦後期世界 | 前章 | 當代開放世界、非線性事件 | 古代事件因玩家時間線順序被代辦 |

**注意**：雖然 Q430 選了 A、D，但不代表世界只有兩個可描述的時代；而是「原始聚落」與「衰退失落」是已確認的正式時代方向，中間曾發生的政治、文化、環境事件由事件圖承載，直到使用者確認才可細分新「正式紀元」。

## 3. 編年制式：待確認的欄位，而不是虛構日期

可設計一種遊戲內的**自訂編年法**（例如以一次可被多島共同觀察的自然事件作相對起算），但下列欄位仍須使用者審核：

```yaml
chronology_schema: 1
calendar:
  display_name: null                  # PENDING_CANON_REVIEW
  epoch_anchor_event_id: null         # 未核准不能填 Year 0
  year_length_rules: null             # 不硬套地球年的天數
  local_calendar_aliases: []          # 各島可不同
  status: PENDING_CANON_REVIEW
  editor_note: Q447 要求先建立歷史時間線；目前僅有結構
relative_events:
  - event_id: lore.history.settlement_pattern   # 僅工程候選鍵
    start: null
    end: null
    relative_to: []
    regions: []
    evidence: [Q430A]
    approval: FRAMEWORK_ONLY
  - event_id: lore.history.ancient_regime_existence
    start: null
    end: null
    relative_to: []
    regions: []
    evidence: [Q429D, Q447B]
    approval: FRAMEWORK_ONLY
  - event_id: lore.history.regional_decline
    start: null
    end: null
    relative_to: []
    regions: []
    evidence: [Q430D, Q447C]
    approval: FRAMEWORK_ONLY
```

`null` 表示未定，並不是「西元前零年」「上古第零年」或絕對未知被誤當成 0。真正年份必須提供來源與核准決策。時間編輯器需支持範圍、可信度、來源／史料類型與事件先後約束，而不是全部逼成一個日期。

## 4. 古代歷史資料欄位建議（資料模型候選）

| 欄位 | 意義 | 特殊要求 |
|---|---|---|
| `event_id` | 穩定、跨更新唯一的事件 ID | 發佈後不得回收再用 |
| `region_ids[]` | 事件影響的島、聚落、地塊 | 移動／切島時不改實體身分 |
| `occurred_interval` | 事件實際發生區間 | 可 `null`、不精確區間、跨多季節 |
| `recorded_at` | 古代記錄生成或當代發現日期 | 不可取代 `occurred_interval` |
| `evidence_ids[]` | 考古／石刻／環境痕跡／地方傳說 | 分清物理證據與傳說版本 |
| `claimed_cause_ids[]` | 各群體主張的可能原因 | **不是**權威真相 |
| `verified_cause_ids[]` | 經使用者核准的真實因果 | 必須有 Canon ID 與核准紀錄 |
| `before[]/after[]` | 可確定的相對先後 | 不得推成不存在的完整線性序列 |
| `object_custody[]` | 古物／重要物件來源、移動、持有 | 遵守舊章世界物件唯一性 |
| `approval` | FRAMEWORK_ONLY／PROPOSAL／CANON | CANON 需使用者明確核准 |
| `world_effect` | 改水道／植被／地形等真實世界效果 | 必須原子交易、保護玩家創作 |

## 5. 年表制作順序（Q447 的實作要求）

1. 先核准每座探索島的**固定 Region ID**及地區主要自然定位（文化職能可混合）。
2. 依 Q430A、Q429D、Q430D、Q439 建立最小相對事件 DAG，明確標示未知相依而非硬排先後。
3. 為每島分開建立地質／水文時間、聚落時間與政權影響時間，允許交錯與不同步。
4. 另提 2～3 個可用的原創「編年起算方法」候選（但**本版不替使用者選**），請使用者審核起算點／名稱／時間單位。
5. 取得年曆核准後，依已確認因果為各地事件補上範圍日期與年代關係，再核對遺跡層位、地標與居民生活。
6. **正史年表先核准，才撰寫各島詳細故事與古代日誌**；否則只能寫 `PROPOSAL` 草稿。
7. 執行時序矛盾測試（有向環、負時間長度、同一物件在同時間多地存在、沒有根據的同時衰退等），修正後才轉入 StoryPack。

## 6. 禁止事項

- 不因「統一政權存在」就斷言全島在同一日期受統治；Q429 的自治聚落也必須保留。
- 不因 Q440B 競爭／分歧就擅自新增戰鬥；本遊戲是自由探索、無戰鬥。
- 不因 Q440 未選 C 而硬編跨島移民史／混合語族。
- 不因 Q430 未選 B／C 而正式命名繁盛／帝國紀年。
- 不因史料或神話不同步而把玩家的完成紀錄改成線性前置。
- 不把編年資料包的遷移當作改變古物、命名生物、地形和玩家建築的理由。
