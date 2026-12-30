# 《浮光群島》｜VISUAL PLUS v1.0.0 補丁包

建立日期：2026-11-15｜類型：**僅新增文件，不覆蓋原始 GDD**

## 這包做什麼

修補「Low Poly 被當成粗糙三角地形展示」造成的畫面落差。企劃已確認方向：**比《Sky 光·遇》略低細緻度，但保留溫暖、柔和、夢幻、空間層次與空氣感的原創風格化 Low Poly 3D**。原 13 章、已確認 Q380～403 的玩法與內容決策仍有效。

這包不是 3D 模型、貼圖、可執行遊戲或已完成 Godot 專案。沒有修改任何既有世界或遊戲程式，也沒有宣稱已通過 Android 實機驗收。

## 直接放進現有專案的方法

將本 ZIP **解壓到 GDD 或 Godot 專案的文件根目錄**（選擇現有 `docs/`、`qa/` 所在的同一層），保持以下相對路徑即可：

```text
專案根目錄/
├─ VISUAL_PLUS_README.md                         # 這份使用說明
├─ docs/
│  └─ 12_ART_AUDIO_VISUAL_PLUS.md                 # 美術與地形生成主規範（新增）
├─ qa/
│  └─ 12_ART_VISUAL_PLUS_ACCEPTANCE.md            # 新增 32 條可追蹤的驗收項
├─ guides/
│  ├─ VISUAL_PLUS_AGENT_IMPLEMENTATION.md          # 直接交給 Coding Agent 的分階段任務
│  └─ SCENE_DESIGN_CREATION_RULEBOOK.md           # 主島場景創作計劃與場景設計規則書（新增）
└─ reference/
   ├─ VISUAL_PLUS_LOOKDEV_CANDIDATES.yaml         # 可替換的候選色票與 LookDev 政策
   └─ scene_design_target_references.jpg          # 美術風格追求目標四格參考圖（新增）
```

**如果你的 GDD 已經放在另一層 `docs/` 下面：** 請將 `docs/12_ART_AUDIO_VISUAL_PLUS.md` 放到原本 `12_ART_AUDIO.md` 的相同資料夾；其餘檔案依專案慣例放在對應的 `qa/`、`guides/`、`reference/`。不需要把資料夾命名改成 `docs/docs`。

## 文件優先權與依賴

1. 原本使用者已確認的 GDD / 決策（`00_VISION.md`、`01_WORLD.md`、`06_BUILDING_HOME.md`、`10_SAVE_RUNTIME.md`、`12_ART_AUDIO.md` 及其餘跨章文件）仍具上位效力。
2. 新增的 `docs/12_ART_AUDIO_VISUAL_PLUS.md` 補強**第十三章美術實作與品質驗收**，不自行修改世界／建造／水／存檔規則。
3. `qa/12_ART_VISUAL_PLUS_ACCEPTANCE.md` 是新的附加測試，不覆蓋 `qa/12_ART_AUDIO_ACCEPTANCE_TESTS.md` 原有 80 項未執行狀態。
4. `guides/VISUAL_PLUS_AGENT_IMPLEMENTATION.md` 是執行計畫，含 Coding Agent 開工指令及交付格式。
5. `reference/VISUAL_PLUS_LOOKDEV_CANDIDATES.yaml` **所有值均為提案**。若與專案已批准的色票、引擎限制或性能預算不同，以已批准結果為準，先紀錄差異。

**衝突處理：** 當補丁中的候選工程作法與原已確認玩法衝突，保留原規格，回報衝突，不得偷偷刪除既有功能。若找不到某個參照文件，不要憑空建造替代版本；記為缺件並按可見規格做安全範圍工作。

## 推薦給 Coding Agent 的最短指令

> 請先讀 `VISUAL_PLUS_README.md`、`docs/12_ART_AUDIO_VISUAL_PLUS.md`、`qa/12_ART_VISUAL_PLUS_ACCEPTANCE.md` 和 `guides/VISUAL_PLUS_AGENT_IMPLEMENTATION.md`，並核對原本 GDD。執行 VISUAL PLUS，從 VG-0 稽核開始，先製作主島的四視角 Golden Scene；不得改寫已確認玩法／世界資料，也不得把未測項目填為 PASS。分階段交付每輪 diff、可回退方案、截圖、測試與未解問題。

## 發布檢核

- [ ] 原始 GDD 和既有專案檔未被覆蓋
- [ ] 能辨識 PLUS 是補充第十三章，不是替換 Q380～403
- [ ] 候選色票不是硬性定案
- [ ] 已備份正式世界存檔和生成基底
- [ ] 四視角 Golden Scene 已經使用者／指定美術審核
- [ ] 地形編輯與存檔回歸測試已以證據執行
- [ ] Android FPS／RAM／溫度真的實測才標通過

## 首輪預期成果

先把**一座主島**從「可看出是低模技術原型」提升成「有設計、可探索、柔和夢幻、比《Sky》稍低模的遊戲場景」，再驗證可編輯地形與舊存檔安全，最後讓通過的規則擴展至其餘島嶼。
