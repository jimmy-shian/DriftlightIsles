# 浮光群島 Driftlight Isles

第三人稱的 3D 浮空群島探索遊戲。在水彩日式淡系的天空裡散步、飛行、釣魚、蓋房子、和動物作伴。

沒有戰鬥、沒有體力條，探索不會受罰，完全離線。以 Android 為主要平台，用 Godot 4.7.2 與 Blender 製作。

> 開發中。桌面環境的自動測試已通過，手機幀率與操作手感尚未驗證。

![主島全景](docs/readme/home_air.jpg)

## 遊戲畫面

| 遊玩畫面 | 黃昏 |
|---|---|
| ![遊玩畫面](docs/readme/hud_play.jpg) | ![黃昏的主島](docs/readme/dusk.jpg) |
| **夜晚** | **森林島** |
| ![夜晚的平台](docs/readme/night.jpg) | ![森林島](docs/readme/isle_forest.jpg) |
| **溼地島** | **風島** |
| ![溼地島](docs/readme/isle_wetland.jpg) | ![風島](docs/readme/isle_windland.jpg) |
| **洞穴島** | **寒地島** |
| ![洞穴島](docs/readme/isle_caveland.jpg) | ![寒地島](docs/readme/isle_coldland.jpg) |
| **雲鶴** | **雪熊** |
| ![雲鶴](docs/readme/animal_crane.jpg) | ![雪熊](docs/readme/animal_bear.jpg) |

## 可以做什麼

- **探索**：走、跑、跳、飛行、懸停、游泳與潛水，往來一座主島和五座探索島。
- **飛行**：長按飛行鍵才有動力；閉翼往上、開翼往前，放開就懸停。
- **生活**：釣魚、採集、挖地、建造、演奏樂器。
- **動物**：觀察有作息的野生動物，也能取名、結伴同行。
- **故事**：尋找散落各島的故事石，讓群島慢慢復甦。
- **世界**：清晨、白天、黃昏、夜晚四個時段，加上天氣變化。

## 執行

1. 安裝 [Godot 4.7.2](https://godotengine.org/)。
2. 用 Godot 開啟 `game/project.godot`，等素材匯入完成。
3. 按 F5 執行。

桌面操作：

| 按鍵 | 動作 |
|---|---|
| WASD | 走動 |
| 空白鍵 | 跳躍，長按起飛 |
| B | 建造 |
| I | 背包 |
| O | 設定 |

手機：在畫面一側滑動走動，另一側看四周；點大鈕跳躍，長按起飛。

### 需要自行下載的字型

倉庫沒有附上 ELFFONT 的兩個字型檔。需要時從 [justfont/Elffont](https://github.com/justfont/Elffont/tree/HEAD/fonts) 下載 `elffont-rock.otf` 與 `elffont-fern.otf`，放進 `assets/fonts/`。目前的遊戲沒有用到，不下載也能執行。

### 建置 Android 測試版

先安裝 Godot 的 Android 匯出範本與 Android SDK，再執行 `build_apk.bat`。批次檔裡的 Godot 路徑是開發機的設定，請改成自己的路徑。

## 資料夾

| 路徑 | 內容 |
|---|---|
| `game/` | Godot 專案：場景、程式、著色器、素材與測試 |
| `assets/` | 美術母檔、音訊、字型與 Blender 製作腳本 |
| `docs/` | 企劃、決策、開發進度與驗收紀錄 |
| `tools/` | 介面素材產生與驗證工具 |

## 開發文件

- [企劃書（GDD）](docs/GDD/README.md)
- [決策紀錄](docs/DECISIONS.md)
- [開發進度](docs/DEVELOPMENT_STATUS.md)
- [驗收紀錄](docs/TEST_MATRIX.md)
- [美術來源](assets/README.md)

## 測試

```powershell
powershell -File tools\verification\verify-scripts.ps1
python tools\verification\run_tests.py
```

已知問題：Godot 4.7.2 偶爾會在測試結束、關閉引擎時閃退，不影響測試結果。

## 授權

- 本專案的程式、美術、文字與故事尚未指定授權，未經同意請勿取用或散布。
- 音效與樂器取樣為 CC0，授權檔在 `game/assets/audio/licenses/`。
- 思源宋體採 SIL OFL，授權檔在 `game/assets/fonts/`。
- ELFFONT 字型版權屬於做作的 Daphne 與 justfont，使用條件見 `assets/fonts/ELFFONT_LICENSE.txt`。
