# 技術決策紀錄（DECISIONS）

> 格式：編號｜日期｜決策｜原因｜影響範圍｜核准者
> 原則：只有經使用者核准的決策才能收錄；核准前不得實作。

| 編號 | 日期 | 決策 | 原因 | 影響 | 核准 |
|---|---|---|---|---|---|
| D-001 | 2026-11-14 | Godot 4.7.2 stable (Win64) 安裝於 `D:\Godot\4.7.2-stable` | 目前最新穩定版；含 console build 供 headless 驗證 | 全專案 | 使用者 |
| D-002 | 2026-11-14 | 專案根目錄設為 `D:\DriftlightIsles`（GDD 自 Desktop 遷入） | C: 槽僅剩約 18GB，D: 槽 120GB 可用 | 全專案 | 使用者 |
| D-003 | 2026-11-14 | 主開發 Agent = Grok Build 1.0.77（BYOK NVIDIA 免費模型） | 專職 coding agent，內建 worktree／subagents／memory；沿用既有 NVIDIA 免費額度 | 開發流程 | 使用者 |
| D-004 | 2026-11-14 | 啟用 Grok 跨工作階段長期記憶（`[memory] enabled=true`） | 預設關閉；大型專案需跨 session 上下文 | 開發流程 | 使用者 |
| D-005 | 2026-11-14 | 預設模型 `deepseek-ai/deepseek-v4.1-flash`（NVIDIA free）；備援 step-5-preview / minimax-m3.1-flash / glm-5.3-flash / poolside-laguna-xs-2.1 | 帳戶實測：kimi-k2.6、nemotron-3-super、codestral 等對此帳戶 404 未開放；5 個可用模型全部實測支援 tool-calling | 效能／成本 | 使用者 |
| D-008 | 2026-11-14 | Grok Build BYOK 端對端測試通過（headless `-p` 回 PONG） | 確認免登入 xAI 帳號即可用 NVIDIA 金鑰驅動 Grok | 開發流程 | 自動驗證 |
| D-009 | 2026-11-14 | Blender 4.5.16 LTS 安裝於 `D:\Blender\blender-4.5.16-windows-x64` | 最新 LTS 穩定版（build 2026-11-10）；資產管線穩定優先；放棄清理 D:\2.93 殘跡（無害） | 資產管線 | 使用者 |
| D-006 | 2026-11-14 | 渲染器採 GL Compatibility（mobile） | Low-poly + Android 優先 | 遊戲/渲染 | 使用者 |
| D-007 | 2026-11-14 | 金鑰以使用者層級環境變數 `NVIDIA_API_KEY` 注入，絕不寫入檔案或 repo | 安全規則（金鑰來源 `%USERPROFILE%\Documents\nvidia_key.txt`） | 安全 | 使用者 |
| D-010 | 2026-11-18 | 導入 `Sandflow-ai/sand3d`（Apache-2.0）至 `tools/sand3d/` 與 `gamedev-skills/awesome-gamedev-agent-skills`（Apache-2.0）至全域（`~/.gemini/config/skills`、`~/.grok/skills`）及工作區（`.agents/skills/`）；捨棄 `neilsonnn/image-blaster` | `sand3d` 提供可商用參數化掃掠／放樣建模能力；`awesome-gamedev-agent-skills` 補充 `level-design`、`create-game-assets`、`godot-shaders`、`godot-3d-essentials`、`game-docs` 規範；`image-blaster` 綁定非商用條款之 `hunyuan-3d` 與不可編輯 `.spz` 點雲（違反 GDD Q382/Q393） | 工具鏈／Skills | 使用者 |
| D-011 | 2026-11-18 | 主島視覺與空間定位採 `/grill-me` 五項決議：維持 70~90m 單一展示主島、「雲野風柔和波浪草丘＋密集花園聚落」、混合式植被（大樹平滑雲朵漸層樹冠 `smooth=True` 零尖刺＋五色圓瓣大花圃）、低空晨霧與高空丁達爾光束、奇幻發光生靈（光之水鹿、發光長耳小精靈、漫天光蝶） | 解決平坦綠桌布空白感、尖刺葉片塑膠玩具感與缺乏生命力問題，對齊使用者自繪概念圖與《Sky 光·遇》柔和神祕氛圍 | 主島美術／植被 | 使用者 |
| D-012 | 2026-11-18 | 確立 Blender `.glb`（40% 幾何與基礎色票）與 Godot 4.7 `gl_compatibility` 即時 `gdshader`（60% 質感與動態氣氛）分工架構 | 標準 glTF 2.0 無法保存深度消融、風吹草浪、朝上面自動覆苔與岸邊白沫；`gl_compatibility`（Android 目標渲染器）雖不支援 SDFGI/SSIL/SSR/Volumetric Fog，但可藉由 `hint_depth_texture` 與自訂 `spatial` Shader 低耗能達成《光·遇》軟雲海與環境層次 | 資產管線／渲染 | 使用者／討論共識 |
| D-013 | 2026-11-18 | 主島「真實世界形態（World Logic & Physical Causality）」四大修正準則：完整水循環因果（湧泉→水潭→推動水車＋梯田灌溉渠→雙懸崖瀑布）、`s3d.sweep`/`loft` 100% 連通道路與控制室地表入口、迎風淨空風車高崗、地形順應聚落等高線與簡化碰撞代理 | 修正目前「為正面鏡頭擺設佈景卻違反物理與生活動線」的問題（如水潭無源頭、水車架在旱地、小屋與星環無路相通、樹林擋住風車風口） | 關卡動線／Blender 重構 | 使用者／討論共識 |
| D-014 | 2026-11-21 | 確立主島場景由「模型拼裝」轉型為「遊戲場景設計」創作計劃規則書（`docs/guides/SCENE_DESIGN_CREATION_RULEBOOK.md`） | 解決 AI 程式化拼裝、道路生硬、房屋缺乏地基與庭院、地形三角面雜亂、植被散亂等問題；確立道路與地形優先、模組化生活場景、四階段修改流程與四格美術目標參考 | 資產管線／場景設計 | 使用者 |
| D-015 | 2026-11-23 | 主島視覺與全宇宙空間尺度重定案：拆除主島歐洲農舍村莊聚落（V5～V7 保留封存為歷史回退基準），主島改為「純粹自然大尺度草海地貌＋一座嵌岩主要古石室＋嵌地圓形符紋石壇＋島腹核心控制室」；主島回歸 180～240 m 級宏大起伏草丘與鏡面水潭、石室拱門 7～10 m（角色 4～6 倍高）、鋪滿全坡之 MultiMesh 立體風吹草海與小白花、遮天巨型立體積雲壁與無邊雲海、冷暗暖亮情緒光影與柔和 Glow（Steam 高畫質預設＋手機／網頁 `gl_compatibility` 降級開關），角色改採原創極簡披風旅人剪影 | 使用者審閱 V7 與群島截圖後反饋現況過小、具玩具感、歐洲小屋與核心氣質不合；明確對齊《Sky 光·遇》級宏大治癒自然美學與空間尺度，並以此承載《浮光群島》獨有的單機離線故事探索、獨立拼圖歷史與世界復甦（100% 原創資產，嚴禁拆解或複製他作遊戲檔案與專有符號造型） | 場景美術／空間尺度／渲染管線 | 使用者 |
| D-016 | 2026-11-23 | 正式簽核三套官方光環旅人 3D 外觀（`dawn_light` 預設／`meadow_explorer`／`starlight_night`）與 LookDev v2 主島自然美學標準並安裝至 `game/assets/`；移除無引用之舊版旅人著色器（`traveler_body.gdshader`、`traveler_cloth.gdshader`）；核准串行推進三大下一階段（A. 主島島底「倒懸青瀑」遠近 LOD 與水霧＋瑞士刀輕量探索互動＋Android 優先觸控 HUD；B. LookDev v2 視覺標準重建大尺度四座探索島與五島跨島飛行整合；C. Android APK 匯出設定與 AVD 實測），同時維持 `FloatingIslands_World_Story_and_Setting_Draft_v0.1.md` 未核准擴寫內容不進正史與 V5～M4 歷史基準封存 | 使用者審閱三套光環旅人三視圖、飛行姿態與 LookDev v2 實景截圖後明確全數同意，要求依序落地正式資產、主島互動與觸控、五島大尺度探索與 Android 實機驗證 | 角色美術／主島與探索島資產／操作 UI／Android 匯出 | 使用者 |
| D-017 | 2026-11-23 | 經 `/grill-me` 六題訪談正式核准第二階段世界故事定案（`docs/Stage2/approved/WORLD_STORY_CANON_v1.0.md`，不動封存 GDD v2.4）：(1) 保留 `Q153D` 三人分屬三島（澄樹主歸水域島並曾造訪森林石渠留痕、木鈴歸森林島、嵐序歸高空島），三篇作者原創故事全文與口頭禪逐字不改；(2) 歷史採三層留白因果（確認管控衝突引發政權瓦解與失修，但重大自然異變真因、主島誕生機制與古人去向刻意留白，不設終極反派或虛構年代）；(3) 「世界之聲」定為非人格化環境聲景與童話比喻，寒地岩層保留 1 處極安靜之未命名遠古巨獸抽象痕跡彩蛋（無地球恐龍與全滅定論）；(4) 瑞士刀「狩獵」正式轉譯為非戰鬥野外追蹤與友善互動／收容，零傷害並完全相容 GDD 無戰鬥規則；(5) 倒懸青瀑採自然岩層滲流與遊戲內水文，另核准可放置出水小道具為未來獨立擺設；五行八卦僅作開發幕後空間設計概念，嚴禁寫入遊戲內文本與玩家說明；群島僅區域微幅漂移不撞毀家園；(6) 核准《聽見群島的日子》總敘事、三段自願環境演出與開放式摘要，並立刻實裝進 LookDev v2 五島世界（Stage D） | 經使用者六題逐項決議收斂 `FloatingIslands_World_Story_and_Setting_Draft_v0.1.md` 全部待審與衝突項，確立非強制、無 NPC、零劇透之童話環境敘事正史並推進引擎實裝 | 世界正史／Stage 2 文件／五島環境演出／故事 UI | 使用者 |
| D-018 | 2026-11-24 | 正式核准 Phase H 三項決議：(1) Elffont 精靈文（岩／蕨）商業內嵌 APK／AAB 授權已獲 justfont 書面確認（證據：`docs/Elffont授權使用.pdf`，免費商用內嵌許可；建議署名「字型：精靈文 Elffont（岩／蕨）｜做作的Daphne × justfont」），核准將 `LoreTextDisplay` 注音／精靈文切換接入 `StoryMemoryOverlay`；(2) 核准走「玩法補完線」依序實作 B1～B6（標題主畫面與多存檔槽、精靈文故事體驗、玩法深度補齊）；(3) 核准 C 項世界故事擴充參照 `docs/Player and Storys/Driftlight_Isles_World_Story_Review_v0.2.md`（與 D-017 正史調和，保留既有五處記憶與三篇原文，採用承光與森鈴／流澄／雲絮／霜眠設定），故事呈現採靜態繪本圖片或 3D 人物實拍靜態圖文（無需製作動畫） | 取得字型商業內嵌書面許可後解除精靈文字型封鎖，確認先補完核心啟動與多存檔體驗再推進故事擴充，並採低資源靜態繪本圖文以兼顧行動端效能與風格一致 | 多存檔槽／標題畫面／字型與故事 UI／世界故事擴充 | 使用者 |
| D-019 | 2026-11-26 | 正式 BGM 擴充為 12 首潔淨坂本龍一風格原創循環配樂（6 種情境各 2 首獨立曲目：主島晴日、主島星夜、森林、水域、高空、寒地）；自動情境模式進入各場景／切換日夜時從對應 2 首中隨機擇 1 首循環播放；另於設定介面與 `UserSettingsManager` 新增「主島自訂配樂（`home_bgm_track_id`）」，允許玩家從全部 12 首中自選主島專屬循環配樂（切往探索島仍維持各島二選一隨機） | 經使用者親耳試聽定案（核可 `warmref_day_s82103`、`warmref_night_s82201`、`warmref_night_s82203` 潔淨暖琴和弦微露主旋律路線），擴增為每情境雙曲輪替以提升長時間探索與建造之耐聽度，並提供主島專屬自訂配樂能力 | BGM 資產管線／`MusicCatalog`／`MusicManager`／`UserSettingsManager`／`SettingsOverlay`／音訊測試 | 使用者 |
| D-020 | 2026-11-27 | 確立跨島橋梁與連接三軌機制區分（`CORE-12`）：保留「可斷式光橋」（跨島通行、允許島嶼獨立漂浮、超距自動柔和斷聯，預設斷聯距離 `295 m` 作為可調整工程參數 `exploration_bridge_break_distance`，斷橋或主島帶離前須先安全護送橋上旅人）、「實體剛性橋梁」（維持 GDD 剛性航行群組與島嶼共同航行能力）與「繩索」（柔性牽引）三種機制，不得以可斷式光橋取代或取消剛性連接能力 | 兼顧探索島獨立漂浮與可步行通行之便利，同時完整守護 GDD 主島與子島剛性連結共同航行規格，並消除超距斷橋時橋面自腳下抽離導致旅人墜空風險 | `IslandCoreSystem`／跨島連結與子島航行／核心控制系統 | 使用者 |
| D-021 | 2026-11-27 | 確立觀賞魚缸簡化自然棲地判定與溫和繁殖規則（`HOME-01`）：以魚缸容量（上限 6 條）、水質、溫度（島嶼氣候）、水生植物、魚群密度與物種適應性 6 項條件評定健康狀態與活動力；環境適合且具相容同種個體時可自然繁殖，達棲地承載量即停止繁殖；環境不適時降低活動力與健康狀態；不引入繁瑣日常餵養、換水或強制維護機制；不因玩家長時間離線直接造成觀賞生物大量死亡；永久保護命名生物 | 符合治癒慢生活與非懲罰性離線設計理念，以直覺自然棲地回饋取代日常打卡照護與懲罰性離線死亡，同時維持活魚單一歸屬與命名夥伴保護 | `HomeFurnitureSystem`／`FishCatchSystem`／`DriftlightWorld` 會話結算 | 使用者 |
| D-022 | 2026-11-27 | 確立天然水域自然循環鑿冰採集原則（`FLUID-08`）：當天然水源與自然結冰條件持續存在時，允許玩家自由重複採集可再生冰資源，不設人工冷卻時間、每日限額或強制上限；嚴守水文與資源守恆，杜絕同一冰塊重複取得或透過存讀檔複製（對齊 `FLUID-04` 原子回滾與 1:1 水冰轉換） | 尊重自然循環可再生資源直覺，避免破壞悠閒節奏的人工限流，同時以單一原子扣減與存檔回滾守衛資源守恆 | `DynamicFluidSystem`／`WorldMaterialHarvester`／冰水循環與取材系統 | 使用者 |
| D-023 | 2026-11-27 | 確立拔除耳機全遊戲音訊嚴格保護與階段排程（`AUDIO-05`／`AUDIO-06`、`CORE-14`）：拔除耳機後建立獨立保護狀態 `noisy_protection_active`，同步暫停全部遊戲音訊（BGM、環境聲、天氣音、樂器與 2D／3D SFX）且不暫停遊戲世界、不改動 `Engine.time_scale`；禁止 `FOCUS_GAIN`、短暫通知結束或其他焦點事件自行解除保護而改用喇叭外放；僅於重新接上耳機路由或玩家主動確認使用喇叭（`confirm_speaker_playback()`）後才允許恢復，並遵守原有靜音與五分軌音量設定。另確認 `CORE-14`（`CLIMB` 抓邊攀爬、星圖五島固定傳送）保留規格、待主要系統穩定後另行排程 | 防止行動裝置於公共場域拔除耳機後遭系統通知或焦點回歸意外觸發喇叭外放，將音訊保護覆蓋至全部 5 類遊戲音訊；並聚焦優先穩固核心系統後再排程非阻塞探索擴充 | `AndroidAudioFocusBridge`／`WorldAudioDirector`／`WorldSfxSystem`／`MusicManager`／`WorldAmbienceSystem`／後續探索排程 | 使用者 |
| D-024 | 2026-11-27 | 核准將較高邊緣抓邊攀爬 `CLIMB`（無耐力、鍵盤與手機觸控、5 步碰撞淨空與 9 骨彈簧姿態）提前納入本階段實作，星圖五島固定落點傳送／多圖層視角與進階釣魚拉線手感維持後續排程 | 使用者明確指示將原 `D-023` 排程中之攀爬納入本次實作 | `traveler.gd`／`traveler_appearance.gd`／`test_phase_p2_climb_fluid_bridge.gd` | 使用者 |
| D-025 | 2026-11-28 | 全數通過並正式接入 38 組 100% CC0-1.0 離線混音 48 kHz 音訊資產（`audition_pack_v8`：三款樂器 45 音檔含中音林風竹笛 C3–C5、音樂會豎琴雲翼星琴 C4–C6、柔玉映水石磬 C4–C6；8 組 UI 與 27 組控制動作 SFX 共 48 音檔）；三款樂器與 35 組效果音皆先完成跨組感知響度統一對齊（樂器 PL `-23.0 dB`、效果音 PL `-33.1` 至 `-27.5 dB`、`ui.close` 依指定加強至 `-22.0 dB`）再接入，且 SFX／UI／Instrument 匯流排零即時殘響後製，僅於 `InstrumentPlayer` 保留連續音符殘響抑制；移除過往廢棄試聽包 `audition_pack_v1`～`v7` 與 7 組無引用舊罐頭 SFX | 取代原罐頭合成音效與公式合成樂器，消除音量忽大忽小與竹笛豎琴干擾，符合治癒原聲聽感與商用 CC0 授權規範 | `game/assets/audio/`、`game/resources/audio/`、`game/scripts/audio/`、`driftlight_world.gd`、音訊測試 | 使用者 |
| D-026 | 2026-12-05 | 核定並完成 R1–R7 全方位體驗最佳化實作：(1) R1 依 `left_handed` 鏡像配置半區浮動搖桿（`_floating_stick_origin` 與 `regions[&"stick"]` 分離）＋嚴格雙指 `CAMERA_DRAG` 捏合隔離＋短按跳躍／長按 `0.28 s` 起飛；(2) R2 透過 `set_build_mode_active(true)` 解除建造視角鎖定以維持人物中心環繞、底部緊湊停靠面板不遮中央，並支援點選構件／綁定群組／家具（`HomeFurnitureSystem`）／水道具／工作台進行移動、旋轉、拆除、解綁與關閉清選框；(3) R3 修正釣魚提示泡泡米白底米黃字對比為深棕／赤陶並補充動態規則與防重疊、新增自我掛載 `ToolFeedbackFX` 單一 `MultiMeshInstance3D` 碎屑池及採集實例回彈閃白變色；(4) R4 於 `storybook_soft_prop.gdshader` 以局部軸與 `INSTANCE_CUSTOM` 實作零額外 draw 之 LOD1 生物動態，並以共用 `Eco_BlinkLids`（`0–1` draw）實現 LOD0 自然眨眼與張望覓食節奏；(5) R5 建立 `StorybookStyle.apply_close_icon_button()` 統一全站 `✕` 關閉鈕、精簡頂欄與 `SettingsOverlay` 三大常駐子分類；(6) R6 採依 `crossfade_sec` 比例縮放之單軌順序淡出停頓淡入（`0.45s / 0.15s / 0.85s`）＋ `WorldAmbienceSystem` 多來源 keyed 閃避（保護 Android 焦點）；(7) R7 確認全數為既有 MIT／CC0-1.0／SIL OFL 與原創程式碼，無須新增外部授權資產或額外 UI 頁 | 解決實機截圖曝露之固定搖桿誤觸、建造旁觀遮擋與殘留選框、釣魚文字對比不可讀、採集僅單調縮小、LOD1 生物靜止、介面擁擠與雙 BGM 疊播／環境音互搶問題，同時維持 GDD v2.4、Stage2 凍結與 GLES3 draw／燈光預算 | `game/scripts/ui/`、`game/scripts/player/`、`game/scripts/lookdev_v2/`、`game/scripts/building/`、`game/scripts/ecology/`、`game/scripts/effects/tool_feedback_fx.gd`、`game/scripts/audio/`、`game/scripts/world/`、`game/shaders/lookdev_v2/`、`game/tests/`、`tools/verification/test_manifest.json` | 使用者 |
| D-027 | 2026-12-08 | 完成 Wave 5 3D 美術重製與操作手感整合定案：(1) 建立 Three.js → glTF/GLB（`tools/three_asset_studio/`）幾何生產管線，重建浮石島（`prop_floating_islet.glb`）、主島樹木與滝藤（`lookdev_v2_sanctuary.glb`、`lookdev_v2_waterfall.glb`）、16 件採集／建築／水具／工作台擺設與 8 份生物 LOD1（含帶 `UV.x` 有號翼軸與 `UV2.x` 振翅權重的 `creature_winged_fish_lod1.glb`），並對齊全部 manifest；(2) 嚴格保留 D-016 三套官方光環旅人本體幾何（`tools/blender/build_player_traveler_v2.py` 與 `game/assets/player_traveler_v2/*.glb` 0 diff），僅修正開翼飛行披風反折（改為向後流動＋金暖逆光邊＋折裡遮色）與背包防穿模；(3) 採定開翼飛行俯仰方案 1（W／上推俯衝蓄能 `_glide_energy`、S／下推拉起爬升、平飛微沉 `-0.35`、支援 `invert_flight_pitch`），搭配地面加減速曲線、0.12s 跳躍緩衝、閉翼升力鍵與 1.2s 可讓渡自動跟隨鏡頭；(4) 依《Sky》與 `VISUAL PLUS v1.0.0` 微調日夜光影、積雲、水域與霧氣，並劃出主島 `(13.2, 31.0)` 挖坑淨空區與修剪草簇／花瓣冗餘三角面以守住低／標準畫質繪製預算 | 解決幾何畸變、開翼披風碗狀反折、野生生物重疊靜止與占用主島挖坑點／超出 Stage F5 260k 圖元上限問題，同時嚴守 D-016 官方旅人造型不變與 GDD v2.4／Stage2 正史凍結 | `tools/three_asset_studio/`、`game/assets/`、`game/scripts/lookdev_v2/`、`game/scripts/player/`、`game/scripts/ecology/`、`game/scripts/world/`、`game/shaders/lookdev_v2/`、`game/tests/` | 使用者 |
| D-028 | 2026-12-12 | 核准 UI Design System v4.0 混合視覺方向（`/open-design` ＋ Codex `codex-plus` 選型）：(1) 全站 16 套功能／探索／操作／系統 UI 採「方案 A：星穹琉璃與古銅星盤」（半透明深暮靛琉璃玻璃 `#122338`／`#1A314C` 透出實景 3D 浮島、古銅暖金星紋角飾 `#E7BE66`/`#FFE8A6`、鏡潭青光能軌 `#5AD2DC`、櫻粉微點綴 `#F3A2BE`、高對比象牙白字 `#FFF9EC`、星塵動態霧化背景著色器）；(2) 3 套典籍閱讀介面（群島探索圖鑑、故事記憶、區域復甦慶祝）採「方案 C：精裝彩繪童話典籍」（深胡桃木古銅書脊 `#3F2E24`/`#2C201B`、水彩雲海頁首彩帶、暖金紋理羊皮紙 `#F7E5BF`→`#E7CAA3`、絲帶書籤頁籤與壓印蠟封按鈕 `#A74954`）；(3) 導入 16 枚原創多層次烘焙遊戲圖示與 9-Patch 工藝元件紋理（`game/assets/ui/v4/`），完整保留 GDD v2.4 Q356–379、既有觸控熱區／飛行手感與零註解／零回歸契約 | 使用者指出 v3.0 全面米白素面視覺仍過素、缺少遊戲風格與色彩層次，經 Codex 產出三套實景樣圖與 16 枚範例圖示後，正式拍板採 A＋C 混合架構兼顧探索奇幻氛圍與閱讀繪本質感 | `game/assets/ui/v4/`、`game/shaders/ui/immersive_backdrop_blur.gdshader`、`game/scripts/ui/`、`tools/asset_pipeline/bake_v4_ui_assets.py` | 使用者 |
| D-029 | 2026-12-12 | 核准全遊戲 19 套 UI 升級為 v5.2「星軌浮陣（Celestial Starlight + 基礎 SVG）」設計系統（取代 D-028 的雙系統實心框與古銅角飾）：(1) 融合 P1 v5.0 的《光遇 Sky》輕盈無重框氣質（星軌弧線導覽、柔弧星絲滑桿＋四面晶體旋鈕、下緣配樂模式星弧、弱邊界暮夜透霧讓 3D 浮島與旅人透出）與 P1 v5.1 的手機整齊可讀性（單行英雄「總音量」領銜 5 條垂直對齊子音軌、右對齊等寬數值、提高手機字級與 44–48 px 觸控熱區、5 px 細金捲軸）；(2) 導入 57 枚統一 `32×32` 圓筆基礎 SVG 圖示庫（`game/assets/ui/v5_svg/`，透過 `CelestialStarlightKit` 動態 DPI 銳利載入）取代制式按鈕；(3) 顯而易懂的操作改為純圖示去冗余文字（行動 HUD 右下展翼／閉翼／推進、隱藏與還原眼、設定加減／靜音／試聽／設為主島／選用、星圖與觀景縮放重置關閉、存檔返回、圖鑑跳轉），全 19 套介面統一星夜霧底並完整保留 GDD v2.4 功能與零註解／零回歸契約 | 使用者審閱三套 Sky 風格提案與 v5.1 手機版後，以紅白圈註明確拍板「柔和帶點整齊、基礎 SVG、明確圖示可省略文字」，並核准一次套用至全遊戲 19 套 UI | `game/assets/ui/v5_svg/`、`game/scripts/ui/celestial_starlight_kit.gd`、`game/scripts/ui/storybook_style.gd`、`game/scripts/ui/storybook_art_catalog.gd`、`game/scripts/ui/*.gd`、`tools/ui/build_v5_svg_icons.py` | 使用者 |
| D-030 | 2026-12-12 | 核准全遊戲 19 套 UI 升級為 v6「繪本無框 × 光遇星光（Frameless Storybook × Sky Starlight）」設計系統（接續 D-029，全面消除繪本故事插畫與遊戲 UI 之間的風格落差與多餘邊框）：(1) 以三組情境霧色取代單一深藍底，包含 `THEME_WARM_STORY` 暖米繪本薄霧＋`soft_edge_feather.gdshader` 插畫四邊羽化與開放細金角飾（故事記憶、復甦慶祝）、`THEME_OLIVE_GUIDE` 暖橄欖金暈標本展台與左欄金色星軌垂直對齊清單（群島探索圖鑑）、`THEME_CELESTIAL` 清透星光暮藍霧面（設定、星圖、工作台、夥伴聖所、島心控制、存檔槽與所有對話框）；(2) 設定頁採左星軌弧線導覽、6 條垂直對齊柔弧星絲滑桿＋四面多面體星晶旋鈕（收於背景旅人上方）、右下彎弧配樂三模式（圖示垂直置中對齊彎弧金點）與單行曲目清單，精簡版 `854×480` 收為單排 5 頁籤；(3) 行動 HUD 頂端展開雙排純星線浮空捷徑（零暗盒）、右下新增 `hud_thrust_glyph.svg` 與 `hud_jump_glyph.svg` 向量純圖示配深青柔霧與亮輪廓、釣魚張力區改徑向柔霧；(4) 全站移除按鈕外框與孤立底點改為純文字／圖示流光底線，補齊關閉鈕 `×` 亮天光暗暈與次要羽化面板內距，完整保留 GDD v2.4 功能、Elffont／`Parchment`／`StorybookStyle` 契約、44 px 觸控熱區與零註解／零回歸規範 | 使用者檢視實機截圖指出故事插畫與介面風格有落差、部分按鈕與對話框仍殘留暗盒與雜亂對齊，要求請 GPT（`codex-plus`、`gpt-6.2-sol high`）產出四張 v6 視覺基準圖並核准以此全面重建實機 UI | `game/shaders/ui/soft_edge_feather.gdshader`、`game/assets/ui/v5_svg/hud_thrust_glyph.svg`、`game/assets/ui/v5_svg/hud_jump_glyph.svg`、`tools/ui/build_v5_svg_icons.py`、`game/scripts/ui/celestial_starlight_kit.gd`、`game/scripts/ui/storybook_style.gd`、`game/scripts/ui/storybook_art_catalog.gd`、`game/scripts/ui/*.gd` | 使用者 |
| D-031 | 2026-12-13 | 核准撤換 Godot 原生啟動圖示並落地「7 組世界觀 Live2D 分層動態開場載入」與「遊戲 App 圖示選項 B（Android Adaptive 分層升級）」：(1) 以 `gpt-6.3-astra` 產出 7 張 16:9 世界觀開場主視覺（`s01` 高空島實景星儀、`s02` 主島全景倒懸青瀑、`s03` 星夜鏡潭倒影、`s04` 水域島月光沉沒古列柱、`s05` 古石室櫻影與倒懸瀑、`s06` 旅人與雲坡綿羊、`s07` 森林島晨霧古木石渠），再由 Nano Banana 3 逐張拆為 4–5 層獨立透明圖層（共 30 張裁切圖層＋`boot_static.png`＋`boot_splash_catalog.json`）；(2) 以 Godot 原生 2D 拆層＋`live2d_boot_layer.gdshader` 實作零外部 SDK 授權依賴之 2.5D 呼吸、雲漂、水波、瀑布流光、樹冠微擺、視差與粒子動態，由 `boot_splash.tscn`（`run/main_scene`）隨機輪播並以 `ResourceLoader.load_threaded_request` 非同步載入 `driftlight_world.tscn`（`project.godot` 同步指定 `boot_splash/image="res://assets/ui/boot_splash/boot_static.png"` 與 `#10263E`）；(3) 依 `gpt-6.3-astra` 圖示審查建議採選項 B，保留晨光旅人崖畔核心構圖並校準 Phase 2 R16 色溫，產出 `game/icon.png`（512×512）、`android_icon_192.png` 及正式分離之 `android_icon_fg_432.png`（實測最大半徑 `123.26 px <= 132 px` Android 66dp 安全圓）、`android_icon_bg_432.png`、`android_icon_mono_432.png` 並接線至 `export_presets.cfg` | 撤除 Godot 原生藍色機器人冷啟動圖示並以世界觀 Live2D 動態載入銜接主世界；修正既有 `android_icon_432.png` 前後景重疊、頂端星芒超出 66dp 安全圓 23px 與缺少單色層缺陷 | `game/project.godot`、`game/export_presets.cfg`、`game/icon.png`、`game/assets/ui/android_icon_*.png`、`game/assets/ui/boot_splash/`、`game/shaders/ui/live2d_boot_layer.gdshader`、`game/scripts/ui/live2d_boot_splash.gd`、`game/scenes/boot/boot_splash.tscn`、`tools/ui/build_boot_splash_and_icons.py`、`game/tests/test_live2d_boot_splash_gl.gd` | 使用者 |
| D-032 | 2026-12-14 | 使用者核准對齊本機 Steam《Sky 光·遇》預設飛行操作（取代 D-027 第 3 項舊反向俯仰預設）：(1) 將開翼預設俯仰（`invert_flight_pitch = false`）改為搖桿上推／`W` 爬升、搖桿下拉／`S` 俯衝，保留 `invert_flight_pitch = true` 供反轉玩家切換；(2) 新增無限飛行之雙模式統一拍翅 `request_wing_flap()`（閉翼 0.50 s 上升 0.95 m 並於顯式下降時即時讓位；開翼單拍完成 0.68 s 推進爬升脈衝且長按連續銜接，單拍跨週期分段積分維持 30/120 Hz 一致性）；(3) 調校俯衝滑翔動量延續、懸停切開翼優先對齊鏡頭水平前方、統一鏡頭靈敏度入口 `orbit_camera_by_delta()`、`get_flight_hud_state()`／`flight_hud_state_changed`／`wing_flap_started` HUD 契約與開翼鞋子貼合披風核心修正（`_apply_flight_foot_tuck()`） | 解決實機手機測試中開翼推上直衝雲海、開翼短按拍翅無反應、閉翼點擊無回饋、觸控鏡頭忽略靈敏度及開翼雙鞋懸空脫離問題；嚴守 GDD v2.4 無能量條與閉翼定點懸停原則 | `game/scripts/lookdev_v2/traveler.gd`、`game/scripts/player/third_person_controller.gd`、`game/tests/test_art_traveler_flight_motion.gd`、`game/tests/test_flight_carry_feel_extension.gd`、`game/tests/test_flight_takeoff_landing_audit.gd`、`game/tests/test_lookdev_v2.gd`、`game/tests/test_world_v2_archipelago.gd` | 使用者（經 `@coordinator` 核准對齊 Sky 預設） |
| D-033 | 2026-12-16 | 動物眼睛只呈現暖金色光點，像森林裡的精靈 | 取代交接版暫時無眼的處理，保留精靈感 | 生物、魚類、預備生物及遠景模型、眼部著色與眨眼位置 | 使用者直接指定 |
| D-034 | 2026-12-22 | 正式核准全面轉向繪本 2.5D 與方向 B 日式淡墨水彩手繪：(a) 由 3D Low-Poly 原地改寫為純 2D 3/4 斜俯視繪本 2.5D（`Node2D`＋`Y-Sort`＋多層視差雲海）；(b) 唯一美術憲法為方向 B 日式淡墨水彩手繪（參考 `build/ui_v7_design/v7_1_B_ink_wash.jpg`：細鋼筆墨線 `#3D322A`＋低飽和礦物淡彩，嚴禁 AI 澎潤高光／糖果金邊／歐式村莊／風車，旅人無手無袖口，生物微光圓點眼）；(c) UI v7.1 採暖木 `#241C17` 邊緣透明遮罩＋BotW 方形圖示格與分離底部快選列＋Hollow Knight 1px 啞光黃銅 `#D4B475` 髮絲線與無框分頁；(d) 既有 35 張故事插圖一併重繪統一為方向 B 淡墨手繪 | 統一世界場景、角色、生物、UI 與故事插圖的繪本淡墨視覺語言，並消除 3D 與介面風格落差、降低行動端渲染負擔 | `game/scenes/`、`game/scripts/`、`game/shaders/world_25d/`、`game/assets/art_25d/`、`game/assets/ui/v7/`、`game/assets/ui/story_illustrations/`、`tools/art_25d/`、`tools/ui_v7/` | 使用者 |
| D-035 | 2026-12-23 | 經 `/grill-me` 訪談核准 2.5D 積木化、18 件家具接入、單鍵推進飛行與 35 顆故事石／星盤：(1) 刪除 3 支零引用死碼檔（`smooth_terrain_mesher.gd`、`island_flora_builder.gd`、`test_traveler_resources.gd` 含 `.uid`），不保留獨立預覽小視窗直接接入主線 `main.tscn`；(2) **飛行與觸控映射覆蓋 GDD `03_CHARACTER.md` Q102/Q110/Q97（不改動封存 GDD 原檔）**：不設獨立上升／下降鈕，手機右側僅留「飛／推進」單鍵＋「展翼／收翼」鍵（＋情境互動鈕），隱藏 `DescendBtn`/`RollLeftBtn`/`RollRightBtn`；收翼（`CLOSED_HOVER`）為預設起飛態並定點懸浮微調；展翼（`OPEN_GLIDE`）不懸停，方向鍵左／右平滑轉向、上／下爬升／俯衝，按住單鍵加速、短按拍翅推進、放開平滑減速回基礎滑翔速；開翼翻滾改由右側空白區快速水平滑動（桌面保留 `Q`/`E`/`C`/`Ctrl`）；(3) 主屋空屋可拆並於建造分頁原址「重建主屋」（無材料花費且 UI 不標註「免費」）；(4) 35 篇故事全部統一以 `NARR-03_bookmark_stone` 散落各島（1 石＝1 篇，移除整島解鎖），`StoryReaderOverlay` 新增「星盤」總覽頁（5 座島星座連線、35 顆獨立星點，未發現僅標「未解鎖」不劇透） | 依使用者本次明確拍板對齊極簡飛行操控、統一故事石探索與無劇透星盤筆記本，並清理多餘檔案直接落地主線 | `game/scripts/world/iso_block_renderer.gd`、`voxel_island.gd`、`world_manager.gd`、`game/scripts/gameplay/home_cottage.gd`、`building_system.gd`、`furniture_25d_renderer.gd`、`home_furnishings.gd`、`fishing_gathering.gd`、`game/scripts/sandbox/sandbox_furniture_placer.gd`、`sandbox_flight_player.gd`、`game/scripts/core/flight_mode_logic.gd`、`game/scripts/player_controller.gd`、`game/scripts/main.gd`、`game/scripts/ui/main_hud.gd`、`story_reader_overlay.gd`、`game/tests/` | 使用者 |
| D-036 | 2026-12-24 | 專案重新開始，用 Blender 製作資產、Godot 製作 3D 開放世界：(1) 規格與美術以 `docs/`、`assets/art_bible_concepts/`、`assets/art_masters/` 為主要基準；(2) 舊程式、舊 3D 資產、Three.js 原型與舊 Git 紀錄不沿用；(3) 保留 `build_apk.bat`；(4) 淡墨水彩圖、故事圖與三視圖整理到 `assets/`；(5) D-034 (a) 的純 2D 表現層與 D-035 (1) 的 2.5D 積木化失效。淡墨水彩用在 3D 的程度、D-034 (c) 的 UI 與 D-035 (2)～(4) 是否沿用尚待使用者決定 | 使用者認為過往產物都不合格，要求以 3D 開放世界重來 | 全專案 | 使用者 |
| D-037 | 2026-12-24 | 3D 畫風定案為「柔和版 D」，補上 D-036 留下的淡墨水彩程度：(1) 以簡潔造型的 3D 為底，邊角圓潤、平滑著色、頂點漸層上色，避免明顯的幾何折面；(2) 採低飽和配色；(3) 只有近景物件與旅人加細墨線，遠景不加線；(4) 不採全畫面水彩暈染與紙紋；(5) 色票與造型參考 `assets/blender/style_sample_v01/kit.py` 的 `D` 與 `renders/island_D_*.png`、`traveler_D_3view.png`。下一步只做「旅人＋石拱門」減面小區放進 Godot 驗證，不擴大製作 | 使用者看過 A（low-poly）、B（水彩）、C（混合）後要求更柔和，看過 D 後同意定案 | 3D 模型、材質、燈光、墨線與後續資產製作；D-034 (c) 的 UI 與 D-035 (2)～(4) 仍待決定 | 使用者 |
| D-038 | 2026-12-24 | 小區畫面通過，開始實作第一個里程碑：(1) 使用者接受旅人＋石拱門小區在 Godot 的柔和度；(2) 淡墨水彩用於故事圖片，不套在 3D 畫面；(3) 岩壁改為逐像素岩層紋理，修正頂點上色造成的模糊；(4) 由 Claude 統籌，codex 與 agy 分工，範圍限第一個里程碑：主島、一座探索島、走跳飛、懸停、降落 | 使用者指出岩壁模糊，並要求開始分工實作 | `game/`、`assets/blender/`、`CLAUDE.md`、`assets/README.md` | 使用者 |
| D-039 | 2026-12-24 | M2 場景重建：(1) 第一里程碑尚未做實機驗收，即加入建造、釣魚與存檔；(2) 所有畫面渲染不可有銳利邊緣，一律圓滑，拉遠時外觀要融成一體，墨線放淡 (調整 D-037 第 3 項的濃度)；(3) Claude 負責邏輯與驗收、agy 做輔助小功能、codex 做美術。建造暫不消耗材料、魚名為暫定，屬實作暫行值 | 使用者指示重建整體場景與操作流程，並指出本專案是溫馨探索 | `game/`、`assets/blender/`、`docs/` | 使用者 ((1)～(3))；暫行值待確認 |
| D-040 | 2026-12-25 | 使用者指示自行討論並實作飛行、水域、操作介面與周邊功能，不逐項詢問。代理採用的暫行值（待使用者確認）：(1) 開翼上推爬升（沿 D-032），設定可反轉；(2) 閉翼與開翼短按拍翅；(3) 水域先用固定水體（主島旁新增天池浮島），尚未達成 GDD 完整動態流體；(4) 俯衝速度上限 20 m/s；(5) 無能量、無氧氣；(6) 水域與生態提前於第一里程碑之外實作 | 使用者 2026-12-25 原話要求完整實作與三次驗收 | `game/` | 使用者授權代理決定；各暫行值未逐項確認 |
| D-041 | 2026-12-25 | 使用者指示依 `docs/` 計劃書繼續做場景架設。代理採用的暫行值（待使用者確認）：(1) 依 GDD 第十四章 3.2 的職能候選新增四座探索島：河湖濕地、高空風域、岩層洞窟、冰雪寒地，加上原有林地島共五座；(2) 只做自然地景，不放遺跡、故事線索、島名與文明內容；寒地依 D-018 不放任何建物；(3) 濕地湖沿用固定水體（D-040 第 3 項）；(4) 島位距原點約 380～420 m；(5) 主島核心控制室、第六座觀測混合島、可登陸天體、地下水域與水下遺跡本次不做 | 規格要求 4～6 座主要探索島，架設前只有 1 座 | `game/`、`assets/blender/islands/` | 使用者授權場景架設；上列暫行值未逐項確認 |
| D-042 | 2026-12-25 | 使用者指示「做核心控制室」。依 `SCENE_STYLE_ELEMENT_CONTRACT.md` §2：主島南側崖面外加正面朝南的半圓拱室（開口 23.2 m、地板在廣場下 7.65 m）與有頂下沉石階（25°）。以附加模組完成，未改動主島原資產。只做場景，不含駕駛與自動航行玩法 |
| D-043 | 2026-12-25 | 使用者要求載入畫面改用封面圖。沿用舊專案匯入快取中的 `boot_static.png`（旅人立於水鏡，1280×720），放在 `game/assets/ui/boot/boot_cover.png`；是否即使用者所指封面待確認 |
| D-044 | 2026-12-25 | 使用者要求 3D 畫風比照故事插圖。取代 D-037 第 4 項與 D-038 第 2 項：3D 加入水彩顏料斑、低彩度偏紙色、近景邊緣暖褐、暖褐墨線、全畫面紙紋與淡暖邊。草地紋理取自使用者的 `storybook_meadow_tile.png`。codex 提供意見（agy 無輸出）。強度為代理暫定值，待使用者看過調整 |
| D-045 | 2026-12-25 | 使用者指示補完場景景觀與動植物動態。代理採用的暫行值（待使用者確認）：(1) 只放美術設定已有造型的野生物種，依棲地分配；(2) 夥伴與劇情生物（燼狐、霜語精靈、長耳精靈）不放；(3) 動物目前只是場景動態，不含第八章的族群、繁殖、命名；(4) 企鵝、雪熊、白霜狐依 D-018 只在寒地島 | 場景缺少動態 | `game/`、`assets/blender/` | 使用者（暫行值待確認） |
| D-046 | 2026-12-25 | 使用者指示旅人不畫翅膀、飛行以斗篷展開呈現（由「飛行操作邏輯重製」對話轉達）。爬升、拍動、收、展 4 顆按鈕改為斗篷造型 |
| D-047 | 2026-12-25 | 使用者指示按鈕改用 agy／codex 產製的圖片。codex 以故事插圖 `v02_h01.png` 為參考畫 24 顆水彩圓鈕，取代 SVG 顯示（SVG 保留作後備）。搖桿與文字按鈕不變 |
| D-048 | 2026-12-25 | 使用者確認載入封面是一組、隨機顯示。沿用 D-031 的 7 張主視覺（使用者已確認 7 張全部保留），只用靜態圖、不做分層動態；原生啟動畫面改為純深藍，不顯示圖片。取代 D-043 的單張封面 |
| D-049 | 2026-12-25 | 使用者要求整體畫風、UI 與畫面統一為故事插圖的水彩日式淡系。確認 D-044 覆蓋 `CLAUDE.md` 與 D-038「淡墨水彩不套在 3D」的限制並加強。歸納規則：(1) 色票：米紙 `#F3ECDC`、鼠尾草綠、灰褐岩、淡青水、薰衣草陰影，低彩度、不用純黑；(2) 邊線：暖褐細線；(3) 明暗：低對比，暗部偏紫灰，朝上面有米黃光斑；(4) 紙紋顆粒，畫面四角淡出到米色（跟晝夜染色）；(5) 天空帶淡雲暈，地平線以下不畫；(6) UI：米紙底、褐色細框、圓角略不對稱。強度為代理暫定值，待使用者看過調整 | 使用者原話「根據我的故事圖片的那種水彩日式淡系風格，渲染好整體 3D 物件場景」 | `game/shaders/`、`day_weather.gd`、`soft_theme.gd`、`touch_controls.gd` | 使用者（強度待確認） |
| D-050 | 2026-12-25 | 使用者指示：24 顆圓鈕改為手繪水彩剪影（不要向量死板，也不要寫實描繪），動作鈕一律用旅人剪影、不用羽毛；移動改為左側整區浮動搖桿、不顯示固定圓圈；整體顏色加深、減灰。取代 D-047 的按鈕圖，調整 D-049 以前的淡彩濃度 | 使用者原話 | `tools/make_buttons.gd`、`assets/ui/buttons/`、`touch_controls.gd`、`paint.gdshaderinc`、`day_weather.gd` | 使用者 |
| D-052 | 2026-12-25 | 使用者指示以子系統平行補完場景並逐頁調整 UI 版面。代理採用的暫行值（待使用者確認）原列於過程紀錄（已移除）的 `FLORA_REPORT.md`、`FAUNA_REPORT.md`、`UI_LAYOUT_REPORT.md` 各「暫行決定」段。外部工具分工由使用者指定：agy 做單一小程式與美術評分，codex 做美術校驗與小圖示 | 使用者原話 | `game/`、`assets/blender/` | 使用者（暫行值待確認） |
| D-053 | 2026-12-26 | 使用者選定並核准套用：UI 採 B 組「晨光金邊」；五項光影、手感與鏡頭；動物、植物、傢俱建材與場景地形的新外觀，綿羊加金鈴與編繩。草地使用者同意由黃綠調回翠綠。取代 D-045 以後「綿羊不加金鈴」的暫行值 | 使用者原話與 過程紀錄（已移除）、`OBJECTS_REPORT.md` | `game/`、`assets/blender/objects/` | 使用者 |
| D-054 | 2026-12-26 | 使用者選定 D 作為正式外觀，以立體水彩為底，融合淡彩遠景與晨昏金光。涵蓋現有 3D 物件，並授權調整部分 UI 元件和按鈕樣式。 | 讓遊戲、介面與故事插畫的風格連貫 | 遊戲世界、物件材質、共用介面，保留 D-053 的翠綠草地與原有操作 | 使用者選定方向，具體調色與按鈕細節待看圖 |

## D-051 動作鈕改為風與雲意象（2026-12-25）

- 使用者選定：9 顆動作鈕用無框淡彩的風、雲、水意象，不畫旅人、不用羽毛。已套用。
- 其餘 15 顆依樣張 `assets/art_masters/ui_sources/icons_sheet_approved.png`，使用者確認後已套用。
- 切圖工具 `tools/cut_icons.gd`；`tools/make_buttons.gd` 只再產生 disc 與 pill。
- 實機清晰度：未驗證。

## D-055 砂岩陶板按鈕與扇形排版（2026-12-26）

- 使用者選定 `assets/art_masters/ui_sources/sandstone_frame_approved.png` 的樣式與排版，並指示由 Claude 接手 UI 設計、排版與 3D 外觀，讓 3D 與 UI 更貼近。
- 取代 D-047、D-050、D-051 的按鈕圖與 D-054 的圓形按鍵外觀。D-054 的 3D 風格、D-053 的翠綠草地保留。
- 影響：`game/scripts/ui/`、`game/assets/ui/`、`game/shaders/`。

## D-056 空中施工與主島放養依 GDD 實作（2026-12-26）

- 原程式在起飛或懸停時取消手上的建材，與 GDD 第三章第 9 節「空中施工」衝突，改以 GDD 為準。使用者另指定施工中展翼也要保留建材預覽，避免誤觸。
- 釣到的魚可放入家園水域，依 GDD 第二章 7.1。使用者指定「隨地」：在任何地方都能把魚送回主島池塘。暫行值（待使用者確認）：每種最多顯示 8 尾，超過的仍計入數量。

## D-057 飛行操作重新設計（2026-12-26）

- 原因：使用者表示操控不順，並指定新的操作方式。10 個 AGY 角色討論兩輪，整理見飛行操作討論（過程紀錄已移除）。
- 使用者指定：左側不畫圓盤，改用滑動軌跡。右側固定圓鈕長按加速，放開沒有動力並懸停。直式展翼開關放在飛行鍵右上方。收翼往上飛，展翼往前飛。
- 取代 GDD Q110 的「收翼滑動飛行鍵升降」，以及 Q141 的展翼自動巡航 8～12 m/s。使用者 2026-12-26 指示同步修改 GDD，已更新為 v2.4.1。
- 由 Claude 定案、待實機確認：下降為按住飛行鍵往下滑；展翼滑停約 1.5 秒、12.5 公尺；懸停時左手可慢速微調位置。
- 影響範圍：角色飛行、跟隨鏡頭、觸控與鍵盤操作、說明文字。

## D-058 掉出島外的處理與細部規則入 GDD（2026-12-26）

- 使用者指定：掉出島外時懸停，並出現「回到平台」按鈕；玩家接手飛行後按鈕縮小。取代原本自動送回安全位置的做法。
- 使用者指示將已實作的挖地、積水、釣魚、建造、水域、採集與故事石規則寫入 GDD，已更新為 v2.4.2。數字仍是初始測試值。
- 待使用者決定：建造是否消耗材料。GDD 要求少量實體材料，遊戲目前不消耗。

## D-059 故事插畫風格的正面按鈕及三層音階（2026-12-26）

- 使用者要求整體按鈕改為純正面、薄透底、少字，重新安排大小與位置，包含設定頁。右上系統鈕依橘框貼近安全邊緣，飛行鍵對齊拇指。依後續紅圈與紅框，飛行鍵和開關一起內移，樂器面板向右收窄、向上加高。使用者指定的 agy 評審及裁定見評審紀錄（過程紀錄已移除）。
- 樂器依使用者指定固定為 7 欄 3 排，同一圖案，右上小唱名。這項指示取代舊版 15 個可彈音的介面限制。既有音檔仍保留，新增的 6 個高音由高音 do 在播放時移調。
- 影響範圍包含觸控顯示、選單、背包、圖鑑、地圖、故事、設定、演奏鍵、旅人姿勢和相關測試。飛行判定、建築規則、釣魚、窪地、存檔格式與正史沿用現況。

## D-060 建造消耗材料與原型建材（2026-12-27）

- 使用者指定：建造要消耗材料。玩家可以直接拿原型建材搭建（例如用土塊堆疊），也可以用轉換後的道具搭建。取代 D-039 與 D-058 的「建造暫不消耗材料」。
- 使用者指示修正 2026-12-27 核對出的全部缺漏，以多個對話並行處理。分工見並行修正分工（過程紀錄已移除）。
- 代理採用的暫行值（待使用者確認）：古蹟與故事石周圍依 D-058 不可挖。第五章 Q187「古蹟可自由挖拆」與此衝突，尚待使用者定案。
- 用量、轉換比例都是初始測試值，維持少量。

## D-061 跳躍與起飛的感應時間（2026-12-27）

- 使用者指定：點一下跳並往前走時不該飛起來，要再長按一點才飛。地面奔跑與飛行速度都不變。
- 代理採用的初始值：長按 0.55 秒起飛。提早起飛需按住至少 0.2 秒，並往上滑超過 96 px，且上下位移大於左右位移。手感待使用者在手機確認。
- 水面長按躍出使用相同門檻。

## D-062 正式世界並存一座可塑試驗島（2026-12-28）

- 使用者指示：正式世界掛一座約 50 m 的可塑小島，與主島固定網格並存，接上挖填、水體、存檔與駕駛。主島是否轉成體素，等手機實測後再定。
- 代理採用的暫行值（待使用者確認）：島名「試驗島」，三個泊位在主島東側、濕地島旁、寒地島旁。挖出的土每 4 m³ 算一份。核心 4 m 內不能挖。島上有建物或植株時不能出航與還原。還原地貌不收材料。
- 同輪暫行值：切削每塊分 8 份、最多 6 個切面；薄於 2 m 的洞頂會塌；復甦區域族群容量 1.25 倍；復原紀錄上限 12 MiB。
- 待使用者決定：古蹟能否挖（Q187 與 D-058）、主島是否轉體素、飛行中的旅人是否跟著島走、天體何時開放、舊的 `stories.json` 是否刪除。

## D-063 房屋、天氣與花草的呈現（2026-12-29）

- 使用者指示：模擬三位玩家做壓力測試、確認重複操作沒有問題，並直接修復；美術疑問由 codex 給意見。
- 代理採用的暫行值（待使用者確認）：雨和花瓣遇到屋頂、洞頂就消失；被建物壓到的花草與草皮收起，拆除後長回，不退材料也不寫入存檔；相同內容的藍圖只留一張。
- 初始值：雨絲 300 條、花瓣 160 片、遮擋旅人的牆與屋頂淡化到 15%。手機效能待實測。
- 影響範圍為顯示、藍圖與建造吸附。存檔格式、GDD 與正史沿用現況。
- 同輪夜間檢查的暫行行為（待使用者確認）：原位附近挖填後，捨棄對不上新地形的建造復原紀錄；試驗島航行中放上建物或植株就停駐；子島上有建物或植株時不能還原地貌；存檔部分損壞時保留原檔副本並提示。

## D-064 日夜四時段回到 GDD 的各 5 分鐘（2026-12-30）

- 依據：GDD `00_VISION.md` 寫四時段各約 5 分鐘、一日 20 分鐘。程式原為清晨 2.4、白天 10、黃昏 2.4、夜晚 5.2 分鐘，查無核准的例外，依「衝突時以 GDD 為準」更正。
- 影響：白天由 10 分鐘縮為 5 分鐘，`day_weather.gd` 的時段界線與 `lab_sky_body.gd` 的天體光色跟著調整。舊存檔的時刻可能落在不同時段，內容不受影響。
- 狀態：使用者於 2026-12-30 確認採用。

## D-065 動物統一暖金眼、新增河邊青蛙與蝌蚪、坐騎與鳥類分層羽翼（2026-12-30）

- 使用者指示：白霜狐依 D-033 統一改為暖金色光點；持續微調旅人與全部動物；河邊新增青蛙與蝌蚪；小鳥與坐騎（雲鶴）升級羽毛層次與動態連貫性。
- 實作範圍：新增獨立低耦合 `RiverCritters`（主島池塘與濕地湖岸），不更動存檔格式與既有 `Wildlife` 55 隻群體契約；`frog` 與 `tadpole` 列為核准新增野生生態，調整 D-045 原僅限既有物種之範圍。

## D-066 音效接回、立即靜音、在家夥伴留在原地、森林光點移到溪面（2026-12-30）

- 使用者決定：
  - 森林復甦的光點由乾石渠移到旁邊的小溪水面，文字不改。
  - 加入按鈕、腳步與建造「復原」音效，沿用 D-025 核准的 CC0 音檔（`assets/audio/sfx/`，取用 16 個）。
  - 音樂、環境聲、音效調到 0 時立即無聲。
  - 關閉樂器面板後的餘音保留。
  - 在家的夥伴重開後留在離開時的位置與朝向。
- 實作細節：腳步分草地、石地、雪地、水中；木板沒有專屬音檔，以石地聲降低音調代替。操作本身有聲音時不疊按鈕音。在家夥伴離安家點超過 14 m 時仍回安家點，安家點本身不變。
- 狀態：Codex 3 位與 agy 3 位同意後套用；套用前備份於本機分支 基底版本前的備份（已合併）。聽感未驗證。

## D-067　公開倉庫與基底版本（2026-12-30）

- 決定：使用者要求清除個人資料，把過去的提交合併成一個基底版本，再推送到公開倉庫。
- 基底版本以標籤 `base-20261230` 標示。先前文件提到的備份點都已合併，不能再用提交編號查。
- 完整舊歷史含個人資料，只保存在專案擁有者的電腦，不得推送。
- 不放進倉庫：ELFFONT 的 `.otf` 檔（justfont 要求不單獨提供下載）、含個人資料的授權信件 PDF。
- 之後提交一律使用 GitHub 匿名信箱，文件路徑用 `%USERPROFILE%`，不寫使用者名稱。
