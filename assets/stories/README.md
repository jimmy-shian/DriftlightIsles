# 《浮光群島》故事圖片資料夾說明

| 資料夾 | 內容與用途 | 規格 | 備註 |
|---|---|---|---|
| `assets/stories/illustrations/` | 正式遊戲內用定稿 | 960×540 PNG | 由 `tools/build_stories.gd` 轉出 `game/assets/stories/*.webp` |
| `assets/stories/originals/` | 正式高解析原圖 | 1672×941 PNG | 重新輸出與印刷用 |
| `game/assets/stories/*.webp` | 遊戲執行期資源 | 960×540 WebP | 保持原英文 ID 檔名以維持程式與存檔相容 |

## 子資料夾分類
- `01_正史記憶_canon/`：5 篇正史記憶（`d017_*`）
- `02_歷史事件_history/`：6 篇歷史事件（`v02_h01`～`h06`）
- `03_當代生活_present/`：2 篇當代生活（`v02_p01`～`p02`）
- `04_地方故事_local/`：22 篇地方故事（`v02_l01`～`l22`）
