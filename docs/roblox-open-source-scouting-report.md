# Open-Source Scouting Report: Roblox 開源替代品

查核日期：2026-11-17。GitHub stars 與提交日期為該日快照，提交日期採 UTC。

> Decision Verdict: Option B — 優先沿用現成平台與擴充介面。
>
> Estimated MVP Delivery: 尚待候選實跑後估算；先以 1–2 個工作天作為採用驗證的規劃估計。
>
> Primary Recommendation: 優先驗證 Polytoria，其次為 GodotLuau；需要執行既有 Roblox place 時評估 Rook。

Roblox 本體沒有以可直接 fork 整套平台的開源專案釋出。官方公開的 Luau 是語言、執行環境與相關工具，並不包含整個 Roblox Studio、播放器和線上服務。[Roblox 官方條款](https://en.help.roblox.com/hc/en-us/articles/115004647846-Roblox-Terms-of-Use)、[Luau 原始碼與範圍](https://github.com/luau-lang/luau)

本報告評估引擎與平台；遊戲程式、關卡和素材另見[遊戲來源調查](game-source-scouting-report.md)。查核時 Polytoria 官方 project-templates 倉庫僅有 baseplate，核心程式的 samples 是 baseplate、test、testui，不能據此認定已有可直接沿用的小遊戲目錄。[官方模板倉庫](https://github.com/Polytoria/project-templates)、[核心 samples](https://github.com/Polytoria/polytoria-game/tree/main/Polytoria/samples/worlds)

[擴大遊戲來源調查](game-source-expanded-scouting-report.md)已補上 BlockCity 六遊戲集合、原生 Godot 遊戲及 Luanti 的內容目錄。下列引擎評估不是最終產品的引擎選擇；現成遊戲的支援環境分別記錄在內容報告。

## 1. Requirement Scope and Boundaries

- Core Business Loop：選一款單人小遊戲 → 遊玩 → 保存結果 → 換另一款。
- Target Delivery Type：尚未限定；原生與 Web 都可接受，Web 並非優先條件。
- Licensing Constraint：需能自行修改與發行；尚未限定是否閉源，保留 MIT、Apache、MPL、GPL 候選並分別記錄條件。
- 內容方向：Roblox 風格的多款 junk game，指簡單、搞怪的小遊戲，並非垃圾收集題材。
- 介面方向：不做滿畫面的購買提示。
- 採用順序：先評估別人完成的系統，確認具體缺口後才決定補做哪些部分。

調查涵蓋 20 多個相關專案，包含獨立平台、相容引擎、歷史客戶端復刻、網站後端與未完成原型。這些類別的可重用範圍不同。

## 2. Shortlisted Candidates

評分為本次需求的採用適配判斷。

| Repository | URL | Stars | Last Commit | Tech Stack | License | Risk Level | Rating |
| :--- | :--- | ---: | :--- | :--- | :--- | :--- | ---: |
| Polytoria | [原始碼](https://github.com/Polytoria/polytoria-game) | 299 | 2026-11-09 | Godot／.NET／Luau | MPL-2.0 | 官方服務串接有私有介面 | 4/5 |
| GodotLuau | [原始碼](https://github.com/Pimpoli/GodotLuau) | 6 | 2026-07-30 | Godot／C++／Luau | MIT | 早期專案、維護集中 | 3/5 |
| Rook | [原始碼](https://github.com/AsyncFinn/rook) | 27 | 2026-11-16 | Rust／wgpu／Rapier／Luau | Apache-2.0 | 相容性仍在開發 | 3/5 |
| Blip，原 Cubzh | [原始碼](https://github.com/bliporg/blip) | 287 | 2026-03-01 | C／C++／Luau | Apache-2.0 | 公開版建置尚未可用 | 暫不採用 |

日期對應的提交：[Polytoria](https://github.com/Polytoria/polytoria-game/commit/0fd01d21d5fb25b31cf1eaf370b5b052415d16cf)、[GodotLuau](https://github.com/Pimpoli/GodotLuau/commit/7044a11c1bcc2eac2a91155e829a5821d92ab66e)、[Rook](https://github.com/AsyncFinn/rook/commit/d0cd598bb92718644f3f70dd9d63b80cdf09b3e2)、[Blip](https://github.com/bliporg/blip/commit/905aacdb0344d535dfb9a35a1bdbc66e0d0a4159)。

### 其他候選與範圍

| 專案 | 授權與查核結果 |
| :--- | :--- |
| [The Mirror Classic](https://github.com/mirror-engine/the-mirror) | README 標明 Classic 採 MIT，含 Godot client／server、網頁後端、編輯器、視覺腳本與角色控制器；需要自訂 Godot fork。公開分支最後提交為 2025-08-28，專案方向已轉向 V2。 |
| [Kinemium Engine](https://github.com/quadigen/Kinemium-Engine) | MIT；有 Roblox 式服務、內建編輯器與多人模式。README 公告正以 Odin 重建 runtime、renderer、editor 與 scripting architecture。 |
| [Gargantuan](https://github.com/rniraclefire/gargantuan) | MPL-2.0；獨立 Roblox 式引擎。現行 README 公告作者停止開發並尋找接手者。舊的 Team Fireworks URL 已移轉。 |
| [Luanti，原 Minetest](https://github.com/luanti-org/luanti) | 核心 LGPL-2.1-or-later，素材另有授權；成熟的 voxel 遊戲創作與模組平台，可單人與自架，但不相容 Roblox API。 |
| [s&box](https://github.com/Facepunch/sbox-public) | C# 引擎、編輯器與工具程式採 MIT；原生 Source 2 核心以預編譯 binary 提供，受另外的 EULA 約束。 |
| [Facepunch Sandbox](https://github.com/Facepunch/sandbox) | MIT 的 sandbox 遊戲層，依賴 s&box runtime，並非獨立引擎。 |
| [Librebox demo](https://github.com/StayBlue/librebox-demo) | MIT；Roblox 相容引擎方向，現階段為 rendering demo。README 將物理、玩家、輸入、GUI 與 server 列為未來功能。最後提交為 2025-08-23。 |
| [Librebox fork](https://github.com/Librebox-Developers/Librebox) | MIT；源自 StayBlue/librebox-demo，README 仍描述有限的 rendering demo，不能視為另一套已完成平台。 |
| [NetBlox](https://github.com/AsertCreator/NetBlox) | MIT 的 C# Roblox 重製；有 client／server 與地圖載入。Gen 2 README 明示角色不能正常生成，多數 Instance 類別未完成，使用者腳本暫停。附帶歷史地圖另涉及原作者內容。 |
| [Kubaria](https://github.com/ermak-dev/kubaria) | MIT 的 Godot 相容引擎方向；只有一次提交，尚缺持續維護證據。使用自訂 Godot 與額外服務，素材需另備。 |
| [Novetus](https://github.com/Novetus/Novetus_src) | 工具程式採 MIT，提供舊版客戶端啟動與伺服器工具；歷史 Roblox 客戶端及大量地圖、物品並非其原創程式。 |
| [OpenRBX](https://github.com/OpenRBX-org/OpenRBX) | 專案標示 GPL-3.0，是 2007 年 Roblox source port；README 明示來自 RBXDecomp 還原程式。該標示本身不足以確認全部歷史內容的散布權利。 |
| [OpenBLOX](https://github.com/EGAMatsu/OpenBLOX) | 面向舊地圖的替代客戶端，涵蓋 PC／DS／Wii；README 要求舊 Roblox 的 content 目錄，格式相容性有限，專案授權仍需釐清。 |
| [Roblox Freedom Distribution](https://github.com/Windows81/Roblox-Freedom-Distribution) | 專案標示 GPL-3.0；自架歷史 Roblox 的工具，依賴既有 Roblox binaries。 |
| [Rboxlo2](https://github.com/fossabot/Rboxlo2) | Unlicense；歷史 Roblox 私服／復刻後端，仍依賴舊客戶端，並非獨立引擎。 |
| [MercuryCore](https://github.com/oldrobloxproyects/MercuryCore) | Unlicense；網站、資料庫、資產與經濟系統，client 的特權資產及整合不在核心範圍。 |
| [歷史 OpenBlox](https://github.com/openblox/openblox) | GPL-3.0 reference client，另有 libopenblox 與 Studio；與其他同名 OpenBlox 專案不同，目前查到的文件不足以確認可直接使用的完整平台流程。 |
| [rollerozxa/OpenBlox](https://github.com/rollerozxa/OpenBlox) | Roblox 風格的 Minetest game／mod；已封存，程式 GPL-3.0、貼圖 CC-BY-SA，第三方模組另計。 |
| [FreeBlox](https://github.com/Cesarius187/FreeBlox) | MIT；只有少量提交，未找到足以確認完整遊戲平台能力的內容。 |
| [Garysguff/openblox](https://github.com/Garysguff/openblox) | MIT；少量提交，公開程式與內容不足以確認可採用程度。 |
| [Phoenix](https://github.com/5-erin/Phoenix) | 有場景編輯、Luau、模型匯入與簡單物理的個人 3D 引擎，並非完整 Roblox 平台替代品。 |
| [Flux](https://github.com/thegalaxydev/flux) | MIT；Roblox 式物件樹與 Luau 編輯流程，但限 2D，沒有 3D 或物理引擎。 |
| [Luau Engine](https://luauengine.org/) | 網站宣稱完整 Studio fork、MIT、跨平台匯出與官方授權；實際原始碼、release、安裝腳本及列出的 AppImage 路徑在複查時皆回傳 404。可用性待證實，詳見[專項查核](luau-engine-availability.md)。 |

Tetrablocks 的搜尋命中主要為 Tetris 專案，未列入 Roblox 替代品。多個 OpenBlox 同名倉庫分別判讀，未合併為同一套產品。

## 3. Five-Pillar Due Diligence

### Polytoria

- Maintenance & Governance：持續提交，最近 30 筆提交涉及 9 個作者；近期有多人 PR 合併。release 2.0.26 發布於 2026-10-28。提交作者數不等同維護者人數或 bus factor。
- Community Health：有實際營運的平台與開發文件；299 stars、161 forks。未驗證 star 成長來源。
- Setup Friction：需要 Godot .NET 與 .NET 10。[安裝前置條件](https://github.com/Polytoria/Docs-v2/blob/main/docs/contributing/software/prerequisites/index.md)列出工具鏈；官方提供[本機 client／server](https://github.com/Polytoria/Docs-v2/blob/main/docs/contributing/software/launching/launching-clients/index.md)與[Creator 啟動流程](https://github.com/Polytoria/Docs-v2/blob/main/docs/contributing/software/launching/launching-creator/index.md)。
- Modularity & Reusability：公開程式含編輯器、物件系統、Luau 與網路同步。[ClientEntry](https://github.com/Polytoria/polytoria-game/blob/main/Polytoria/scripts/client/ClientEntry.cs)有本機 server、client 與 solo 測試分支；[Globals](https://github.com/Polytoria/polytoria-game/blob/main/Polytoria/scripts/shared/Globals.cs)及[認證介面](https://github.com/Polytoria/polytoria-game/blob/main/Polytoria/scripts/client/webapi/PolyAuthAPI.cs)顯示官方平台整合含私有部件。不能據此認定官網、帳號及完整雲端平台可直接自架，完全離線也尚未實測。
- Supply Chain & Licensing：程式為 MPL-2.0；品牌、商標、第三方資產與 native binaries 另計。[專案授權範圍](https://github.com/Polytoria/polytoria-game)、[MPL 散布要求](https://www.mozilla.org/en-US/MPL/2.0/FAQ/)。
- Summary：優先驗證本機創作與遊玩流程，並記錄脫離官方服務時的實際相依。

### GodotLuau

- Maintenance & Governance：最近提交為 2026-07-30，主要由作者維護，維護資源集中。
- Community Health：6 stars、4 forks，尚缺成熟使用案例佐證。
- Setup Friction：[release](https://github.com/Pimpoli/GodotLuau/releases/tag/GodotLuau-v1.16.12-FixesBugsFast)有 Windows／Linux 預編譯套件；macOS 要自行編譯。README 列出新專案建立工具與既有 Godot 專案安裝方式。
- Modularity & Reusability：作者列出 Roblox 式服務、Luau、角色、GUI、binary .rbxl 匯入、本機測試與網路功能。DataStore 為本機 JSON；沒有帳號、認證或 relay，世界協調器限單機。這些是專案自述能力，尚未獨立實跑。
- Supply Chain & Licensing：MIT；專案聲明不連 Roblox 伺服器、不附 Roblox 資產。[功能、安裝與限制](https://github.com/Pimpoli/GodotLuau)。
- Summary：在 Polytoria 平台相依造成阻礙時，作為單人小遊戲的第二個採用驗證候選。

### Rook

- Maintenance & Governance：2026-10-12 建立，近期快速提交主要來自一位作者，尚無正式 release。
- Community Health：27 stars、5 forks，使用與維護歷史仍短。
- Setup Friction：需要 Rust 1.97.1 以上，自行編譯並提供擁有權利的 place。[Getting started](https://github.com/AsyncFinn/rook/blob/main/docs/guide/getting-started.md)。
- Modularity & Reusability：作者主打離線單人執行 Roblox 場景、Luau 與 Instance API。GUI 仍在開發，自架多人伺服器列為後續里程碑。部分玩家控制流程使用本機 Studio 的 CoreScripts；場景能載入不代表遊戲功能完整相容。
- Supply Chain & Licensing：Apache-2.0；不附 Roblox place、模型或客戶端資產，內容來源需另行處理。[狀態與授權](https://github.com/AsyncFinn/rook)。
- Summary：適合驗證既有場景在平台外執行的需求，尚非完整創作、帳號與分發平台。

### Blip，原 Cubzh

- Maintenance & Governance：公開分支最後提交為 2026-03-01，近期抽樣主要來自兩位作者。
- Community Health：287 stars、30 forks，有既有平台與創作內容。
- Setup Friction：README 明示，私有倉庫資源匯入後，公開版建置尚未可用。
- Modularity & Reusability：定位包含跨平台遊戲、創作工具、Luau、client／server 與分發平台，但公開版的可建置狀態構成採用阻礙。
- Supply Chain & Licensing：Apache-2.0。[README 與公開原始碼](https://github.com/bliporg/blip)。
- Summary：保留追蹤；目前不列為第一個可開工底座。

上述候選均未完成完整相依套件與 CVE 稽核；授權標示不等同第三方資產的散布許可。

## 4. Architectural Decision Verdict

- Recommended Path：Option B，先沿用現成平台，透過其腳本與擴充介面製作遊戲內容。
- 目前採用驗證順序：Polytoria → GodotLuau；需要執行既有 Roblox place 時加入 Rook。
- Polytoria 的驗證範圍：本機 Creator、client／server、場景保存、角色操作，以及官方服務與資產下載相依。
- GodotLuau 的驗證範圍：角色、碰撞、GUI、存檔及第二款小遊戲的重用流程。
- Luau Engine 狀態：保留候選，等待可取得的原始碼或安裝檔；目前公開下載鏈路的失敗已在 agent HTTP 請求及使用者端下載回報中出現。
- three.js 或一般 Godot 專案選型：待現成候選的具體阻礙確認後再評估。

開源與沒有購買提示是兩個獨立條件。候選的採用驗證需涵蓋遊戲啟動與遊玩能否脫離商店、購買及官方帳號流程；目前未將所有候選認定為承諾無課金的平台。

## 5. Minimalist MVP Plan

- Core User Story：本機玩家能選擇並遊玩小遊戲，保存結果後再開啟另一款。
- Starter Architecture：沿用候選既有的編輯器、遊戲執行環境與腳本介面。
- 1 User Persona：本機玩家，先以預設／測試身分驗證。
- 1 Core Interface：遊戲畫面與選單。
- 1 Core Data Entity：Progress，欄位為 game_id 與 best_score。
- 1 Complete Loop：開啟範例 → 遊玩 → 保存結果 → 重開讀回。
- Phase 1：先跑原專案範例，記錄實際工具鏈、服務及資產相依。
- Phase 2：放入一款自己的小遊戲，再以第二款確認重用與切換流程。
- Scope Blacklist：採用驗證不新增帳號／權限系統、多租戶、微服務、分散式佇列、快取層、分析後台、進階匯出或完整 CI/CD。

驗收條件為能玩、能保存與讀回、能切換遊戲，且不必經過商店或購買流程。

## 6. Next Actions

- [ ] 對 Polytoria 做本機採用驗證。
- [ ] 記錄官方服務、資產下載與帳號的實際相依。
- [ ] Polytoria 有具體阻礙時，轉測 GodotLuau。
- [ ] 有可取得的 Luau Engine 原始碼或安裝檔時，重新核對其可用性。

本報告完成來源、文件、授權與維護現況查核，候選尚未 build 或執行驗證。主機已有 Godot.app；當時查到的 .NET SDK 為 3.1 與 6.0，Polytoria 要求的 .NET 10 尚未核對完成。

## 附錄 Roblox 遊戲模仿與技術選型

Roblox 官方允許作者開放 experience 作為可複製模板，這類內容能透過 Studio 複製修改；其他相似遊戲也可能是自行重做玩法，僅憑外觀相似無法判定取得了完整原始碼。[官方複製說明](https://en.help.roblox.com/hc/en-us/articles/203313900-How-to-Copy-an-Experience)

玩家端會收到呈現場景所需的 runtime 資料，但 ServerScriptService 不會同步給玩家，因此場景相似並不證明伺服器邏輯、存檔和經濟系統都被複製。[client／server 架構](https://create.roblox.com/docs/projects/client-server)、[ServerScriptService](https://create.roblox.com/docs/reference/engine/classes/ServerScriptService)

three.js 官方定位為 3D 函式庫，遊戲流程、角色控制等需由專案或外部套件組合；物理可接 Rapier 等引擎。[three.js 遊戲說明](https://threejs.org/manual/pages/game.html)、[物理整合](https://threejs.org/manual/pages/physics.html)

Godot 有可重用場景、角色物理與跨平台輸出；Godot 4 的 C# 專案目前不能匯出 Web。這些是現成替代平台採用失敗後的備選資訊，並非先行自製底座的決定。[場景機制](https://docs.godotengine.org/en/stable/getting_started/step_by_step/instancing.html)、[Web 匯出限制](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)
