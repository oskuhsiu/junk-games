# Open-Source Scouting Report: 現成 3D 小遊戲來源擴大調查

查核日期：2026-11-17。這是[第一輪遊戲來源調查](game-source-scouting-report.md)的擴充；下列清單以新增來源為主。日期採 UTC，Stars 為查核當下的主機 API 快照。擴充清單共 60 筆專案／模組，包含缺授權、未完成與不符 3D 範圍的項目，不代表 60 款已通過試玩的遊戲。

> Decision Verdict: Option A — 取得既有遊戲，使用原本支援的執行環境驗證。
>
> Estimated MVP Delivery: 本輪完成來源查核；安裝、試玩與整合時間尚未實測。
>
> Primary Recommendation: 多遊戲集合先驗證 BlockCity；原生 Godot 另有 Gamespice／zees-games 的共用元件與多遊戲來源，以及較小的 Tux Obby、Medieval Madness；Luanti 保留為已有內容目錄的來源。

## 1. Requirement Scope and Boundaries

- Core Business Loop：玩家選一款遊戲 → 操作與挑戰 → 結算或保存進度 → 重玩或換遊戲。
- Target Delivery Type：Desktop 或 Web，沒有 Web 優先的限制。
- Licensing Constraint：可讀取、修改與依法散布；沒有指定必須閉源。程式與素材授權分別記錄。
- 內容範圍：單人可玩的搞怪、跑酷、收集、挖礦、物理、建造與解謎遊戲；多人限定內容另列。
- 本輪不新增遊戲程式，不安裝引擎，不啟動 Godot 或其他遊戲。

### 來源與驗證範圍

1. [Luanti 官方說明](https://docs.luanti.org/about/luanti/)記錄內建 ContentDB、單人模式，以及遊戲／模組的取得方式。
2. [ContentDB 的 game 類別 API](https://content.luanti.org/api/packages/?type=game)本次回傳 **185 筆**項目。這是目錄項目數，包含開發中遊戲、測試環境與底板，不是 185 款完成遊戲。
3. 已讀取下列 20 個遊戲及 8 個遊戲模組的作者目錄說明、程式／素材授權欄位；重要候選另讀原始碼 README、授權、目錄與提交資料。
4. 已下載 C.O.W.、Sokoblox、Piranesi 的官方發布 ZIP，核對 SHA-256 並檢查包內檔案，沒有執行遊戲。
5. GitHub／GitLab／Codeberg 的提交日期與 ContentDB 的發布日期分開記錄。目錄標記「持續開發」不等於近期有程式提交。

Luanti 遊戲使用同一套原生執行環境與 Lua API，但不是 Roblox place，也不是 Roblox API 相容遊戲。各遊戲有獨立世界與遊戲設定；未驗證它們能在同一個世界直接混裝。參見[官方平台說明](https://docs.luanti.org/about/luanti/)。

## 2. Shortlisted Candidates

評分記錄來源與需求的適配程度，不是遊玩評測或執行通過率。

| Repository | URL | Stars | Last Commit | Tech Stack | License | Risk Level | Rating |
| :--- | :--- | ---: | :--- | :--- | :--- | :--- | ---: |
| BlockCity | [GitHub](https://github.com/ALEXalesha/BlockCity) | 0 | 2026-10-26 | three.js r149／JavaScript | MIT；原創內容由程式生成，three.js 另附 MIT | 小型新專案；有遊戲幣造型目錄 | 4/5 |
| Tux Obby 3D | [GitHub](https://github.com/ericnix/tux-obby-3d) | 0 | 2026-11-06 | Godot 4.7／GDScript | 原創程式／內容 MIT；字型 OFL，Tux notice 另計 | 未提供 Mac 發布包，尚未試玩 | 4/5 |
| Medieval Madness | [GitHub](https://github.com/awaescher/MedievalMadness) | 1 | 2026-10-08 | Godot 4.4+／GDScript／Jolt | MIT；ambientCG 貼圖 CC0 | 小型新專案，效能待測 | 4/5 |
| C.O.W. | [Codeberg](https://codeberg.org/Wuzzy/C.O.W.) | 1 | 2026-01-21 | Luanti 5.14+／Lua | 程式 GPL-3.0-or-later；素材 CC BY-SA 4.0，音樂來源另有署名 | 尚未試玩 | 4/5 |

提交快照：[C.O.W.](https://codeberg.org/Wuzzy/C.O.W./commit/4f653764f9a5852e0ab5fa9c5fae8520c8d9e9f6)、[Glitch](https://codeberg.org/Wuzzy/Glitch/commit/aac3f400c1d855ba7f13e9ceca59eb71a9baa49d)、[Lazarr!](https://codeberg.org/Wuzzy/Lazarr/commit/33a2194e81d5aa4d13e468e2849409ec7bcb237c)、[Sokoblox](https://github.com/jgordon510/luanti_sokoblox/commit/6aaa44795d491d4f8a9614d620e4d9b09cc14e1d)。

### 平台外的 3D 遊戲與多遊戲集合

本節除主代理實讀的 BlockCity、Tux Obby、Medieval Madness、Tinybox、Isolith 與 Dangerous Delivery 外，其餘由分工研究核讀作者 README／目錄、GitHub 授權資料與預設分支提交。功能均為來源描述或靜態檔案觀察，沒有遊玩驗證。

| 專案／原始碼 | 已有內容與單人狀態 | 取得方式 | 程式／素材授權與限制 | Stars／最後提交 |
| :--- | :--- | :--- | :--- | :--- |
| [BlockCity](https://github.com/ALEXalesha/BlockCity) | 同一入口的 6 個 3D 遊戲：Tower Obby、Speed Run、Floor Is Lava、Coin Rush、Sandbox、Tube Slide；單人加 bots、本機紀錄、頭像與徽章 | [網頁](https://alexalesha.github.io/BlockCity/)；README 稱可直接開 index.html、無伺服器／網路依賴 | MIT；three.js 在 vendor 中。原始碼已有六款玩法、bots 與 localStorage；同時有賺遊戲幣買造型的目錄及提示，介面未精簡。 | 0／2026-10-26 |
| [Tux Obby 3D](https://github.com/ericnix/tux-obby-3d) | Godot 跑酷，4 關、各 5 個 checkpoint、魚收集、雙跳、移動／旋轉／消失平台、逐關紀錄 | [Windows／Linux 發布包](https://github.com/ericnix/tux-obby-3d/releases/tag/v1.2.0)；Godot 4.7 原始碼 | 原創內容 MIT；程序模型與聲音，Liberation Sans 為 OFL，Tux 另有 notice。未提供 Mac／Web 成品；Forward+。 | 0／2026-11-06 |
| [Medieval Madness](https://github.com/awaescher/MedievalMadness) | 3D 投石／破壞村莊；每方 5 台投石機，火、水、地形坍塌、ragdoll；一人可配 CPU bots | [網頁](https://awaescher.github.io/MedievalMadness/)／[原生發布包](https://github.com/awaescher/MedievalMadness/releases/tag/v1.11.19)，包含 Mac universal | MIT；ambientCG CC0，其他幾何／聲音由程式生成。Web 版降畫質、無音樂；線上模式另有 relay，本機 bot 不以線上流程作為前提。 | 1／2026-10-08 |
| [Isolith](https://github.com/ewanc26/isolith) | 7 個手工跑酷課程、適應式無限模式、checkpoint、碎片、移動／崩落／冰／輸送帶／風平台；離線單人 | Godot 4.7 .NET／.NET 10 原始碼 | 程式 MIT，素材 CC0；已生成素材放在來源內。AT Protocol 同步是額外功能，README 稱可離線無帳號玩。 | 0／2026-11-13 |
| [RailRunner](https://github.com/ALEXalesha/RailRunner) | 三軌無限跑酷，列車／屋頂／障礙、噴射背包、滑板、任務與本機紀錄；單人 | [作者發布入口](https://github.com/ALEXalesha/RailRunner/releases/latest)，含 browser／Windows 版本說明 | MIT；README 稱畫面與音效由程式產生，three.js 另附授權。 | 0／2026-10-26 |
| [HorizonDrift](https://github.com/ALEXalesha/HorizonDrift) | 漂移賽車，作者列 5 cups、8 車、8 賽道、4 漫遊地圖及 AI 對手、多種賽事模式 | [網頁](https://alexalesha.github.io/HorizonDrift/) | MIT；README 稱模型、材質與音樂程序生成，另有 three.js MIT；作者標為 fan game，名稱、品牌與內容來源需按實際檔案核對。 | 0／2026-10-26 |
| [AlexMine](https://github.com/ALEXalesha/AlexMine) | voxel 建造／生存，種子世界、洞穴、生態區、合成、怪物、天氣與保存；離線單人 | [網頁](https://alexalesha.github.io/AlexMine/) | MIT；作者稱素材程序生成；Minecraft 風格 fan game，不能以風格模仿推定含原遊戲資產。 | 0／2026-10-26 |
| [Dino Run 3D](https://github.com/krishyaa-dev-coder/Dino-Run-3D) | 跳仙人掌、閃翼龍、程序障礙、分數、本機最高分、開始與失敗畫面 | Godot 4.3+ 原始碼，未找到作者 hosted demo／發布包 | MIT；作者稱模型皆用 primitive mesh 產生。 | 2／2026-07-16 |
| [Dangerous Delivery](https://github.com/zees-games/mg-dangerous-delivery) | 卡車山路送貨、天候、落石、冰面、交通、卡車升級；有離線啟動及 bot route driver | [作者頁](https://zeesgames.com/dangerous-delivery)；Godot 4.7，需 Gamespice bootstrap／addons | MIT；Kenney／Poly Haven CC0，但部分社群路線參考 Steam Workshop 地圖，作者明說來源頁沒有授權。登入網站後端私有；K 的 solo 是隱藏其他玩家與碰撞，完整離線另用 game.sh。 | 2／2026-11-16 |
| [Tinybox](https://github.com/caelan-douglas/tinybox) | 物理建造沙盒，世界編輯器、遊戲模式、載具與機械組裝、多人 | Godot 4.6.2 原始碼，需 Blender 4.4+ 匯入 .blend | AGPL-3.0；素材 AGPL／CC0／CC BY-SA／MIT 混合。預設世界目錄使用外部 API，可在設定換來源；單人完成循環未核實。 | 56／2026-05-15 |
| [SuperTuxWorld](https://github.com/studiobool/SuperTuxWorld) | 3D 平台遊戲，移動／跳躍／衝刺／蹲下／互動；含 bowling、ballmap、滑行測試等場景 | [作者 itch 頁](https://bedroomvampire.itch.io/supertuxworld)，Godot 4.x，預設分支 rebooted | GPL-3.0；使用 SuperTux 素材，逐項素材授權未完整列在 README；不能將測試場景數當成完成關卡數。 | 10／2026-02-20 |
| [GoKart](https://github.com/AgentiLoop/GoKart) | 4 賽道、8 AI 車手、單場／Grand Prix／計時／對戰與道具 | [發布入口](https://github.com/AgentiLoop/GoKart/releases/latest)，Godot 4 | **沒有 LICENSE**；作者稱 Mario Kart 64 fan game、無匯入美術；沒有足夠授權證據供修改散布。 | 3／2026-11-05 |

### Gamespice／zees-games：共用 Godot 元件的遊戲來源

[bootstrap README](https://github.com/gamespice-platform/bootstrap)與[projects.tsv](https://github.com/gamespice-platform/bootstrap/blob/main/projects.tsv)已實讀。清單包含遊戲、共用 addons、地圖與其他素材包；檔名不是完成遊戲的證據。

- README 明示公開倉庫可用 HTTPS 取得，bootstrap 可依遊戲選取依賴、連結 addons，再透過 --play 啟動。需求為 Godot 4.7；本輪沒有執行 bootstrap、下載引擎或 build。
- README 稱未連接 dedicated server 時可離線玩；不同遊戲的離線內容需各自核對，不能把「有地圖與計時器」直接等同完整單人遊戲。
- 官方登入網站後端未開源；Wipeout、Deathrun、Dangerous Delivery 的 README 另有明確離線命令，不以自架登入後端作為該模式的文件前提。
- 部分轉入地圖的共用高細節材質／模型不在任何倉庫內，bootstrap 文件稱缺少時使用低細節代替物。完整外觀可能另需內容 CDN／約 2 GB art stores；不能承諾所有地圖的原貌都包含在 Git。
- natural-disasters 來源是災害元件與互動示範，不是獨立完成遊戲；此元件未列進遊戲數。

| 遊戲／來源 | 已有玩法與單人狀態 | 現成內容與取得 | 授權及目前限制 | Stars／最後提交 |
| :--- | :--- | :--- | :--- | :--- |
| [Wipeout](https://github.com/zees-games/mg-wipeout) | 水上障礙跑酷、掃桿、大球、落水回 checkpoint、終點後競技場決勝；README 明示離線預設 8 個 bots | 遊戲內建 1 個練習場；[地圖倉庫](https://github.com/zees-games/mg-wipeout-maps)含 **11 條原創賽道、5 個競技場、10 條轉入地圖**。已核對相應 JSON 檔案存在，未實跑 | 程式 LICENSE 為 MIT，Kenney／Quaternius 素材多為 CC0；武器套件另計。10 條轉入地圖全部標 CC BY-NC-ND 4.0，不能與原創內容一併稱 MIT。 | 3／2026-11-17 |
| [Deathrun](https://github.com/zees-games/game-deathrun) | 跑者穿越陷阱，操作者按按鈕觸發，終點武器對戰；README 明示離線 bots 會跑關或操作陷阱 | 內建短練習場；另有 [mg-deathrun-maps](https://github.com/zees-games/mg-deathrun-maps)。需 bootstrap 取得相依及地圖，未實跑 | 遊戲 README 標 MIT，Kenney／Quaternius 多為 CC0，武器與外部地圖另計；沒有完成地圖包逐項授權盤點。 | 2／2026-11-16 |
| [Fatal Contact](https://github.com/zees-games/game-fatal-contact) | 3D FPS，FFA／TDM／Siege／KOTH／CTF／Gun Game／Snipers；README 明示離線對 bots | 3 張內建地圖，額外 surf／deathmatch 地圖包另倉庫；[作者測試伺服器](https://moddingcommunity.com/arena/s/arena01/play) | 主專案標 MIT；額外地圖與後端分開，作者稱實際玩家測試少，未逐項盤點素材。 | 4／2026-11-17 |
| [Airdrift](https://github.com/zees-games/game-airdrift) | surf／bunny-hop 計時跑酷、不同移動方式、單人紀錄與 checkpoint；README 有離線視窗啟動 | 3 張內建地圖，經典地圖另由 airdrift-maps 提供；[作者測試伺服器](https://moddingcommunity.com/g2gfast/s/g2gfast01/play) | 主專案標 MIT；轉入地圖的權利不能用主倉庫授權推定。 | 3／2026-11-16 |
| [Hide & Seek](https://github.com/zees-games/game-hide-n-seek) | 40 秒躲藏、4 分鐘追捕，門與玩具；離線 bots 會躲藏及追捕 | 房屋／商場／公園等地圖，完整包另在 hide-n-seek-maps | 程式 MIT，列出的 Kenney／Quaternius／dot-props 素材 CC0；外部地圖另核對。 | 2／2026-11-16 |
| [Murder Mystery](https://github.com/zees-games/game-murder-mystery) | murderer／gunner／bystander 的角色回合，README 明示離線 bots | 作者列 3 張遊戲地圖及 14 張 converted maps，可共用部分其他遊戲的地圖 | 主專案標 MIT；converted maps 的來源與授權未完整盤點，不能整組稱寬鬆授權素材。 | 1／2026-11-16 |
| [Playlot](https://github.com/zees-games/game-playlot) | 物理／重力槍、生成道具／NPC／武器、建造、接線、破壞、NPC waves；README 明示離線 | 內建 Flatgrass 與種子生成地圖，更多內容另有 playlot-maps；[作者測試伺服器](https://moddingcommunity.com/playground/s/pg01/play) | 主專案標 MIT；線上後端私有，額外地圖與素材包另計。 | 4／2026-11-17 |
| [Look at Me](https://github.com/zees-games/mg-look-at-me) | 房屋探索、女巫 NPC、門鎖與謎題、曝光計量；另有 Forgotten Wing，README 提供離線命令 | 房屋與延伸房間資料；完整來源與場景尚未實跑 | 程式 MIT，Kenney／Quaternius CC0、Sketchfab 小丑 CC BY 4.0；部分房屋轉入資料沒有列原授權。 | 2／2026-11-16 |
| [Prop Hunt](https://github.com/zees-games/game-prop-hunt) | 家具／植物／岩石偽裝、獵人尋找，離線 bots 會躲與搜尋 | 內建練習屋，作者另列 30 多張外部地圖；完整地圖包分倉庫 | 程式 MIT，列出的 Kenney／Quaternius／dot-props CC0；外部地圖、後端與主遊戲分開。 | 1／2026-11-16 |
| [Smash Copter](https://github.com/zees-games/mg-smash-copter) | 單柱傾斜平台生存、中央砲台、掉落物、特殊回合，作者列 11 種配置；離線 bots／solo | 已有遊戲與布局來源，未核實所有回合可完成 | 程式 MIT，列出的 Kenney／Quaternius／dot-props CC0；作者列靈感來源為 CS:S 小遊戲。 | 3／2026-11-16 |

Wipeout 的來源文件列有場景、回合、checkpoint、bots、課程驗證與離線啟動；[not-yet 文件](https://github.com/zees-games/mg-wipeout/blob/main/docs/not-yet.md)記錄外部課程包的內容與投票限制。作者明示實際玩家測試仍少。這些是來源與文件查核，沒有獨立確認所有 addon 都能正確連結及啟動。

本節 bootstrap、Wipeout、Wipeout 地圖包、Deathrun、Dangerous Delivery 與 natural-disasters 的關鍵來源由主代理實讀，其餘遊戲由分工研究核讀 README／目錄與 live metadata。Wipeout 最新提交為 [d42a083](https://github.com/zees-games/mg-wipeout/commit/d42a083789f2da63276887f79d20a9e9df32db88)，Deathrun 為 [e775c35](https://github.com/zees-games/game-deathrun/commit/e775c35774057f3736ecc4204a9ddeaa3b634e9a)。

### 新找到的 Roblox 原生遊戲來源

| 來源 | 已有玩法與檔案 | 取得與限制 | Stars／最後提交 |
| :--- | :--- | :--- | :--- |
| [Card Factory Tycoon](https://github.com/B0LLEX/card-factory-tycoon) | 工廠輸送帶、賣／開卡包、程序生物、圖鑑、rebirth，18 個 Luau 檔 | MIT；需 Studio 與腳本注入流程，幾何／生物由程式產生。DataStore／發布仍依賴 Roblox；單人實跑未確認。 | 0／2026-06-12 |
| [Slime Factory Tycoon](https://github.com/DLinacre/slime-factory-tycoon) | Tap → Upgrade → Rebirth → Pets → Offline earnings，保存與手機 UI | MIT；[發布頁](https://github.com/DLinacre/slime-factory-tycoon/releases/latest)提供 rbxlx。作者明示仍需自己的 art／asset IDs／playtest；含 gamepass／dev-product 結構，不能列為沒有購買系統的完整素材包。 | 2／2026-09-12 |
| [SkylineRush](https://github.com/Shkurytina/SkylineRush) | 採水晶、出售、速度／背包升級、個人地塊、發電機與資源區 | **沒有 LICENSE**；作者稱 source-complete prototype，但遊玩、保存與多人尚未認證。需 Rojo／Studio 或作者 build artifact。 | 1／2026-11-04 |
| [RBLX_OPERATOR](https://github.com/meharbsinghs/RBLX_OPERATOR-) | 遊戲產生／建置工具，附 Zombie Rush: Greenwood Siege 十波生存射擊參考專案 | MIT；需要 Node／Studio／opencode，部分流程使用 Meshy／Open Cloud；屬工具加參考遊戲，未確認獨立完整遊戲包。 | 0／2026-08-13 |

### 不符合主要 3D 範圍或尚未有足夠遊戲內容的集合

| 來源 | 實際查到的內容 | 缺口 | Stars／最後提交 |
| :--- | :--- | :--- | :--- |
| [PocketParty](https://github.com/ed-fruty/pocketparty) | Godot 4.7.2 Android 離線小遊戲集合，作者列 8+ 款，真人可 solo 並加 bots，有 APK | 主要為 2D；**沒有 LICENSE**，不能當成已可自由修改散布的來源。 | 0／2026-10-19 |
| [Godot Gadget Games](https://github.com/ChristianD37/Godot-Gadget-Games) | 有 WarioWare 式 5 秒 playlist、自動掃資料夾、shuffle 與勝負／timeout 介面 | 目前只有 Node2D test-game，尚無完整 timer／lives／score／end screen；**沒有 LICENSE**，不是現成豐富小遊戲庫。 | 0／2026-08-11 |

[Party_game](https://github.com/EcSky19/Party_game)另查到 13 個 Roblox 小遊戲，但每個要求 2–8 人、需兩個已發布 place，且沒有 LICENSE，未列進單人採用清單。第三方搬運商業 place 或未逐項確認原作者授權的合集未列為可散布來源。

### Luanti：已有具體玩法的遊戲

以下功能來自作者說明與原始碼查核，均未試玩。每個「取得」連結指向作者的 ContentDB 頁面，該頁另有原始碼與發布包。

| 遊戲／原始碼 | 已有玩法與內容 | 單人與取得 | 程式／素材授權、目前限制 |
| :--- | :--- | :--- | :--- |
| [C.O.W.](https://codeberg.org/Wuzzy/C.O.W.) | 彈跳改造牛用自動雷射眼射敵人，2 分鐘、3 條命、衝刺、計分、最高分保存、場景與音效 | 明確單人；[取得](https://content.luanti.org/packages/Wuzzy/cow/) | GPL-3.0+／CC BY-SA 4.0；發布包 1.1.2 已核對。 |
| [Glitch](https://codeberg.org/Wuzzy/Glitch) | 電腦空間跑酷、滑行、收集電子、能力解鎖、區域推進、角色對話與結局 | 明確單人；[取得](https://content.luanti.org/packages/Wuzzy/glitch/) | GPL-3.0+／CC BY 4.0；作者標記維護模式，README 建議 Luanti 5.10+。 |
| [Lazarr!](https://codeberg.org/Wuzzy/Lazarr) | 海盜雷射解謎；作者列 134 關、船上基地、寶物收藏、反射鏡、炸彈、混色、關卡編輯器與自訂關卡包 | 明確單人；[取得](https://content.luanti.org/packages/Wuzzy/lazarr/) | GPL-3.0+／CC BY-SA 4.0，字型另計；2.2.4 發布於 2026-09-18。 |
| [Sokoblox](https://github.com/jgordon510/luanti_sokoblox) | Bloxorz 式滾方塊與 Sokoban 式推箱子，對準顏色目標、開橋、接續解謎；有關卡與勝利判定程式 | 單人解謎流程；[取得](https://content.luanti.org/packages/jgordon510/sokoblox_game/) | 程式／素材 CC0 聲明及音效來源已讀；0.1.3 包已核對。 |
| [Agent X](https://github.com/ExeVirus/agent_x) | 以磁力／重力裝備甩動自己、穿越設施；含物理、關卡、重播、模型與語音檔 | [取得](https://content.luanti.org/packages/Just_Visiting/agent_x/)；單人流程尚未實跑 | **來源 LICENSE 是 MIT，目錄卻標 Apache-2.0**；素材 CC BY 4.0、morecurves 另計，採用時按具體檔案核對。 |
| [Piranesi Restoration Project](https://gitlab.com/sztest/piranesi_redo) | 空間扭曲宅邸探索，找線索、關鍵物件、解謎、解鎖區域與逃出；作者稱有完整起終流程 | 明確單人；[取得](https://content.luanti.org/packages/Warr1024/piranesi_redo/) | MIT／CC BY-SA 4.0 或更寬鬆；2026-11-10 包已核對。 |
| [100 Minerals to Success](https://github.com/veprogames/mt-100mts) | 挖礦、製作鎬、升級與往深處推進，目標收集 100 種礦物 | [取得](https://content.luanti.org/packages/VeproGames/100_minerals_to_success/)；單人完整流程未實跑 | 目錄標 GPL-3.0／CC0；GitHub 已封存，最後提交 2025-10-10。 |
| [Subway Miner](https://github.com/AFCMS/Subway-Miner) | Subway Surfers／Temple Run 式跑酷，閃障礙與收集結晶 | 明確單人；[取得](https://content.luanti.org/packages/AFCM/subway_miner/) | GPL-3.0+／CC BY 4.0；作者明示地圖生成未完成，選單要求 1920×1080；最後提交 2024-04-17。 |
| [Backrooms Test](https://codeberg.org/SumianVoice/backroomtest) | 後室／閾限空間漫遊、傳送門與不同樓層 | [取得](https://content.luanti.org/packages/Sumianvoice/backroomtest/)；不要求競爭對手 | MIT／CC BY 4.0 為目錄聲明；作者明確沒有勝負、建造或一般生存流程，屬探索體驗。 |
| [Eyeballs](https://codeberg.org/Wuzzy/Eyeballs) | 必須持續處於友善眼球的視線中，否則被抓走；逐關尋找出口 | 明確單人；[取得](https://content.luanti.org/packages/Wuzzy/eyeballs/) | GPL-3.0+／CC BY 4.0；推薦 Luanti 5.12+，最後提交 2026-08-15。 |
| [Shadow Forest](https://codeberg.org/Wuzzy/Shadow_Forest) | 光之法杖、攻擊影子、打破罐子、資源與營火、解除森林黑暗 | 明確單人；[取得](https://content.luanti.org/packages/Wuzzy/shadow_forest/) | GPL-3.0+／CC BY-SA 4.0；作者稱除翻譯外內容均為原創，最後提交 2026-06-08。 |
| [Little Lady](https://github.com/ExeVirus/littlelady) | 瓢蟲在巨大世界中探索；含關卡、故事、音樂、模型與選單 | 明確單人；[取得](https://content.luanti.org/packages/Just_Visiting/littlelady/) | 目錄標 MIT／CC BY 4.0；作者列外部模型、材質與模組需各自署名；最後提交 2022-02-04。 |
| [Klots](https://gitlab.com/sztest/klots) | 立體空間滑塊解謎、關卡、重置及 speedrun 指令，另有關卡編輯文件 | 作者建議單人或低延遲合作；[取得](https://content.luanti.org/packages/Warr1024/klots/) | MIT／CC BY-SA 3.0；最後提交 2025-10-12。 |
| [Box World 3D](https://gitlab.com/h2mm/boxworld3d) | 六方向推箱子，把箱子送到標記；作者列 7 關 | [取得](https://content.luanti.org/packages/Hume2/boxworld3d/)；單人解謎玩法 | 目錄標 AGPL-3.0-only／CC BY-SA 3.0；發布與執行狀態未另測。 |
| [Build'N'Buy](https://github.com/Minetest-j45/build-n-buy) | 看範例建築、到商店拿材料，再重建指定作品 | [取得](https://content.luanti.org/packages/j45/build_n_buy/)；單人結算未實跑 | MIT／素材逐資料夾列授權，目錄主標 CC BY-SA 4.0；最後提交 2022-08-15。 |
| [Parkour](https://github.com/C-C-Minetest-Server/parkour) | 已有跑酷遊戲模組及關卡節點；可擷取部分 API／節點供其他關卡使用 | 目錄標單人；[取得](https://content.luanti.org/packages/Emojiminetest/parkour/) | LGPL-2.1+／CC BY-SA 4.0；目錄連到 jam 分支，不能把 main 的內容自動當作同一發布版。 |
| [Drift Game](https://github.com/mt-historical/driftgame) | 程序道路、車輛打滑與漂移、不同地面抓地力、輪胎煙霧 | 作者建議單人或本機多人；[取得](https://content.luanti.org/packages/mt-mods/driftgame/) | LGPL-2.1-only／CC BY-SA 3.0；是駕駛示範環境，沒有確認完整賽事；最後提交 2026-07-13。 |
| [MineKart](https://github.com/TerraQuest-Studios/MineKart) | 程序生成賽道的賽車原型 | [取得](https://content.luanti.org/packages/wsor4035/minekart/)；單人及勝負未測 | 目錄標 MIT／CC BY 3.0；作者明示 WIP，最後提交 2021-10-10。 |
| [Run Or Fall](https://gitlab.com/niwla2305/runorfall) | 在身後不斷掉落的平台上跑，最後掉下去的人獲勝 | 作者明示可獨自或多人跑；[取得](https://content.luanti.org/packages/niwla23/runorfall/) | 目錄標 AGPL-3.0-only／CC BY 3.0，作者要求逐檔核對混合授權；獨自遊玩的回合判定未測。 |
| [Color Block](https://github.com/jgordon510/minetest_color_block) | 顯示顏色 → 跑到對應地板 → 淘汰 → 逐輪加速 | 作者描述多人淘汰；[取得](https://content.luanti.org/packages/jgordon510/color_block/) | GPL-2.0+／CC BY-SA 3.0 為目錄聲明；沒有找到單人或 bot 證據。 |

### Luanti：小遊戲模組與既有場地管理

[arena_lib](https://gitlab.com/zughy-friends-minetest/arena_lib)已有場地管理、場地編輯、入口告示牌、玩家佇列及回合介面；[作者目錄](https://content.luanti.org/packages/Zughy/arena_lib/)標記 AGPL-3.0-or-later。這是管理函式庫，本身不算一款遊戲；各遊戲有獨立授權與場地需求。

| 小遊戲／來源 | 已有玩法 | 單人與內容缺口 | 作者目錄的程式／素材授權 |
| :--- | :--- | :--- | :--- |
| [Balloon Bop](https://content.luanti.org/packages/MisterE/balloon_bop/)／[原始碼](https://gitlab.com/zughy-friends-minetest/balloon_bop) | 不讓氣球落地，撞向尖刺得分，漏掉 3 顆結束，有排行榜 | **明示單人及多人**；需用編輯器布置場地、尖刺與生成點 | MIT／CC0；arena_lib 相依另計。 |
| [Seekblock](https://content.luanti.org/packages/empeeu/seekblock/)／[原始碼](https://github.com/empeeu/seekblock) | 在一堆方塊中找出貼圖不同的一個；指令生成、時間上限、自動清場與勝利特效 | 每名玩家可開自己的題目；完整單人流程未測；是獨立模組，未聲稱需要 arena_lib | Apache-2.0／Apache-2.0。 |
| [ColourJump](https://content.luanti.org/packages/MrFreeman/colour_jump/)／[原始碼](https://gitlab.com/mrfreeman_works/ColourJump) | 趕到正確顏色平台，避免墜落與淘汰 | 多人淘汰流程；需自建場地及生成點，未找到 bot 證據 | GPL-3.0-only／CC BY-SA 4.0。 |
| [Sumo](https://content.luanti.org/packages/MisterE/sumo/)／[原始碼](https://gitlab.com/zughy-friends-minetest/sumo) | 棍棒推人、撐竿跳、換位，把其他玩家打下平台 | 多人；需建場地與下方傷害區域 | GPL-3.0-only／GPL-3.0-only。 |
| [Block Bomber Mg](https://content.luanti.org/packages/MisterE/block_bomber_mg/)／[原始碼](https://gitlab.com/mistere123.coding/block-bomber-minigame) | 放炸彈、炸磚、拿能力強化、淘汰對手 | 多人；arena_lib 版，不是直接證明附完整大廳／地圖 | MIT／CC0；arena_lib 相依另計。 |
| [Fantasy Brawl](https://content.luanti.org/packages/giov4/fantasy_brawl/)／[原始碼](https://gitlab.com/zughy-friends-minetest/fantasy-brawl) | 選職業、使用技能、互相戰鬥 | 多人；作者指向 arena_lib 場地建置流程 | GPL-3.0-only／GPL-3.0-only。 |
| [Block League](https://content.luanti.org/packages/Zughy/block_league/)／[原始碼](https://gitlab.com/zughy-friends-minetest/block_league) | S4 League 風格隊伍動作遊戲，Touchdown／Deathmatch、武器配置 | 多人；作者提供 A.E.S. 公開伺服器試玩，地圖打包狀態未核對 | AGPL-3.0+／CC BY-SA 4.0。 |
| [Skywars](https://content.luanti.org/packages/giov4/skywars/)／[原始碼](https://gitlab.com/zughy-friends-minetest/skywars) | 浮島、搜寶箱、收集裝備、淘汰其他玩家 | 多人；需配置場地、寶物表與寶箱，未找到 bot 證據 | GPL-3.0-only／GPL-3.0-only。 |

### 其他原生 3D 遊戲：已有可玩內容與關卡

| 來源 | 已有內容與取得入口 | 維護／授權／限制 |
| :--- | :--- | :--- |
| [Neverball／Neverputt](https://github.com/Neverball/neverball) | 傾斜地面讓球穿越障礙、收金幣、限時過關、紀錄與重播；同一來源另有迷你高爾夫 Neverputt。[官方入口](https://neverball.org/)、[網頁版](https://play.neverball.org/)、[下載](https://neverball.org/download.php) | 452 stars，最後提交 2026-11-12。專案 GPL-2.0-or-later，字型與部分檔案另有條款；LICENSE 明示 ease.c 為 GPLv3，不能將每檔都當 GPLv2-only。已查到 8 組 Neverball 關卡集清單，沒有實跑。 |
| [SuperTuxKart](https://github.com/supertuxkart/stk-code) | 單人故事與賽車、計時、足球、尋蛋、對戰模式；官方列 21 條賽道及社群附加內容。[下載／來源包](https://github.com/supertuxkart/stk-code/releases/tag/1.5) | 5,485 stars，最後提交 2026-11-03。程式 GPL-3.0+，素材混合授權。開發版需另外取得 stk-assets；1.5 完整來源包含資產，約 726 MB，未下載。官方 FAQ 明示沒有主動廣告與微交易。 |
| [Marble Marcher](https://github.com/HackerPoet/MarbleMarcher) | 在分形地形滾球到旗子、躲墜落與擠壓，24 關。[作者下載](https://codeparade.itch.io/marblemarcher) | 2,560 stars，最後提交 2019-04-22，GPL-2.0。作者不再規劃主要更新；素材逐項授權未完整盤點。 |
| [Marble Marcher Community Edition](https://github.com/WAUthethird/Marble-Marcher-Community-Edition) | 延續前者，增加關卡、關卡／分形編輯器、重播、圖形設定。[作者下載](https://michaelmoroz.itch.io/mmce) | 288 stars，最後提交 2024-12-12，GPL-2.0。README 明示 compute shaders 導致 **macOS 無法正常運作**；不可直接當成本機 Mac 可用候選。作者的加速幅度宣稱未獨立測量。 |

Native 來源：[Neverball LICENSE](https://github.com/Neverball/neverball/blob/master/LICENSE.md)、[關卡集](https://github.com/Neverball/neverball/blob/master/data/sets.txt)、[SuperTuxKart FAQ](https://supertuxkart.net/FAQ)、[COPYING](https://github.com/supertuxkart/stk-code/blob/master/COPYING)、[建置與資產說明](https://github.com/supertuxkart/stk-code/blob/master/INSTALL.md)、[Marble Marcher README](https://github.com/HackerPoet/MarbleMarcher)、[Community Edition README](https://github.com/WAUthethird/Marble-Marcher-Community-Edition)。

## 3. Five-Pillar Due Diligence

### BlockCity

- Maintenance & Governance：預設分支最後提交 2026-10-26；沒有獨立維護者人數與長期版本穩定性的驗證。
- Community Health：0 stars；README 有線上入口、截圖及 Playwright 測試，測試沒有在本輪執行。
- Setup Friction：README 指定可直接開 index.html；入口使用倉庫內的 three.js、CSS 與 JavaScript，沒有要求安裝後端。這是作者支援的啟動方式，尚未實跑。
- Modularity & Reusability：data.js 列出六個 place，各有 js/places/* 實作；已讀 obby.js 的場景與障礙生成、core.js 的最佳紀錄／徽章／錢包儲存。共用角色、bots、介面與本機資料已有來源。
- Supply Chain & Licensing：LICENSE 為 MIT，vendor 附 three.js MIT。README 稱遊戲內容由程式原創生成；launcher.js 與 core.js 顯示用遊玩所得幣購買造型，已有商品目錄與獎勵提示。[README](https://github.com/ALEXalesha/BlockCity)、[LICENSE](https://github.com/ALEXalesha/BlockCity/blob/main/LICENSE)、[玩法清單](https://github.com/ALEXalesha/BlockCity/blob/main/js/data.js)、[本機資料](https://github.com/ALEXalesha/BlockCity/blob/main/js/core.js)。
- Summary：已有同一入口的多款單人 3D 遊戲；操作品質與介面干擾程度未驗證。

### Tux Obby 3D

- Maintenance & Governance：最後提交與 v1.2.0 發布日期為 2026-11-06。
- Community Health：0 stars，有作者截圖與測試場景；本輪沒有執行作者的測試。
- Setup Friction：原始碼要求 Godot 4.7、Forward+；發布頁提供 Windows EXE 與 Linux AppImage，沒有 Mac 成品。發布包清單已取得，沒有下載執行檔。
- Modularity & Reusability：level_catalog.gd 確有四筆關卡，各 5 個 checkpoint；來源含角色、鏡頭、關卡建構、障礙、HUD、記錄保存及音訊生成。README 列魚數為 26／18／20／16，尚未實測可收集性。
- Supply Chain & Licensing：原創程式及內容 MIT，Liberation Sans 為 OFL 1.1，Tux 使用聲明另外附在 THIRD_PARTY_NOTICES。README 稱沒有外部模型／材質／音樂。[README](https://github.com/ericnix/tux-obby-3d)、[關卡資料](https://github.com/ericnix/tux-obby-3d/blob/main/scripts/level_catalog.gd)、[第三方聲明](https://github.com/ericnix/tux-obby-3d/blob/main/THIRD_PARTY_NOTICES.md)。
- Summary：已有四個原生 3D 跑酷關卡、checkpoint 與本機紀錄；Mac 原始碼啟動未測。

### Medieval Madness

- Maintenance & Governance：最後提交與 v1.11.19 發布日期為 2026-10-08。
- Community Health：1 star；來源提供測試場景與 bot 自動遊玩指令，本輪沒有執行。
- Setup Friction：GDScript／Jolt，README 支援 Godot 4.4+、作者測試 4.7.2；發布清單有 Mac universal、Windows、Linux、Web。Web 為減少效果與音樂的版本。
- Modularity & Reusability：作者列出 2–8 個真人或 CPU 玩家、村莊建造、投石機、彈藥、破壞與勝負流程；可本機配 bot，線上 relay 是另一條啟動路徑。遊玩與效能尚未驗證。
- Supply Chain & Licensing：LICENSE 為 MIT；README 列出 ambientCG CC0 材質並稱其餘幾何、shader、聲音由程式產生。[README](https://github.com/awaescher/MedievalMadness)、[LICENSE](https://github.com/awaescher/MedievalMadness/blob/main/LICENSE)、[發布版](https://github.com/awaescher/MedievalMadness/releases/tag/v1.11.19)。
- Summary：已有可配 bot 的物理破壞遊戲及 Mac 發布入口，沒有實際遊玩結果。

### C.O.W.

- Maintenance & Governance：Codeberg 最後提交 2026-01-21；ContentDB 1.1.2 發布於同日，作者標記維護模式。
- Community Health：1 star，ContentDB 已有公開發布及使用者下載；沒有據此推定活躍維護者人數。
- Setup Friction：發布包約 3.78 MB；game.conf 要求 Luanti 5.14+，停用伺服器啟動選項。包內有地圖、模型、聲音及 27 個 Lua 檔，未執行。
- Modularity & Reusability：cow_levels、cow_highscore 等功能分在不同模組；cow_highscore/init.lua 使用本機 mod storage 保存最高分，cow_levels 讀取打包的 MTS 場景。
- Supply Chain & Licensing：程式 GPL-3.0+；素材 CC BY-SA 4.0，README 另記音樂原始作者與授權。[README](https://codeberg.org/Wuzzy/C.O.W./src/branch/master/README.md)。
- Summary：既有短回合、結算與本機分數保存，尚未取得遊玩驗證。

### 其他 Luanti 原始碼查核紀錄

- Glitch：15 stars，包約 33.03 MB；[README](https://codeberg.org/Wuzzy/Glitch/src/branch/master/README.md)要求保留選定的玩家物理設定，否則關卡可能無法完成。來源有能力、對話、NPC 與編輯器模組，未下載整包。
- Lazarr!：12 stars，包約 88.79 MB；[README](https://codeberg.org/Wuzzy/Lazarr/src/branch/master/README.md)列明世界資料保存進度與編輯器單關，外部 lzr_pack_* 關卡包以 mod 啟用；[編輯器文件](https://codeberg.org/Wuzzy/Lazarr/src/branch/master/LEVEL_EDITOR.md)可取得。字型 OFL 1.1，未下載整包。
- Sokoblox：最後提交 2024-11-20，0 stars、1 fork，ContentDB 最低 Luanti 5.8；[實際 LICENSE](https://github.com/jgordon510/luanti_sokoblox/blob/main/LICENSE.txt)明示程式與素材 CC0，但 GitHub 自動分類為 NOASSERTION。已讀包內關卡、地圖、移動與勝利判定程式；用玩家 metadata 記錄關卡及方塊狀態。

本輪沒有做完整相依／CVE 稽核，也沒有以 stars 證明遊戲品質或社群活躍度。

## 4. Architectural Decision Verdict

- Recommended Path：Option A，使用既有發布版及其原本支援的執行環境，先驗證原版。
- 已有多遊戲集合：BlockCity，六款玩法使用共用角色、bots、入口與本機資料；屬 Web 來源。
- 已有原生 Godot 遊戲：Tux Obby、Medieval Madness 等；兩者的發布平台、素材與系統版本分別核對。
- 已有共用 Godot 元件的多遊戲來源：Gamespice／zees-games 的 Wipeout、Deathrun、Dangerous Delivery 等。離線、內容 CDN、登入後端及素材授權是分開的條件，尚未實跑整合。
- 已有共同執行環境的內容清單：Luanti + C.O.W.／Glitch／Lazarr!／Sokoblox 等獨立遊戲。
- 已有共用大廳管理的模組：arena_lib 與各小遊戲；大部分需要另配置場地，多人項目尚未找到 bot 或單人勝負流程的證據。
- GPL／AGPL 遊戲沒有被當作閉源成品的可直接複製來源；最終產品是否開源尚未決定。
- 尚未選定最終引擎，也未移植 Roblox place、整合不同引擎內容或改造任何遊戲。

## 5. Minimalist MVP Plan

驗證範圍限定既有 C.O.W. 的原版流程；本輪尚未開始執行。

- 1 User Persona：本機玩家，不新增登入。
- 1 Core Interface：原版遊戲畫面及結算。
- 1 Core Data Entity：原版最高分，對應 cow_highscore 的 highscore_1。
- 1 Complete Loop：操作彈跳牛 → 擊中敵人得分 → 時間／生命耗盡 → 保存最高分 → 重開讀回。
- Phase 1：符合版本要求的 Luanti，安裝已核對的原版發布包並進入場景。
- Phase 2：完成回合與重開確認，記錄實際操作、結算、保存及介面行為。
- Scope Blacklist：不新增帳號、付費、微服務、自製角色控制器、遊戲入口平台或多遊戲混裝。

## 6. Next Actions

- [ ] 原版試玩 BlockCity 的六款遊戲、bots、本機紀錄與遊戲幣目錄介面。
- [ ] 原版試玩 Tux Obby 或 Medieval Madness，確認原生版本與實際操作。
- [ ] 按單一遊戲選取 Gamespice 依賴，先驗證 Wipeout 原創賽道與離線 bots；轉入地圖另行處理授權。
- [ ] 原版試玩 C.O.W. 的 2 分鐘回合與最高分保存。
- [ ] 原版試玩 Glitch 或 Sokoblox，確認第二種玩法與不同遊戲切換方式。
- [ ] 需要共用大廳時，實測 Balloon Bop 的單人場地與 arena_lib 相依。
- [ ] 需要更大關卡量時，試 Lazarr! 的原版關卡與既有編輯器。

### 已完成的下載與檔案驗證

| 發布包 | 大小 | 官方 SHA-256 | 結果 |
| :--- | ---: | :--- | :--- |
| [C.O.W. 1.1.2](https://cdn.content.luanti.org/uploads/90515c07ac.zip) | 3,781,706 bytes | `2869fc02aa02a6c6e68172e4c36af6f92ebbaa9c00b370424dd8258c7efde400` | 相符；有 Lua、模型／貼圖／音訊與 MTS 地圖。 |
| [Sokoblox 0.1.3](https://cdn.content.luanti.org/uploads/1e2d013bff.zip) | 3,600,795 bytes | `6611f3f78790720cfe48f3a3bb0247ca72e5db7a4d62ea8b92bb36bc71f1a8e9` | 相符；有關卡、移動、勝利判定與素材。 |
| [Piranesi 04228029-f1a426b](https://cdn.content.luanti.org/uploads/78f301a650.zip) | 16,635,329 bytes | `5b4003710f127e42225ce061404bab5140917144eea4c22a3e6629c178528660` | 相符；有 Lua、場景生成資料、模型／貼圖／音訊與授權。 |

SHA-256 來源為各項目的 ContentDB releases API。ZIP 與讀取用暫存資料保存在系統暫存目錄，不作為專案依賴。本報告中的「取得包內檔案」不等同遊戲啟動成功、通關或跨平台相容性驗證。

已以 HTTP Range GET 確認 BlockCity 與 Medieval Madness 的線上入口回傳 206 及 HTML；沒有在瀏覽器執行 WebGL 或操作遊戲。
