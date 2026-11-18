# Open-Source Scouting Report: iPad 體感賽車

> Decision Verdict: Option D — Custom Build，重用現有漂移控制與賽車素材。
> Estimated MVP Delivery: 約 7–12 個工作天，僅指單車、單一封閉賽道的手感驗證版；為規劃估算，尚未實測開發工時。
> Primary Recommendation: 以 Godot 4／GDScript 建立獨立遊戲，先驗證 DriftCarG4 的駕駛手感，搭配 Kenney 的車模與模組賽道。

## 1. Requirement Scope and Boundaries

- Core Business Loop: 玩家轉動 iPad 並操作油門／剎車 → 車輛加減速、轉彎與甩尾 → 通過檢查點完成一圈 → 保存並顯示最佳圈速 → 再跑一圈。
- Target Delivery Type: Mobile，iPad 原生 App；桌面僅作開發操作入口。
- Licensing Constraint: 專案 100% 開源，以自用與測試為主，沒有發行目標。不限制 MIT；GPL、AGPL、LGPL、MPL 等均納入比較。程式與素材分別保留各自適用的授權。
- Technical Constraints: Godot 是使用者指定的引擎；第一張地圖為封閉賽道。畫面以地球重力方向連續補償旋轉，右手油門、左手剎車。新遊戲不沿用 good-driver 的賽道與玩法。
- 完整需求與事件回饋記錄於[遊戲構想](racing-game-concept.md)，包含多視角、多車款、車色與簡易外型、多地圖、路障、電腦對手及可關閉的道具模式。

查核日期：2026-11-17。GitHub Stars 與預設分支提交為本輪 API 快照；提交日期採 committer 的 UTC 日期，不以 `pushed_at` 代替。功能描述是作者文件或靜態來源觀察，尚未作遊玩驗證。

現行 0.1 原型的使用與建置說明位於[README](../README.md)；本報告保留來源研究當時的查核範圍。

搜尋包含兩輪公開查詢：`site:github.com Godot 4 racing game mobile car controller`、`site:github.com Godot racing car controller mobile`，以及 `awesome-godot`／GitHub racing topic；另以 Godot racing、arcade driving、vehicle simulator、GPL／AGPL／CC0 等條件補查。

## 2. Shortlisted Candidates

評分表示對這次原型的用途適配，不是遊戲品質或已通過 iPad 驗證的分數。所有候選的 iPad 體感、雙觸控與地球重力對齊均未獲本輪實機證實。

| Repository | URL | Stars | Last Commit | Tech Stack | License | Risk Level | Rating |
| :--- | :--- | ---: | :--- | :--- | :--- | :--- | :--- |
| DriftCarG4 | [GitHub](https://github.com/tomaga-dev/DriftCarG4) | 2 | [2026-11-16](https://github.com/tomaga-dev/DriftCarG4/commit/e90c910d264db3b80dca41095a3661cccb04082e) | Godot 4.6 測試版本／GDScript | CC0；README 另列 Google 字型，具體字型授權待核對 | Warning：小型漂移示範，尚未驗證 iPad | 4/5，駕駛手感起點 |
| Starter Kit Racing | [GitHub](https://github.com/KenneyNL/Starter-Kit-Racing) | 458 | [2026-08-21](https://github.com/KenneyNL/Starter-Kit-Racing/commit/2f2e5f2646dda89cb21d4e8539bab60c6e955dc8) | Godot 4.6／GDScript／Jolt | 程式 MIT，內附模型與音效 CC0 | Warning：簡化車控與桌面預設設定 | 4/5，素材與賽道起點 |
| StintegyEVO | [GitHub](https://github.com/MoYuSOwO/stintegy-evo) | 12 | [2026-11-10](https://github.com/MoYuSOwO/stintegy-evo/commit/395ed23e8b2e9df762b24d17834eee3bcc0c2503) | Godot 4.7 .NET／C#／.NET 8 | AGPL-3.0；第三方賽道資料另有 LGPL-3.0／MIT | Warning：模擬核心，需外接駕駛控制與 iPad 整合 | 2/5，本輪用途 |
| Dangerous Delivery | [GitHub](https://github.com/zees-games/mg-dangerous-delivery) | 2 | [2026-11-17](https://github.com/zees-games/mg-dangerous-delivery/commit/efcca007a1bfb7135bf277fb30f2f8fcf7ce386b) | Godot 4.7／GDScript／Gamespice addons | 程式 MIT，列明的 Kenney／Poly Haven 素材 CC0；部分外部路線沒有來源授權聲明 | Warning：多倉庫依賴、部分地圖來源待釐清 | 2/5，本輪用途 |

另有兩個功能較多但尚不適合直接取用的來源：

- [AgentiLoop/GoKart](https://github.com/AgentiLoop/GoKart)：3 stars，[2026-11-05 提交](https://github.com/AgentiLoop/GoKart/commit/a58599c394a36c3cb9e5e7171845086ee64b07c5)。作者列 Godot 4.4+、四條封閉賽道、AI、漂移、道具與計時模式，但本輪未找到專案 LICENSE。這與採用 GPL 是不同情況；可讀取程式不等於已取得修改後公開散布的授權。
- [amarcuss/racing-game／Velocity](https://github.com/amarcuss/racing-game)：2 stars，[2026-03-22 提交](https://github.com/amarcuss/racing-game/commit/bdaa963e70d8c52073bb519c11225bf31a1d359e)。作者列 42 車、14 賽道與 AI；未找到 LICENSE，且 README 的 Godot 4.6.1 與專案宣告的 4.4 不一致。

## 3. Five-Pillar Due Diligence

### DriftCarG4

- Maintenance & Governance: 預設分支近期有提交。未取得可證明多名持續維護者的資料，不將近期更新直接視為長期維護保證。
- Community Health: 2 stars、0 forks、1 subscriber，為小型來源；單次快照無法確認成長或外部使用者規模。
- Setup Friction: README 提供 Godot 匯入 `Drift Car/project.godot` 後執行的流程，明示以 4.6 測試。未在本機執行。
- Modularity & Reusability: 明示街機漂移模型，以數個 PID 控制器管理角速度、漂移角與側向速度；鬆油後再補油可入甩尾，反打可恢復。已有第一／第三人稱及追隨車頭或行進方向的相機設定；設定入口目前在編輯器。未明示完整圈賽、AI、道具、觸控或重力補償。
- Supply Chain & Licensing: 根目錄 LICENSE 與 README 均標 CC0。README 另列 Google 字型，未確認具體字型及其檔案授權；取用原包前仍需處理這個項目。本輪未執行依賴或漏洞掃描。[README](https://github.com/tomaga-dev/DriftCarG4/blob/main/README.md)、[LICENSE](https://github.com/tomaga-dev/DriftCarG4/blob/main/LICENSE)
- Summary: 可作甩尾與視角的直接試玩起點；尚不是具備本案所有輸入與賽事流程的成品。

### Starter Kit Racing

- Maintenance & Governance: 最近提交為 2026-08-21，在近一年範圍內；未取得多維護者及接手能力的證據。
- Community Health: 458 stars、94 forks、7 subscribers；有可見使用規模，但未由快照推論社群活躍趨勢。
- Setup Friction: 可透過 Godot 匯入後執行。原始 `project.godot` 採 Forward Plus、Jolt 與較高畫質設定，不能當成已為 iPad 調整的組態。
- Modularity & Reusability: README 明示 GridMap 賽道、車模替換、煙霧及音效。主代理實讀 `vehicle.gd`，車輛由球體 RigidBody3D 配合地面射線與外觀模型構成；相機另在 `view.gd`。胎噪／特效的存在不代表已具備本案要求的可控制漂移。輸入目前為鍵盤及手把 action。
- Supply Chain & Licensing: 程式 MIT；README 將模型、圖片與音效列為 CC0，另明列 CC0 的 skid 音效來源。原始碼與素材授權可分別保留。[README](https://github.com/KenneyNL/Starter-Kit-Racing/blob/main/README.md)、[車控](https://github.com/KenneyNL/Starter-Kit-Racing/blob/main/scripts/vehicle.gd)、[專案設定](https://github.com/KenneyNL/Starter-Kit-Racing/blob/main/project.godot)
- Summary: 可重用車模、聲音、賽道積木與編輯流程；球體車控的駕駛感仍需與漂移示範比較。

### StintegyEVO

- Maintenance & Governance: 近期有提交；README 明示由維護者自行排程開發，不承諾回覆或合併 issues／PR。
- Community Health: 12 stars、0 forks、0 subscribers；尚未取得持續外部協作證據。
- Setup Friction: 需要 .NET 8 與 Godot 4.7 .NET。Godot 主場景在未綁定模擬世界前是靜態預覽；需接入 driver controller 與 simulation。Godot 官方另將 C# 的 iOS 匯出標為實驗性支援。[iOS 匯出文件](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html)
- Modularity & Reusability: 已有輪胎側滑、車輛狀態、能量、磨耗、路面傾角、碰撞與確定性步進，並有 `IDriverController` 介面。README 明示沒有完整 rule-based／learned drivers，提供中心線跟隨器範例；不能把模擬世界當成已有完整電腦賽車手的遊戲。
- Supply Chain & Licensing: 程式與未另註明的第一方公開素材依 AGPL-3.0；第三方賽道資料保留 LGPL-3.0 或 MIT。這些開源授權並未因本案選型而排除；需依實際取用部分保留來源與授權。[README](https://github.com/MoYuSOwO/stintegy-evo/blob/master/README.md)、[內容授權](https://github.com/MoYuSOwO/stintegy-evo/blob/master/CONTENT_LICENSE.md)
- Summary: 適合需要較深入輪胎與賽車模擬的範圍；目前原型仍需另做 iPad 操作、遊戲流程與街機手感。

### Dangerous Delivery

- Maintenance & Governance: 本輪最近提交為 2026-11-17。README 明說實際玩家測試仍少；作者列出的測試套件沒有在本輪執行。
- Community Health: 2 stars、0 forks；未確認多維護者或社群使用趨勢。
- Setup Friction: 需 Godot 4.7 與 Gamespice 多個 addons，作者以 bootstrap 取得相依；`game.sh` 有離線入口。網站登入後端未開源，但文件未把它列為離線模式的必要條件。
- Modularity & Reusability: 有不同卡車、升級、山路、天候、落石、黑冰與 bot 相關入口，主要循環是山路送貨，不是本案的封閉圈賽。沒有已確認的 iPad 體感與重力補償。
- Supply Chain & Licensing: 主程式 MIT；作者列出 Kenney／Poly Haven 等 CC0 美術來源。部分社群路線借用外部地圖形狀，README 明示來源頁沒有授權聲明；整包取用仍有缺口。[README](https://github.com/zees-games/mg-dangerous-delivery/blob/main/README.md)、[LICENSE](https://github.com/zees-games/mg-dangerous-delivery/blob/main/LICENSE)
- Summary: 可研究卡車差異、天候與路障內容；完整平台與山路玩法並非本次原型的最小範圍。

### 3D 素材來源

這裡記錄作者頁明示內容與授權。本輪未下載素材 ZIP，未核對包內 license、模型節點、碰撞形狀或 Godot 匯入結果。

| 來源 | 已確認內容 | 格式 | 授權與本案狀態 |
| :--- | :--- | :--- | :--- |
| [Kenney Racing Kit](https://kenney.nl/assets/racing-kit) | 車輛與賽道相關 3D 素材；作者頁列 110 files，不能當成 110 輛車 | 此下載頁未列各格式；上述 Godot 模板實際含 GLB 車模／賽道 | CC0；原型優先來源 |
| [Kenney City Kit Roads](https://kenney-assets.itch.io/city-kit-roads) | 道路、獨立護欄、高速路、路燈、施工圍籬；作者 itch 頁列 65 個以上模型 | OBJ、FBX、DAE、STL、glTF | CC0；可作道路與路障來源 |
| [Quaternius Cars](https://quaternius.com/packs/cars.html) | 8 個汽車模型 | FBX、OBJ、Blend | 此包頁標 CC0；與全站 QAL 的適用版本尚待包內核對 |
| [Quaternius Public Transport](https://quaternius.com/packs/publictransport) | 12 種車輛，明列救護車、校車與火車等 | FBX、OBJ、Blend | 此包頁標 CC0；同上，保留為條件式來源 |
| [Quaternius Animated Tanks](https://quaternius.com/packs/animatedtanks.html) | 4 個有動畫的戰車模型 | FBX、OBJ、Blend | 此包頁標 CC0；同上，保留為條件式來源 |
| [NVIDIA SimReady Assets](https://huggingface.co/datasets/nvidia/simready-assets) | 2,919 個 3D 資產；包括工業設備、箱子、梯子、家用品等；總檔案量 518 GB | USD／OpenUSD | NVIDIA dataset 標 CC BY 4.0；不是 2,919 輛車，也不是已驗證可直接匯入 Godot 的遊戲模型包 |
| [Construction Kit 的免費 sampler](https://heyheythere.itch.io/low-poly-construction-kit) | 作者明列挖土機、傾卸卡車、地面、街道、圍籬、交通錐、磚棧板與獨輪車 | 完整包列 GLB／FBX／OBJ／Blender；sampler 的實際下載格式待核對 | 作者明示 sampler 為 CC BY 4.0；不得延伸套用到完整付費包 |

Quaternius 的個別舊包頁仍標 CC0，但[全站 QAL v1.0](https://quaternius.com/license.html)更新於 2026-08-28，允許把素材用在作品，限制把素材本身作為素材檔或素材包再散布；文件另述版本更新不回溯已取得素材。這是需要核對實際取得版本的差異，不能把全站一律稱為 CC0。本案需要公開完整專案，尚未確認包內授權前不把 QAL 素材作預設選擇。

工程車的兩個完整包另有再散布限制：[PolyForge Construction Pack](https://polyforge21.itch.io/low-poly-construction-pack)列 21 台車輛／設備及 GLB 等格式；上述 heyheythere 完整包列 12 台機具與 Godot 專案。兩者作者頁都限制原始素材再分發，因此本輪只保留可另行核對的 CC BY sampler，不以購買完整包解決公開原始素材的需求。缺少的工程車可後續找其他可再散布來源或自行製作簡化模型。

補充兩個道路來源：

- [Poly Haven Concrete Road Barrier 02](https://polyhaven.com/a/concrete_road_barrier_02)：CC0 的具體護欄模型，作者 Amal Kumar；提供 Blend／glTF／USD／FBX 等格式。
- [ambientCG Road 015 C](https://ambientcg.com/view?id=Road015C)：CC0 的柏油路面 PBR 材質，提供 JPG／PNG 等貼圖解析度；它是材質，不是可駕駛的道路 mesh。[官方授權](https://docs.ambientcg.com/license/)

NVIDIA 的[SimReady 文件](https://docs.omniverse.nvidia.com/simready/latest/simready-central.html)將資產定位為 OpenUSD 加模擬 metadata 的機器人／工業數位分身內容，並明示各提供者管理自己的資產授權；不能把整個 SimReady 目錄套成同一授權。[Godot 標準 3D 匯入](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html)推薦 glTF／GLB。本案若採用 NVIDIA 資產，先逐個確認授權、轉換材質與模型、簡化碰撞與細節，再作 iPad 匯入及效能驗證，不需先取得整個資料集。

CC BY 4.0 素材可再散布與修改，須保留適當署名、授權連結並標示修改；這項條件與完整開源專案可一併記錄。[Creative Commons 條款摘要](https://creativecommons.org/licenses/by/4.0/)

## 4. Architectural Decision Verdict

- Recommended Path: Option D — 自建獨立 Godot 遊戲主體，重用經確認的控制與素材部分；這是 Custom Build，並非因 GPL 而要求隔離或重寫。
- Key Justification: 本輪沒有候選已證實同時具備 iPad 體感、以地球為準的連續畫面補償、左右雙觸控與本案賽事流程。DriftCarG4 的明示漂移與視角功能較貼近手感驗證；Kenney 提供現成的模型、音效與賽道積木。StintegyEVO 的授權可納入，但其模擬與 C# 整合範圍超出這次駕駛原型。

原型組成提案：

```text
重力資料 ---> 場景方向補償 --------------------> 相機
    |
    +------> 相對握姿轉向 --+
                           |
觸控油門 / 剎車 -----------> 車輛控制 ----------> 車身與行進
                           |
                           +--> 音效 / 位移 / 特效

封閉賽道與檢查點 ----------> 圈速紀錄 ----------> 本機保存 / 顯示
```

相機的畫面補償和方向盤校準分開，且不套用方向盤死區。先在 iPad 驗證方向、角度連續性與雙觸控，再加入完整賽道視覺。材質與畫質以實機為準；[Godot 的 renderer 文件](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)提供 Mobile／Compatibility 的適用範圍，不能沿用桌面 Forward Plus 設定便宣稱效能合格。

回饋以使用者提出的持續甩尾與短促碰撞事件為基礎。Apple 明列 iPad 不支援本體 haptics，因此 iPad 原型以聲音、鏡頭位移、車身動畫、胎痕及特效交付。支援硬體上的震動是另外的整合項目，不能以 API 呼叫紀錄當成 iPad 已震動的證據。[Apple 裝置支援文件](https://developer.apple.com/documentation/corehaptics/preparing-your-app-to-play-haptics)

## 5. Minimalist MVP Plan (1-1-1-1 Rule)

- Core User Story: 作為拿著 iPad 的單人玩家，我可以用平板轉向及左右油門／剎車完成一圈、看到並保存圈速，再次出發比較駕駛表現。
- Starter Architecture: Godot 4／GDScript 的一個獨立原型。先試 DriftCarG4 的車控，使用 Kenney 車輛與賽道素材；僅一位本機玩家、一個主要駕駛介面、一個持久化紀錄實體，以及一個完整跑圈循環。第一／第三人稱是同一介面的相機模式。
- Minimal Schema Draft:

  ```text
  Entity: RunRecord
  - id: track_id
  - best_lap_seconds: float
  - vehicle_id: string
  ```

- Milestones:
  - Phase 1: iPad 原生啟動、重力對齊、方向盤零點、雙觸控油門／剎車，以及單車加減速、甩尾與音畫回饋。
  - Phase 2: 一條封閉賽道、順序檢查點、有效圈判定、圈速保存與顯示；重啟讀取紀錄，完成可重複測試的遊玩循環。
- Scope Blacklist:
  - [ ] 不加入登入、帳號或多人管理。
  - [ ] 不拆微服務，不加入佇列、快取或雲端後端。
  - [ ] 不加入非核心匯出、分析儀表板或完整發布管線。
  - [ ] 原型不同時展開所有車款、地圖、AI 與道具；完整需求保留在後續階段。

完成證據為實際 iPad 上的操控與完整跑圈。重力對齊需讓裝置與真實水平參照共同入鏡；單張截圖或純螢幕錄影不能確認裝置旋轉後相對地球的方向。詳細姿態、碰撞與紀錄驗收見[原型驗收方式](racing-game-concept.md#原型驗收方式)。

## 6. Next Actions

- [ ] 記錄實際測試 iPad 的機型與 iPadOS，固定原型使用的 Godot 版本與 export templates。
- [ ] 原版試玩 DriftCarG4，確認低速、入甩尾、反打及第一人稱的實際感受，再決定取用範圍。
- [ ] 核對取用檔案與素材包的授權，保存來源、版本、作者及修改紀錄；移除或替換未確認的字型／素材。
- [ ] 先完成 iPad 重力補償與雙觸控驗證，再製作第一條封閉測試賽道。
- [x] 專案命名為 What the Fun Car，不另設中文名稱；見[專案名稱](racing-game-concept.md#專案名稱)。

本輪由 Luna 整理公開搜尋、候選 API 快照與素材證據；主代理實讀決策相關的 Kenney、DriftCarG4、StintegyEVO、GoKart、Dangerous Delivery 來源，以及 NVIDIA、Quaternius、Kenney、工程車 sampler 與官方平台文件。Stars、提交及素材頁查核不代表遊戲已可玩、已通過 iPad 匯出或素材已完成匯入。本輪沒有建置、執行或下載外部遊戲與素材包。
