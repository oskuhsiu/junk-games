# Open-Source Scouting Report: Plane Jump

> Decision Verdict: Option D — Custom Build  
> Estimated MVP Delivery: 1 個開發日（可玩初版估計）  
> Primary Recommendation: 在既有 Godot 4.7 工具鏈自製連續關卡，收錄 Kenney 的四個 CC0 音效。

## 1. Requirement Scope and Boundaries

- Core Business Loop: 玩家轉動橫持的 iPad，右手前後移動、左手起跳，抵達郵站便保存進度，掉落後由該站續跑，最後送達郵件。
- Target Delivery Type: iPad 原生遊戲，桌面可用鍵鼠試玩。
- Licensing Constraint: 外部程式及素材須可隨獨立遊戲散布，含商業發行。Roblox 與商業遊戲作為關卡設計參考。

## 2. Shortlisted Candidates

GitHub 資料查核於 2026-11-20。分數評估採用後能省下多少本作的開發工作。

| Repository | URL | Stars | Last Commit | Tech Stack | License | Risk Level | Rating |
| --- | --- | ---: | --- | --- | --- | --- | --- |
| Kenney Starter Kit 3D Platformer | [GitHub](https://github.com/KenneyNL/Starter-Kit-3D-Platformer) | 1,280 | 2026-03-12 | Godot 4.6、GDScript | MIT；隨附遊戲素材 CC0 | Warning | 3/5 |
| Kenney Starter Kit FPS | [GitHub](https://github.com/KenneyNL/Starter-Kit-FPS) | 1,024 | 2026-03-12 | Godot 4.6、GDScript | MIT；隨附遊戲素材 CC0 | Warning | 2/5 |
| Noshot Controller | [GitHub](https://github.com/theRealUnd3rdog/Godot_Noshot_Controller) | 547 | 2024-10-14 | Godot 4.3 .NET、C#、Jolt | MIT；作者標示素材 CC0 | Fail | 2/5 |

搜尋涵蓋 GitHub 的 Godot 第一人稱、平台跑酷、記錄點關鍵字與主題目錄。一個名稱和玩法接近的專案缺少明示授權，未列入可採用的候選。[First-person 主題](https://github.com/topics/first-person) · [Godot 遊戲目錄](https://github.com/1110sillabo/awesome-godot-games) · [該專案](https://github.com/mamy349/godot-3d-platformer)

## 3. Five-Pillar Due Diligence

### Kenney Starter Kit 3D Platformer

- Maintenance & Governance: 預設分支有 64 次提交，最近一次升級到 Godot 4.6。查核時有 0 個待處理公開 issue／PR，未發布 GitHub Release。[提交紀錄](https://github.com/KenneyNL/Starter-Kit-3D-Platformer/commits/main/) · [Releases](https://github.com/KenneyNL/Starter-Kit-3D-Platformer/releases)
- Community Health: 193 個 forks，提交紀錄有十個不同作者名稱。名稱與 star 總量不足以判定目前有多少人負責維護。[GitHub 資料](https://api.github.com/repos/KenneyNL/Starter-Kit-3D-Platformer)
- Setup Friction: 下載專案，以 Godot 4.6 開啟 `project.godot` 即可執行，入口直接指向示範場景。[專案設定](https://github.com/KenneyNL/Starter-Kit-3D-Platformer/blob/main/project.godot)
- Modularity & Reusability: 原關卡提供金幣、雙跳、掉落平台與環繞角色的鏡頭。摔下去時，控制器重新載入當前場景。長線內容、逐站重生及 iPad 體感都要另行實作。[主場景](https://github.com/KenneyNL/Starter-Kit-3D-Platformer/blob/main/scenes/main.tscn) · [角色腳本](https://github.com/KenneyNL/Starter-Kit-3D-Platformer/blob/main/scripts/player.gd)
- Supply Chain & Licensing: 程式為 MIT，README 明列音效、美術為 CC0。隨遊戲收錄的是固定提交中的四個 Ogg 檔。查核時該倉庫公開安全公告為 0 筆。[授權](https://github.com/KenneyNL/Starter-Kit-3D-Platformer/blob/main/README.md#license) · [固定版本的音效](https://github.com/KenneyNL/Starter-Kit-3D-Platformer/tree/3fa8a04b1c01ab23db43123d4ce814a34c3fc7f0/sounds) · [安全公告](https://github.com/KenneyNL/Starter-Kit-3D-Platformer/security/advisories)
- Summary: 最接近跑跳手感的候選，且音效能單獨使用。移植整個範例仍需重做鏡頭、輸入、存檔和關卡。

### Kenney Starter Kit FPS

- Maintenance & Governance: 預設分支有 43 次提交，最近一次升級到 Godot 4.6，查核時有 0 個待處理公開 issue／PR，未發布 GitHub Release。[提交紀錄](https://github.com/KenneyNL/Starter-Kit-FPS/commits/main/) · [Releases](https://github.com/KenneyNL/Starter-Kit-FPS/releases)
- Community Health: 150 個 forks，提交紀錄有十個不同作者名稱，近期維護者人數未確認。[GitHub 資料](https://api.github.com/repos/KenneyNL/Starter-Kit-FPS)
- Setup Friction: 可直接用 Godot 4.6 開啟專案。作者提供鍵鼠操作及新增裝備的使用說明。[README](https://github.com/KenneyNL/Starter-Kit-FPS#readme)
- Modularity & Reusability: 已有第一人稱鏡頭、移動和跳躍。示範場景圍繞戰鬥設計，掉落同樣會重載場景。[角色腳本](https://github.com/KenneyNL/Starter-Kit-FPS/blob/main/objects/player.gd) · [場景](https://github.com/KenneyNL/Starter-Kit-FPS/tree/main/scenes)
- Supply Chain & Licensing: MIT 程式與 CC0 素材。查核時公開安全公告為 0 筆。[授權](https://github.com/KenneyNL/Starter-Kit-FPS/blob/main/README.md#license) · [安全公告](https://github.com/KenneyNL/Starter-Kit-FPS/security/advisories)
- Summary: 能參考第一人稱視角，現有內容無法直接作為有記錄點的長跑酷路線。

### Noshot Controller

- Maintenance & Governance: 31 次提交、一個提交作者、三個 Release，最後一次提交距查核日已超過兩年。查核時有七個待處理公開 issue／PR。[提交紀錄](https://github.com/theRealUnd3rdog/Godot_Noshot_Controller/commits/main/) · [Releases](https://github.com/theRealUnd3rdog/Godot_Noshot_Controller/releases)
- Community Health: 62 個 forks。公開討論包括手把支援、GDScript 與開啟專案問題。[GitHub 資料](https://api.github.com/repos/theRealUnd3rdog/Godot_Noshot_Controller) · [Issues](https://github.com/theRealUnd3rdog/Godot_Noshot_Controller/issues)
- Setup Friction: 依賴 Godot .NET、C# 編譯工具與專案搭載的外掛。現有兩款遊戲使用 GDScript。[專案設定](https://github.com/theRealUnd3rdog/Godot_Noshot_Controller/blob/main/project.godot)
- Modularity & Reusability: 控制器提供滑行、翻越、跑牆及攀梯。展示場景用於量測與試動作，仍需補上長路線及記錄點。[控制器說明](https://github.com/theRealUnd3rdog/Godot_Noshot_Controller#readme)
- Supply Chain & Licensing: 程式為 MIT，作者將專案素材標示為 CC0。查核時該倉庫公開安全公告為 0 筆，外掛相依套件的 CVE 未逐一查核。[授權及依賴](https://github.com/theRealUnd3rdog/Godot_Noshot_Controller#readme) · [安全公告](https://github.com/theRealUnd3rdog/Godot_Noshot_Controller/security/advisories)
- Summary: 動作種類多，但移植到現有工具鏈的成本高，且展示場景無法補足本作需要的內容量。

## 4. Architectural Decision Verdict

- Recommended Path: **Option D — Custom Build**。
- Key Justification: 三個候選都需要另外製作關卡、體感操作及重生流程。沿用前兩款的 Godot 工具鏈、為單一路線寫角色與存檔，能直接交付玩家需要的完整循環。模型與關卡佈局均為本作製作。

關卡參考按玩家要學會的動作整理。下表左欄是作者或出版方的說明，右欄是 Plane Jump 的設計取捨。

| 作品及觀察 | 本作中的做法 |
| --- | --- |
| Roblox 官方 Classic Obby 用平台、障礙與最終平台組成一條路；Classic Roblox Obby 的作者把 110 段分成暖身、節奏和進階三組，搭配記錄點。[Creator Hub](https://create.roblox.com/docs/tutorials/curriculums/building) · [Classic Roblox Obby](https://www.roblox.com/games/139372647443304/Classic-Roblox-Obby) | 開場先走寬機翼，之後引入窄翼樑、移動與崩落，第 10–12 段重新組合。每段入口都是能停下來整頓的郵站。 |
| The Original Longest Obby 建立於 2009 年 4 月。作者目前列出熔岩跳、窄梁、桁架與 900 個自動存檔點；數量取自現行版本。[Roblox 體驗資料](https://games.roblox.com/v1/games?universeIds=15032259) · [遊戲頁](https://www.roblox.com/games/10113602/The-Original-Longest-Obby-In-ROBLOX) | 把窄樑練習排成一段，每隔約十次落腳設一座郵站，關閉遊戲後也能繼續。 |
| Roblox 官方陷阱教學讓平台踩下後先給警示，再移除碰撞，幾秒後復原。範例也示範如何用多塊組成連續考驗。[Fading Trap](https://create.roblox.com/docs/tutorials/use-case-tutorials/scripting/basic-scripting/fading-trap) | 第一塊裂翼旁安排正常甲板，稍後才出現連續裂翼。踩下後有 1.65 秒警告，消失 3.2 秒後會恢復。 |
| Nostalgia Obby 把不同場景與互動障礙串成 70 段；Classic Adventure Obby 把十段路線接到終點區。[Nostalgia Obby](https://www.roblox.com/games/12406326262/Nostalgia-Obby) · [Classic Adventure Obby](https://www.roblox.com/games/3076911540/The-Classic-Adventure-Obby) | 貨箱、渡台、側風和裂翼各有外形。第六站能看到折返的翼列，末段以燈塔和方格旗辨認終點。 |
| PlayStation《Jumping Flash!》手冊教玩家在空中微調，靠腳下影子判斷落點。[官方手冊，第 3 頁](https://secure.cdn.us.playstation.com/manuals/classic/games/jumping-flash-manual-en.pdf#page=3) | 騰空時仍能調整方向與速度。下方有可落腳的平台時，會出現角色的落點陰影。 |
| 原版《Mirror’s Edge》用第一人稱把城市的屋頂串成可閱讀的移動路線；《Canabalt》用一個按鍵處理跳躍。[EA／DICE 原版介紹](https://store.steampowered.com/app/17410/Mirrors_Edge/) · [Canabalt 作者網站](https://canabalt.com/) | 甲板前緣和地面箭頭指出下一跳。左手只負責跳，右手仍可在起跳前調整助跑距離。 |
| 第一人稱跑酷《Kreedz Climbing》支援回到記錄點，先在教學區練單一技巧，再進入混合路線。[開發者介紹](https://store.steampowered.com/app/626680/Kreedz_Climbing/) | 先在寬台體驗渡台與升降，再於後段把移動、側風和崩落接在一起。每次失足重試當前航段。 |
| Roblox 的 Classic Obby 製作教學用圓柱等不同形狀，讓間距、尺寸與方向共同影響跳法。[Work with parts](https://create.roblox.com/docs/tutorials/curriculums/building/work-with-parts) | 第 13 段用寬浮筒教玩家瞄準圓心。第 37 段用橫向錯開的窄翼樑和小圓面排成 S 彎。 |
| Roblox 的物理教學用跳板把角色向上彈起。SEGA 的《Sonic 3 & Knuckles》則讓玩家利用發光球的環繞運動攀升。[Roblox 跳板教學](https://create.roblox.com/docs/tutorials/use-case-tutorials/physics/create-moving-objects) · [SEGA 官方手冊](https://manuals.sega.com/origins/en/index.html?pid=11) | 第 14 段在雙黃箭頭上按跳可登高台。第 16 段引入沿橢圓軌道運行的吊台，第 38 段擴大迴轉半徑，玩家可以等它靠向下一塊甲板再跳。 |
| Roblox 的消失平台範例用計時器切換顯示和碰撞，讓玩家看準時機跨過缺口。[Introduction to scripting](https://create.roblox.com/docs/tutorials/use-case-tutorials/scripting/basic-scripting/intro-to-scripting) | 第 26 段的定時板之間都有固定台可觀察。第 28 段開始出現錯拍雙板，第 42 段縮短週期。倒數最後一秒會亮燈，收板後仍能看見框架。 |

## 5. Minimalist MVP Plan (1-1-1-1 Rule)

- Core User Story: 一位橫持 iPad 的玩家能跑完同一條送信路線，失足或隔天回來都能接續。
- Starter Architecture: 一個 Godot 專案、一個第一人稱遊戲主場景、一名玩家。
- Minimal Schema Draft:

  ```text
  route
    post: integer   0–47 為郵站索引，48 為已送達
  ```

- Milestones:
  - Phase 1: 串起出生、跑跳、落地記錄、掉落重生與終點，用角色實測決定缺口尺寸。
  - Phase 2: 接上 iPad 體感和雙手觸控，鋪設 48 段並逐跳驗證。
- Scope Blacklist:
  - [x] 單機遊戲，進度保存在本機。
  - [x] 遊戲自含執行所需內容。
  - [x] 一個入口與一條連續路線。

## 6. Next Actions

- [x] 完成 Godot 可玩路線與 48 個郵站，匯出原生 iPad 專案。
- [x] 使用實際角色逐一抵達 486 個落腳點，檢查移動台搭載、彈簧跳、定時板收放、舊存檔銜接、逐站重生及送達。
- [ ] 在實體 iPad 實握校對轉向與俯仰的靈敏度。
