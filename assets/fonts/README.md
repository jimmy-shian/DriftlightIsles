# 精靈文 Elffont 字型資產目錄（依 D-018）

- **倉庫不含 `.otf` 檔**：新複製專案後，到 <https://github.com/justfont/Elffont/tree/HEAD/fonts> 下載 `elffont-rock.otf` 與 `elffont-fern.otf`，放進本目錄。
- 授權依據：justfont 書面回覆，含個人資料，只保存在專案擁有者的電腦（已獲 justfont 書面確認免費商用內嵌 APK／AAB 許可，記錄於 `docs/DECISIONS.md` D-018）。
- 建議署名：`字型：精靈文 Elffont（岩／蕨）｜做作的Daphne × justfont`
- 官方來源：`https://github.com/justfont/Elffont`

## 檔案配置說明

請將官方原始未修改檔案直接置於本目錄（**嚴禁修改字型檔本體**）：

1. `elffont-rock.otf`（精靈文・岩）
2. `elffont-fern.otf`（精靈文・蕨）
3. `ELFFONT_LICENSE.txt`（官方原始 LICENSE 全文）

當上述 `.otf` 檔尚未置入本機時，`ElffontFontLoader` 會自動安全回退為系統字型渲染標準注音符號，不影響繁中／精靈文（注音）切換與故事閱讀。置入原始 `.otf` 並重新執行 `Godot --headless --path game --import --quit` 後，`LoreTextDisplay` 與 `StoryMemoryOverlay` 會自動掛載對應字型渲染精靈文字形。
