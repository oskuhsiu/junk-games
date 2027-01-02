# Open-Source Scouting Report: WTFC Metro City 外送與全區派工

> Decision Verdict: Option D（Custom Build）
>
> Estimated MVP Delivery: 約 7 個工作天。假設一名熟悉 WTFC 的開發者，沿用既有低多邊形風格，範圍為可完成的一張外送單、16 區選點及近車試作。尚未實測工時，八區全職業與分站建造另列。
>
> Primary Recommendation: 沿用 WTFC 的 Metro Duty，在 Godot 內自製騎士與工作流程，參考 [Volta 的外送規格](https://github.com/jcllobet/volta/blob/main/docs/DELIVERY.md)。

## 1. Requirement Scope and Boundaries

- Core Business Loop: 玩家騎速克達到實體店面，停車下車取餐，回車裝箱，騎到顧客處交付，記錄完成結果與適用的報酬，再接下一單。
- Target Delivery Type: Mobile / Desktop，既有 Godot 4.7、GDScript、iPad 與桌機，限 Metro City。
- Licensing Constraint: Permissive Open-Source。[WTFC 為 MIT](../LICENSE)。本次採用公開玩法規格，自製模型、制服與圖案，未匯入外部程式、品牌圖像、音樂或地圖。
- 完整設計另含[全市 16 區取送](metro-delivery-concept.md)、[其他任務與專用建物擴至新八區](metro-district-jobs.md)、[三檔密度與玩家附近的 AI](metro-traffic-design.md)。

2027-01-01 查核。搜尋涵蓋 `site:github.com food delivery scooter game Godot`、`site:github.com Godot motorcycle controller`、[GitHub traffic-simulation 主題](https://github.com/topics/traffic-simulation?o=desc&s=stars)及其他引擎的取送任務。GitHub API 核對星數、分支提交、授權檔、發行、貢獻者、近期 PR、議題與公開安全公告。提交日採預設分支最新提交的 UTC 日期。評分代表本案可借用程度。

## 2. Shortlisted Candidates

| Repository | URL | Stars | Last Commit | Tech Stack | License | Risk Level | Rating |
| :--- | :--- | ---: | :--- | :--- | :--- | :--- | :--- |
| Volta | [jcllobet/volta](https://github.com/jcllobet/volta) | 131 | 2027-01-01 · `7cc1da8` | JavaScript、Three.js | [MIT](https://github.com/jcllobet/volta/blob/main/LICENSE)，資料另計 | Warning | 4/5 |
| Godot Road Generator | [TheDuckCow/godot-road-generator](https://github.com/TheDuckCow/godot-road-generator) | 1,328 | 2026-10-13 · `7cbefde` | Godot 4.4+、GDScript | [MIT](https://github.com/TheDuckCow/godot-road-generator/blob/main/LICENSE) | Warning | 2/5 |
| Dangerous Delivery | [zees-games/mg-dangerous-delivery](https://github.com/zees-games/mg-dangerous-delivery) | 2 | 2026-12-31 · `fc30de2` | Godot 4.7、GameSpice | [MIT](https://github.com/zees-games/mg-dangerous-delivery/blob/main/LICENSE) | Warning | 2/5 |
| Moto Player Controller | [ssebs/moto-player-controller-godot](https://github.com/ssebs/moto-player-controller-godot/) | 2 | 2026-01-28 · `a5bd769` | Godot 4 | [AGPL-3.0](https://github.com/ssebs/moto-player-controller-godot/blob/main/LICENSE) | Fail | 1/5 |

## 3. Five-Pillar Due Diligence

### Volta

- Maintenance & Governance: 最新八筆 PR 均已合併，含外部作者。未見 GitHub Release。貢獻榜前三名提交數為 1,427、33、22，主要工作集中一人。
- Community Health: 30 個 fork，近期有人持續提交修改，新開議題可查。
- Setup Friction: Node.js 22.12+，取得倉庫、執行 `npm ci`、`npm run dev`。預設可單人遊玩，城市資料隨倉庫提供。
- Modularity & Reusability: [外送流程](https://github.com/jcllobet/volta/blob/main/docs/DELIVERY.md)分開處理商家、地址、路段、箱子與交接人物。[機車規格](https://github.com/jcllobet/volta/blob/main/docs/MOTORBIKE.md)另有轉彎傾斜、腳架和上下車。原作可選三個地址，取餐由店員走到車旁。WTFC 首版一單一客，改由騎士離車到店門。
- Supply Chain & Licensing: 自有程式 MIT，地圖、模型等另有條款。不引入網頁執行環境、城市資料或素材。公開公告查無項目，未掃描 npm 相依套件。
- Summary: 最值得借用的是「先找到面向街道的店門，再決定同側車格，派單前驗完所有路段」。任務互動最接近，直接移植仍需替換渲染、輸入和物理。

### Godot Road Generator

- Maintenance & Governance: main 為發行分支，0.9.5 發行於 2026-10-13。dev 最近提交為 2026-12-06 的 `9f61f56`。近期八筆 PR 有三筆已合併，貢獻榜前三名為 809、110、40 次。
- Community Health: 85 個 fork，至少十名列名貢獻者，近期有外部 PR 和未結議題。
- Setup Friction: 下載相容版本、複製外掛及示範目錄、開啟示範場景。作者列出 Godot 4.4+，未在本案 iPad 上試跑。
- Modularity & Reusability: 外掛負責道路幾何與沿車道行駛。WTFC 的街道、彎道、紅綠燈和導航已有共同路網。替換道路會連帶改變既有工作地點，仍缺取送、騎士和交接。
- Supply Chain & Licensing: MIT。公開公告查無項目，未稽核示範素材與所有依賴。
- Summary: 可參考把車道跟隨和道路建模分開的方式。四條新增車流路徑已能沿 WTFC 道路試排。

### Dangerous Delivery

- Maintenance & Governance: v0.1.24 於 2026-12-21 發行，API 列出一名貢獻者，未見 PR。
- Community Health: 0 個 fork，未見議題往來，缺少其他團隊整合的證據。
- Setup Friction: 安裝 Godot 4.7、解壓發行版 bundle、匯入遊戲。發行附件含外掛。純原始碼路徑另需 GameSpice 元件。
- Modularity & Reusability: 山路貨車運輸有區域事件、貨損與報酬。車輛已裝好貨，缺少城市店面取餐與騎士下車，遊戲還依賴多個平台外掛。
- Supply Chain & Licensing: 專案 MIT，作者將列出的 Kenney 和 Poly Haven 美術標為 CC0。公開公告查無項目，未逐一核查打包外掛與外部路線。
- Summary: 可借用「只有實際經歷的事件才影響成果」，例如送湯時重撞才失去平穩評價。

### Moto Player Controller

- Maintenance & Governance: v1.0 於 2026-01-28 發布，作者已說明後續工作移往其他專案。僅見作者自己的合併 PR。
- Community Health: 一名列名貢獻者、0 個 fork，未見議題往來。
- Setup Friction: 已有 Linux、Windows 和 Web 附件。README 提供 Godot 4 專案入口，未確認 iPad 建置。
- Modularity & Reusability: 作者列出煞車、轉向、傾角與控制器動作。沒有城市派工、取餐或分站。只讀公開說明與授權。
- Supply Chain & Licensing: AGPL-3.0 第 11 條有專利條款。公開公告查無項目，未做依賴掃描。本案不複製、不衍生其程式或資產。
- Summary: 維護已移轉，機車動作已有更接近需求的 Volta 設計說明。

三份 MIT 原文要求保留版權與許可聲明，均未列明專利授權條款。四個專案未啟用 GitHub Discussions。靜態快照無法證明星數成長、獨立維護者人數或完整 CVE 狀態。公開安全公告為空也不能證明相依套件無漏洞。本輪未安裝或執行候選專案。

## 4. Architectural Decision Verdict

- Recommended Path: **Option D（Custom Build）**。
- Key Justification: 候選中最匹配的取送設計在另一套引擎。Godot 候選各自只涵蓋部分操作。沒有專案能在保留 WTFC 車庫、派工、路網、事故和存檔的條件下直接接管大部分循環。採用 Volta 的同側找店與派單前驗路設計，使用 WTFC 原有的工作、角色和場景系統實作。

整合時先檢查三個現有假設。

1. [ArcadeCar](../scripts/arcade_car.gd#L471) 的輪胎特效會取第 3、4 顆輪子，[轉向](../scripts/arcade_car.gd#L1084)會轉動前兩顆。速克達需明確指定一前一後、只有前輪轉向，後輪負責輪胎效果。低速保持穩定，傾角作用在車身與騎士。
2. [現成人物](../scripts/metro_city_actors.gd#L1410)已有手腳關節，[乘客步行](../scripts/metro_city_guidance.gd#L304)可提供短程步態。補上坐姿、落腳、扶把、提袋和箱蓋動作。下車後騎士留在世界座標，回座後重新跟隨車體。
3. [車流建立](../scripts/metro_city_actors.gd#L957)目前依整條線一次生成。改由附近路段要求出車，保留原有號誌、事故和拖吊邏輯。詳細取捨見[三檔車流的五組一手資料](metro-traffic-design.md)。

## 5. Minimalist MVP Plan (1-1-1-1 Rule)

- Core User Story: 一名單機玩家能用原駕駛畫面完成外送，從騎士和餐袋的動作確認餐點已上車及交付。
- Starter Architecture: 一個 Metro Duty，沿用 [FleetDuty](../scripts/fleet_duty.gd)、[工作目的地](../scripts/metro_city.gd#L457)、[派單及結算](../scripts/game.gd#L2794)。車格與門口由現有城市資料取得。只保留一張進行中訂單，已完成收入沿用本機錢包。
- Minimal Schema Draft:

  ```text
  Entity: DeliveryOrder
  - id: int
  - pickup_site_id: StringName
  - dropoff_site_id: StringName
  - phase: TO_SHOP | COLLECTING | TO_CUSTOMER | HANDING_OVER | COMPLETE
  ```

- Milestones:
  - Phase 1: 在 ROASTERY 到 Harborfront 跑完停車、離座、提袋、裝箱、送達、入帳和下一單。驗證暫停與連按只結算一次。
  - Phase 2: 接入單一工作鍵、同側停靠、16 區派單與三檔近車試作。確認外送限定 Metro City，舊車和原地圖仍能使用。
- Scope Blacklist:
  - [ ] 不新增登入、帳號或多人服務。
  - [ ] 不拆分微服務、不外接導航或派單後端。
  - [ ] 不新增匯出、主題、儀表板或獨立操作介面。

## 6. Next Actions

- [ ] Action 1: 用兩輪車和騎士完成首單，確認車輛站穩、攝影機看得見交接、餐袋不重複、近車不穿越工作格。
- [ ] Action 2: 依[八區場址表](metro-district-jobs.md)先驗空間最緊的 North Heights 與 Foundry Row，逐區接入全部工作、救援、挑戰及公車計程車。完成實車與 iPad 三檔負載檢查。
