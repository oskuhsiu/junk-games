# Open-Source Scouting Report: Roblox 風格小遊戲來源

查核日期：2026-11-17。Stars 與預設分支最後提交日期為本日快照，提交日期採 UTC。

新增來源另見[遊戲來源擴大調查](game-source-expanded-scouting-report.md)，包含 Luanti 遊戲目錄、小遊戲模組及其他原生 3D 遊戲。

> Decision Verdict: Option A — 先採用原版可玩遊戲或範例作為內容驗證。
>
> Estimated MVP Delivery: 0.5–1 個工作天為原版取得與啟動驗證的規劃估計；不包含移植或多遊戲整合，尚未實測。
>
> Primary Recommendation: SuperTuxParty 是現成多遊戲集合的首要查核候選；接受程度取決於 GPL 與舊版工具鏈。需要寬鬆授權的單款起步內容時，使用 Kenney 套件及其 three.js 賽車移植版。

已有完整遊戲、遊戲集合及含關卡與素材的可玩起步範例。Roblox 遊戲來源與平台外遊戲來源分別記錄；尚未驗證任何 Roblox 遊戲能直接在 Polytoria、Rook、GodotLuau 或 Luau Engine 完整執行。

## 1. Requirement Scope and Boundaries

- Core Business Loop：玩家選擇一款小遊戲 → 遊玩 → 結算或保存結果 → 重玩或換另一款。
- Target Delivery Type：Desktop 或 Web，沒有指定 Web 優先。
- Licensing Constraint：能讀取、修改及依法散布程式與所需內容；尚未指定閉源，GPL 候選保留並明確標示。
- 遊戲方向：單人可玩、多款簡單或搞怪的 3D 小遊戲，避免購買提示干擾。
- 採用原則：先挑現成內容，再確認對應執行環境；不以引擎存在推論其平台上的全部遊戲都開源。

本報告使用以下分類：

- 完整遊戲：包含具體玩法及進度、結算或失敗／勝利流程，仍可能需要原平台或特定版本。
- 小遊戲集合：同一專案已有多組小遊戲與切換流程。
- 可玩起步範例：已有角色、場景、模型及操作，但不能直接當成有完整關卡量與發行流程的完成遊戲。
- 原始碼與素材套件：提供程式或內容，仍需匯入、補件及設定。

## 2. Shortlisted Candidates

評分為目前需求的來源適配判斷，並非實跑通過率。舊的完成遊戲保留為內容來源，維護風險另列。

| Repository | URL | Stars | Last Commit | Tech Stack | License | Risk Level | Rating |
| :--- | :--- | ---: | :--- | :--- | :--- | :--- | ---: |
| SuperTuxParty | [GitLab 原始碼](https://gitlab.com/SuperTuxParty/SuperTuxParty) | 109 | 2025-01-24 | Godot 4.2／GDScript | 程式 GPL-3.0-or-later；素材混合授權 | 維護較舊、素材需保留各自條款 | 4/5，集合候選 |
| Miner's Haven | [GitHub 原始碼](https://github.com/berezaa/minershaven) | 182 | 2019-09-18 | Roblox／Lua | Apache-2.0，品牌商用另有限制 | 歷史快照、依賴 Roblox | 3/5，原生 Roblox 來源 |
| Starter Kit Racing，three.js 移植 | [GitHub 原始碼](https://github.com/mrdoob/Starter-Kit-Racing) | 346 | 2026-07-07 | three.js／crashcat／JavaScript | 程式 MIT；Kenney 素材 CC0 | 範圍小、線上 CDN 相依 | 4/5，單款驗證 |
| HordeSurvival 3D | [GitHub 原始碼](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot) | 6 | 2026-11-10 | Godot 4.7+／GDScript | 程式 MIT；指定第三方素材 CC0 | 新的小型專案、尚未獨立驗證內容 | 3/5，完整單人遊戲候選 |

預設分支提交：[SuperTuxParty](https://gitlab.com/SuperTuxParty/SuperTuxParty/-/commit/4812d74606bb008af215a7a1eae280c78f23ce60)、[Miner's Haven](https://github.com/berezaa/minershaven/commit/d5c8b41ca8ed9f1bd91176ec397e8dff9a259130)、[three.js Racing](https://github.com/mrdoob/Starter-Kit-Racing/commit/40942fbcefc833a80db6583040fcba27e0e7e6c1)、[HordeSurvival](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot/commit/5905acaeef842893e36674ea70f1276332ac6f61)。

### 可直接取得的入口

| 來源 | 遊戲與取得方式 | 已有內容與限制 |
| :--- | :--- | :--- |
| [SuperTuxParty](https://gitlab.com/SuperTuxParty/SuperTuxParty) | [原始碼](https://gitlab.com/SuperTuxParty/SuperTuxParty/-/tree/dev)、[作者下載頁](https://supertux.party/download/latest/)、[作者 itch 頁](https://anti.itch.io/super-tux-party) | 多款 party minigame、AI 對手、選單、角色、場景與聲音；Godot 4.2 dev 分支與已發布版本要分開判讀。 |
| [Miner's Haven](https://github.com/berezaa/minershaven) | [直接下載 minershaven.rbxl](https://raw.githubusercontent.com/berezaa/minershaven/master/minershaven.rbxl)、[Lua scripts](https://github.com/berezaa/minershaven/tree/master/src) | 原作者釋出的工廠／tycoon 遊戲快照；完整 place 約 7.95 MB。README 要求先發布到 Roblox，Play Solo 在發布前不能正常運作。 |
| [three.js Racing](https://github.com/mrdoob/Starter-Kit-Racing) | [線上遊戲](https://mrdoob.github.io/Starter-Kit-Racing/)、[賽道編輯器](https://mrdoob.github.io/Starter-Kit-Racing/editor.html) | 車輛控制、賽道、模型、音效、圈速 HUD、依賽道保存最佳圈速。 |
| [HordeSurvival 3D](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot) | [線上版本入口](https://mohsen-niksirat.github.io/Horde_Survival_3D_Godot/)、倉庫中的 project.godot | 第三人稱生存、經驗值、升級、武器、敵人、勝負與本機存檔；網頁入口可取得，但玩法尚未實測。 |
| [Kenney 3D Platformer](https://github.com/KenneyNL/Starter-Kit-3D-Platformer) | [原始碼 ZIP](https://github.com/KenneyNL/Starter-Kit-3D-Platformer/archive/refs/heads/main.zip)，以 Godot 4.6 開啟 project.godot | 可玩起步範例：雙跳、金幣、掉落平台、鏡頭、場景、模型、音效；不是完整多關卡遊戲。程式 MIT，素材 CC0。 |
| [Kenney Racing](https://github.com/KenneyNL/Starter-Kit-Racing) | [原始碼 ZIP](https://github.com/KenneyNL/Starter-Kit-Racing/archive/refs/heads/main.zip)，Godot 4.6 | 可玩駕駛與賽道建構範例，含車輛、賽道模型、煙霧和聲音；完整賽事流程不能僅由 README 推定。程式 MIT，素材 CC0。 |
| [Kenney FPS](https://github.com/KenneyNL/Starter-Kit-FPS) | [原始碼 ZIP](https://github.com/KenneyNL/Starter-Kit-FPS/archive/refs/heads/main.zip)，Godot 4.6 | 可玩射擊範例：移動、跳躍、射擊、換武器、敵人與場景；程式 MIT，素材 CC0。 |
| [Kenney City Builder](https://github.com/KenneyNL/Starter-Kit-City-Builder) | [原始碼 ZIP](https://github.com/KenneyNL/Starter-Kit-City-Builder/archive/refs/heads/main.zip)，Godot 4.6 | 放置／移除建築、範例城市、鏡頭、保存／讀取；屬建造沙盒範例，未宣稱包含完整城市經濟。程式 MIT，素材 CC0。 |

Kenney 倉庫快照：3D Platformer 為 1,279 stars／2026-03-12，Racing 為 458 stars／2026-08-21，FPS 為 1,024 stars／2026-03-12，City Builder 為 1,513 stars／2026-03-12。

### Roblox 原生遊戲與官方模板

[Roblox 官方模板目錄](https://create.roblox.com/docs/resources/templates)提供可在 Studio 取得及修改的遊戲模板。平台外散布素材的權利與相容性仍需另外確認，不能把 uncopylocked 直接等同 MIT／Apache 授權。

| 來源 | 玩法與現成內容 | 取得方式或限制 |
| :--- | :--- | :--- |
| Platformer | 雙跳、衝刺、翻滾、長跳、移動平台、單向平台、金幣與示範塔關卡 | 官方模板頁的 Platformer 入口或 Studio 模板。 |
| Classic Obby | 檢查點、加速板、跳躍板、障礙與傷害物件 | 官方模板頁的 Classic Obby 入口。 |
| Line Runner | 無限橫向跑步、場景物件與分數玩法 | 官方模板頁的 Line Runner 入口。 |
| Racing／Classic Racing | 可駕駛車、模組賽道；Classic Racing 有 checkpoint 物件 | 官方模板頁或 Studio 模板。 |
| Move It Simulator | 移動與升級、3D 場景和腳本 | 官方模板頁的 Move It Simulator 入口。 |
| Mansion of Wonder | 沿軌道乘車並射擊敵人、場景與分數 | 官方模板頁的 Mansion of Wonder 入口。 |
| Laser Tag／FPS System | 槍械、回合／分數、射擊場景或練習目標 | Laser Tag 以多人玩法為主，單人驗證可先看 FPS System。 |
| [Plant](https://create.roblox.com/docs/resources/plant-reference-project) | 播種 → 澆水 → 收成 → 出售，含農場場景、UI、資料保存與 client／server 程式 | 文件提供 game 頁的 Edit in Studio 取得方式；含硬／軟通貨購買系統。 |
| [Infinite Mining Game Kit](https://create.roblox.com/store/asset/4920625917) | Andrew Bereza 公開的 Azure Mines 風格挖礦起步套件 | [作者網站](https://ber.gg/)直接連到此 Creator Store 項目；授權與平台外重用仍需另外核對。 |
| [Slither](https://github.com/littensy/slither) | 完整 Roblox 休閒蛇遊戲程式，含 UI、貼圖與音效檔 | MIT，204 stars，最後提交 2025-12-02。仍有 Roblox 資產配置及第三方素材條款，且不是本次主打的第三人稱 3D 闖關類型。 |
| [OverEngineered](https://github.com/anywaymachines/overengineered) | 車輛／機械建造與破壞沙盒，含遊戲邏輯、組裝 place 與開發流程 | Apache-2.0，31 stars，2025-12-06 封存；官方資料庫／反作弊子模組不公開，作者稱本機開發不需要它們。 |
| [SkyRally](https://github.com/retrospec13/skyrally-public) | 賽車與飛機、Luau、地圖定義、boss、GLB、UI 與部分音效 | MIT 程式、指定素材 CC BY 4.0；2 stars，最後提交 2026-11-14。約 1.23 GB，需匯入並重新對應資產 ID，沒有打包好的 rbxl／rbxlx，不能列為一鍵可玩整包。 |

### 其他已找到但尚未列為優先採用的遊戲

以下項目的功能主要來自各自 README 與檔案目錄，未執行驗證。

| 來源 | 已有玩法 | 目前採用缺口 |
| :--- | :--- | :--- |
| [Paçoca](https://github.com/PacocaPlatform/pacoca)／[線上入口](https://playpacoca.org/) | Godot 4.7 的 2.5D 跑跳、衝刺、收集、敵人、關卡選擇與地圖編輯器 | 未確認專案授權；有 Mixamo 與音樂來源，須分別核對。 |
| [OpenCity](https://github.com/webgl-games/opencity) | Godot 4.7 城市步行、開車、卡車、直升機與坡道 | MIT／CC0 自述；只有少量提交，原型成熟度未測。 |
| [ForestWorld](https://github.com/marcencar-lab/ForestWorld) | Godot 4.7 生存、釣魚、採集、建屋、敵人與沙盒 | MIT 自述，幾何／聲音程序生成；主要提供 Windows build，Forward+／Vulkan 相依需確認。 |
| [Snep](https://github.com/iskamag/snep-game)／[線上入口](https://iskamag.com/games/snep/) | 單人市集散步、對話、收集與祈願；有 Blender 場景與 GLB | 未確認整體程式與素材授權。 |
| [3D Horror Game](https://github.com/yassine-mathlouthi/3d-horror-game) | Godot 4.5 廢屋探索、拾取、鑰匙、背包與行動控制 | 程式 Apache-2.0，第三方模型、貼圖、動畫另計；勝負、目標與敵人仍不完整。 |
| [Facility 13](https://github.com/CommunityPokeOrg/godot-fps-horror) | Godot 4.3+ 程序生成設施、筆記、鑰匙、手電筒、敵人與出口 | 專案授權尚未確認；保存、選單與難度流程不完整。 |
| [ShadowManor](https://github.com/JungCyx/ShadowManor) | Godot 4.3 三關 FPS 恐怖遊戲，殭屍、寶箱、鑰匙與出口 | 程式與多項外部素材授權未確認。 |
| [3D Racing Game](https://github.com/Firet/3d-racing-game) | Godot 3.5.3 賽車、車輛、場景與環境 | 程式 GPL-3.0，素材授權未確認，版本較舊。 |
| [Tactical Slash](https://github.com/sion-rgb/tactical-slash)／[線上入口](https://sion-rgb.github.io/tactical-slash/) | Godot 4.7 格子回合戰鬥、職業、敵人 AI 與勝負 | MIT／指定素材 CC0 自述；玩法與本次即時 junk game 的方向不同。 |
| [Arcade 3D](https://github.com/webgl-games/arcade-3d)／[線上入口](https://webgl-games.github.io/arcade-3d/) | three.js 的探索、戰鬥、破壞、火箭等五組模式，離線／bot 玩法 | MIT 自述；完整網站還含帳號、付費及 Stripe 流程，不能以離線頁推定整個網站符合本次介面要求。 |
| [3D Platformer](https://github.com/SarthakBharad-Godot/3d-platformer) | Godot 多關卡、金幣、敵人、傷害、終點與分數 | 程式 GPL-3.0；模型、紋理、音樂等來自多個來源，條款需逐項確認。 |

非原作者彙整的 uncopylocked／open-source games 檔案集合，若對轉載內容的授權來源沒有逐項說明，未列為可直接散布的候選。

## 3. Five-Pillar Due Diligence

### SuperTuxParty

- Maintenance & Governance：dev 預設分支最後提交為 2025-01-24，超過 12 個月，維護風險較高；GitLab last_activity 並未當作最後程式提交日期。
- Community Health：GitLab API 為 109 stars、28 forks；有官方網站、原始碼與作者下載頁。
- Setup Friction：dev README 與 project.godot 標示 Godot 4.2；git 來源含 Git LFS 管理的圖片、Blender、音訊等，clone 時需要取得 LFS 內容。發布包與 dev 分支應分別驗證。
- Modularity & Reusability：plugins/minigames 有 12 個目錄：boat_rally、bowling、dungeon_parkour、escape_from_lava、escape_from_lava_1v3、forest_run、harvest_food、haunted_dreams、hurdle、kernel_compiling、knock_off、memory。1v3 變體是獨立目錄，不代表 12 款完全不同設計。官方版本說明提到 AI 對手及小遊戲 AI 修正，單人搭配 bot 的完整流程尚未實跑。
- Supply Chain & Licensing：程式 GPL-3.0-or-later。素材混合 CC0、CC BY、CC BY-SA、GPL 等，不能將全部素材簡化為同一種 CC 授權。[README](https://gitlab.com/SuperTuxParty/SuperTuxParty/-/blob/dev/README.md)、[小遊戲目錄](https://gitlab.com/SuperTuxParty/SuperTuxParty/-/tree/dev/plugins/minigames)、[美術授權](https://gitlab.com/SuperTuxParty/SuperTuxParty/-/blob/dev/licenses/LICENSE-ART.md)、[聲音授權](https://gitlab.com/SuperTuxParty/SuperTuxParty/-/blob/dev/licenses/LICENSE-MUSIC.md)。
- Summary：最接近現成多遊戲集合的候選；需要接受 GPL 並驗證較舊工具鏈與 AI 遊玩流程。

### Miner's Haven

- Maintenance & Governance：2019 年快照，最新提交 2019-09-18；不代表目前線上版的最新遊戲。
- Community Health：原作者 Andrew Bereza 在自己的網站與 GitHub 公開，倉庫為 182 stars、59 forks。
- Setup Friction：有完整 minershaven.rbxl 及可瀏覽的 src；README 要求先發布到 Roblox，不能將它描述為直接離線可玩的成品。
- Modularity & Reusability：工廠建造、礦石產線、升級、角色與 UI 等來源已公開；src 也有 DataStore、商城、抽箱、廣告／分析等程式。保留哪些機制需要依實際玩法判斷，不能推定無課金提示。
- Supply Chain & Licensing：原作者以 Apache-2.0 釋出檔案並明示可用材料製作原創商業作品，但 Miner's Haven 名稱與品牌不可未經許可商用。CREDITS 列出大量貢獻者；外部素材與資產 ID 尚未完整盤點。[作者倉庫](https://github.com/berezaa/minershaven)、[CREDITS](https://github.com/berezaa/minershaven/blob/master/CREDITS)。
- Summary：是實際 Roblox 完整遊戲的來源證據；不代表移到第三方引擎的成本已解決。

### Starter Kit Racing three.js 移植

- Maintenance & Governance：最後提交 2026-07-07，功能範圍相對小，未完成維護者 bus factor 查核。
- Community Health：346 stars、81 forks，來源為 three.js 作者 mrdoob 的倉庫。
- Setup Friction：HTML 與 JavaScript 專案，入口載入 three.js 0.185.1 及 crashcat 0.0.3 的 CDN 模組；需經 HTTP 服務，不能推定雙擊 HTML 就能運作。
- Modularity & Reusability：有車輛、物理、音效、賽道、賽道編輯器及 LapTimer。LapTimer 程式包含通過賽道格、完成圈、顯示圈速及用 localStorage 保存最佳圈速的流程。[入口](https://github.com/mrdoob/Starter-Kit-Racing/blob/master/index.html)、[LapTimer](https://github.com/mrdoob/Starter-Kit-Racing/blob/master/js/LapTimer.js)。
- Supply Chain & Licensing：倉庫程式 MIT，Kenney 遊戲素材 CC0，crashcat／three.js 相依仍需保留其各自條款。[README](https://github.com/mrdoob/Starter-Kit-Racing)、[LICENSE](https://github.com/mrdoob/Starter-Kit-Racing/blob/master/LICENSE)。
- Summary：可用來驗證一款單人小遊戲的完整計時與保存循環，並非 Roblox 相容引擎或多遊戲平台。

### HordeSurvival 3D

- Maintenance & Governance：最後提交 2026-11-10，近期仍在更新；維護規模小。
- Community Health：6 stars、0 forks，尚缺足夠獨立使用案例。
- Setup Friction：README 指定 Godot 4.7+，以 project.godot 開啟；有 Web／Android 匯出配置。網頁入口可取得，不代表 WebGL 與完整遊玩流程已驗證。
- Modularity & Reusability：README 列出 15 分鐘勝利／無限模式、角色、武器、敵人、升級、關卡與本機存檔。倉庫目錄列有 36 個 tscn、60 個模型檔及遊戲腳本；檔案數不是可玩程度或效能證據。
- Supply Chain & Licensing：LICENSE 將程式列為 MIT，資產清單列出 Kenney／KayKit CC0 套件，使用的 GLB／PNG 有放在 git；未提供原始素材 ZIP 不等同遊戲缺少引用的模型。[README](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot)、[LICENSE](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot/blob/main/LICENSE)、[素材清單](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot/blob/main/docs/ASSET_CREDITS.md)。
- Summary：是平台外完整單人 3D 遊戲候選，功能與遊玩品質仍待實跑。

本次未做候選的完整相依套件／CVE 稽核，也未證明社群成長或維護者 bus factor。

## 4. Architectural Decision Verdict

- Recommended Path：Option A，先取得並執行原版遊戲或範例。
- 現成多遊戲集合：先核對 SuperTuxParty 發布版與 dev 分支，確認單人加 bot 的玩法與 GPL 接受程度。
- 單款小遊戲的快速內容驗證：three.js Racing 已有計時、賽道與本機紀錄流程；Kenney 的跑酷／賽車／FPS 可作較小範例。
- 原生 Roblox 遊戲來源：Miner's Haven 與官方模板已存在，但第三方引擎相容性及外部服務依賴仍需以實際遊戲驗證。
- Godot 完整單人遊戲：HordeSurvival 可加入試跑清單。

這是來源採用與原版驗證的選擇，尚未決定最終多遊戲整合架構，也沒有認定不同引擎的內容可直接混裝。

## 5. Minimalist MVP Plan

本節以 three.js Racing 的既有單人循環作為小範圍內容驗證，與 SuperTuxParty 集合驗證分開執行。

- Core User Story：玩家能開車完成一圈，看到圈速，重新開啟仍能讀到最佳紀錄。
- Starter Architecture：沿用原倉庫 HTML、車輛、物理、賽道、圈速與模型，原版先行。
- 1 User Persona：本機玩家。
- 1 Core Interface：賽車畫面與現有圈速 HUD。
- 1 Core Data Entity：LapRecord，track_id 與 best_seconds；對應既有 localStorage 邏輯。
- 1 Complete Loop：輸入控制 → 完成圈 → 保存最佳紀錄 → 顯示並讀回。
- Phase 1：取得原版、經 HTTP 啟動、確認模型／音效／操作。
- Phase 2：完成一圈及重開讀回，再驗證既有賽道編輯器。
- Scope Blacklist：不新增帳號、多人、微服務、付費系統、分析後台或 CI/CD。

## 6. Next Actions

- [ ] 原版試玩 SuperTuxParty，確認一位玩家搭配 AI 及小遊戲選擇流程。
- [ ] 原版試玩 three.js Racing 的計時與保存流程。
- [ ] 若選 Godot，按目標玩法試 Kenney 範例或 HordeSurvival。
- [ ] 若選 Roblox 相容引擎，以簡單官方模板先測相容性，再測 Miner's Haven 等完整遊戲。

### 已完成的查核

- 已讀取主要候選 README、授權、檔案目錄與預設分支提交資料。
- 已以直接 HTTP Range GET 確認 minershaven.rbxl 回傳 206、總長 7,949,775 bytes，開頭為 Roblox binary place 標記，並非錯誤 HTML 或 LFS pointer。
- 已確認 Kenney Platformer 的 character.glb 回傳 206、總長 87,624 bytes，開頭為 glTF binary 標記。
- 已確認 three.js Racing、HordeSurvival Web 入口及 SuperTuxParty 下載頁可取得 HTML。這僅證明頁面可取得，沒有證明互動玩法或下載包執行成功。
- 已直接讀取 SuperTuxParty GitLab API、Godot 版本、LFS 設定、12 個小遊戲目錄及素材授權清單。

候選尚未實際執行或遊玩，本次沒有啟動 Godot 編輯器或安裝新工具。

相關引擎與平台見 [Roblox 開源替代品調查](roblox-open-source-scouting-report.md)。
