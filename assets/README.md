# 美術來源

| 資料夾 | 內容 | 用途 |
|---|---|---|
| `art_bible_concepts/` | 造型概念圖 | 主要基準 |
| `art_masters/` | 圖示、介面與貼圖母檔；`ui_sources/` 是核准的圖示原圖 | 主要基準 |
| `ink_wash/three_views/` | 正面、側面、背面三視圖 | Blender 建模參考 |
| `ink_wash/originals/` | 淡墨水彩原圖 | 顏色、筆觸與輪廓參考；`09_cutout_only/` 是只有去背版的圖 |
| `ink_wash/style_ref/` | 淡墨水彩風格圖 | 顏色與線條參考 |
| `ink_wash/prompts/` | 過去的繪圖提示詞 | 重新繪製時參考 |
| `stories/illustrations/` | 35 張故事圖定稿 | 遊戲內使用 |
| `stories/originals/` | 35 張故事圖高解析原圖 | 重新輸出時使用 |
| `stories/text/` | 故事文字 | 遊戲內使用 |
| `audio/` | 配樂、音效、樂器與授權檔 | 遊戲內使用 |
| `fonts/` | 字型與授權檔 | 遊戲內使用 |

## 3D 樣本色盤草案

取樣自 `art_bible_concepts/06_world_islands/concept_02_forest_island.png` 與 `ink_wash/`。這是早期草案。3D 正式色票以 D-037 指定的 `blender/style_sample_v01/kit.py` 的 `D` 為準。

| 用途 | 暗 | 中 | 亮 |
|---|---|---|---|
| 草木 | `#5E7A44` | `#8FA854` | `#ACBF5E` |
| 岩石 | `#735B47` | `#8A725C` | `#BB966A` |
| 水 | `#73ABAB` | `#82C1BA` | `#8DCDC3` |
| 雲 | `#D4CEDA` | `#EAE1E0` | `#FBF5E9` |

## 使用限制

- `ink_wash/style_ref/v7_1_B_ink_wash.jpg` 含風車、紅瓦屋與柵欄，只參考筆觸與顏色，不照抄內容。
- 旅人三視圖以腳底、頭頂、領口對位。光環與下襬帶透視，不能直接描線。

## 不在倉庫裡的檔案

去背圖、早期故事圖草稿與圖示切割前的原始素材只留在開發者電腦，遊戲用不到。
