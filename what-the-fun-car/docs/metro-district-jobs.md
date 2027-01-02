# Metro City｜外圍八區的工作、分站與路線

[外送騎士](metro-delivery-concept.md) · [車流](metro-traffic-design.md) · [開源案例](metro-delivery-oss-scouting-report.md)

## 怎樣才算一區已經可以工作

以 [district_at](../scripts/metro_city_roads.gd#L616) 的 16 區為準。保留內城原單，在外圍每區，各種地面工作與兩項車庫挑戰都要有至少一組能在當區完成的配置。需要設施的工作要能駛入、操作、交接和離場。GPS 只有經過該區，或把病人接回舊城總院，都不計入當區完成。跨區單可另行派發。

例如在 **Foundry Row** 發生同一場事故，選警車可護送駕駛到當地分局，選救護車可推擔架進當地急診，選吊車可把事故車卸進當地修車廠。換成外送騎士，則能從街邊店面取餐，交給磚廠輪班工人。三個救援版本各自可玩，不要求玩家同時控制三輛車。

| 新區 | 街區辨識與適合的任務場景 | 外送取餐／交付候選 | 新公車線 |
| --- | --- | ---: | --- |
| West End | Cedar Avenue 住宅街與既有修車廠，路邊拖救、信箱與晚班修燈 | 7／36 | M4 |
| Foundry Row | 磚造廠房、百葉捲門與工人出入口，吊裝、貨棧、消防 | 1／12 | M4 |
| Northgate | 寬幹道與轉運站前廣場，接駁、行李列車、清雪 | 8／30 | M5 |
| North Heights | 高架坡道兩端的平地分站，觀景活動、送餐與救援 | 2／3 | M5 |
| East Shore | 沿岸街廓，展品裝卸、轉播與市政工程 | 7／30 | M6 |
| Quayside | 貨櫃場外緣，門式起重機旁的短駁、堆高與碼頭急救 | 3／13 | M6 |
| Southbank | 南岸大道與市集，垃圾收運、清掃、澆置和燈門 | 7／31 | M7 |
| South Gardens | 花園彎道旁的平地入口，種植、活動轉播與園區送餐 | 7／14 | M7 |

場景是當地特色，各區仍提供完整工作種類。現有[高架捷運](../scripts/metro_city_rail.gd#L14)是獨立列車服務。外圍轉運站以公車與行李接駁銜接，維持既有五站鐵路。其他地圖的工作和競速路線不變。

## 六類設施

每區都有以下六種功能。West End 保留現有修車廠，共需 **47 處新設施**。固定建物、入口、車格和碰撞屬於城市。火焰、病人、故障車、餐袋和待收貨物只在該單出現。分站外觀沿用區內材質與屋頂形式，用一致的警徽、十字、工具和貨台辨認服務。

| 設施 | 試排地塊寬 × 深 | 必須能使用的部分 |
| --- | ---: | --- |
| 警察分局 | 40 × 40 m | 警徽、入口、11 × 17 m 前庭、警員與被護送者的步行通道 |
| 急診分院 | 32 × 30 m | 有頂急診入口、救護車位、後門到院門的無障礙擔架路徑 |
| 修車廠 | 24 × 36 m | 有實體屋頂和牆面，保留原 16 × 22 m 格、7 m 淨高、進退及吊放空間 |
| 客運轉運站 | 48 × 38 m | 站房、行李領取口、側邊設備基座與回收台。兩個取行李點分布在附近街廓 |
| 貨運倉庫 | 44 × 40 m | 卸貨平台、可操作的貨架、棧板、叉車回復與交接格、通向街道的出入口 |
| 垃圾轉運站 | 18 × 22 m | 帶遮棚的卸料間、料斗與進出通道，可卸半車或滿車 |

消防補水栓、路燈、郵筒、收集桶、工地、花床與活動場地另按街廓配置。外送只能從有餐飲店面的建物取餐。分局、廠房和急診可有人收餐，不能只因為有建物就把它當餐廳。

## 各種任務如何落地

涵蓋 [18 種自動派工車輛與兩類挑戰](../scripts/game.gd#L94)、[吊車分支及事故選單](../scripts/game.gd#L642)，另含公車和計程車。每列都是八個新區各自要有的交付條件。

| 工作 | 當區的一張完整工單 |
| --- | --- |
| 警車護送、警車事故救援 | 兩種現場共用可停靠空間。部署警員，護送證人或事故駕駛到指定分局前庭。違規扣點送警局也使用同一套分局入口與鏡頭 |
| 救護車轉送、救護車事故救援 | 帳篷接病患或從事故點接傷者，擔架裝車後送進分院。路線文字隨實際地點改變，舊城捷徑只用於原單 |
| 平板拖車、吊車拖救、吊車事故救援 | 路邊故障車可絞上平板或吊起。事故版保留障礙與封鎖。到派定修車廠時車尾能進場、載物可放下，玩家亦可在此修車 |
| 消防車 | 鄰街兩處火點與中途補水栓。A 點救貨箱，B 點分左右推車，收泵後可重停與交班 |
| 垃圾車 | 三處收集桶和一座垃圾轉運站，兩桶滿載、提前卸料、繼續收取及最後清空都可完成 |
| 箱型貨車 | 倉庫裝貨，區內另設可進出的 1–3 個收貨平台，可依任意順序交貨。至少保留一組同區單，也能接跨區單 |
| 堆高機 | 倉庫有兩個棧板位、兩座高低貨架和交班格。可放錯、重新叉起、退叉再交班 |
| 吊車設備吊裝 | 轉運站側設支腿格、舊機組、備品與回收基座，吊臂可達且不掃過旅客。保留指定工作和自由駕駛輪替兩種入口 |
| 行李牽引車 | 依序掛金車、藍車，在當區轉運站領取口卸車。路口與站前要能拖兩節車通過 |
| 郵車 | 三個可投遞郵筒。沿用兩個當區計程車地點作為街道參考，第三個放在轉運站側門。投信動線避開候車人群，可換目標 |
| 挖土機 | 兩處溝槽各有可朝向的停車格與左、右料斗，挖、轉、倒、收臂到交班都在當地 |
| 清掃車 | 兩段右側路緣、過街行人和停刷等待點，留回頭補掃動線 |
| 高空作業車 | 每區兩盞實際可修路燈。夜間停靠、升籃、修復、收回後，街景中同一盞燈恢復亮起 |
| 混凝土車 | 兩個澆置模與推車空間，分別保留 55% 和 65% 目標。排隊車不能穿過模具 |
| 壓路機、鏟雪車 | 分別布置彩虹施工帶與積雪接駁道。壓路保留 35 km/h 白線條件，清雪後接駁車能實際通過 |
| 農用曳引機 | 每區兩條有進出口的種植帶，抬鑽換色。South Gardens 使用可開入的平地，避開高起的層台 |
| 轉播車 | 兩個有可辨識場景的會場，例如工廠門口和站前廣場。兩次對星、鎖訊及錄製皆能完成 |
| 氣球炮車、燈門挑戰 | 每區三組氣球與一條 3–6 門路線。保留跑車速度、火車頭鳴笛與飛機滑行的各自條件。飛機須驗翼展淨空，並使用當區滑行路線。兩項挑戰維持車庫手動啟動 |

### 公車與計程車

保留 M1–M3 和原有 8 站。每個新區有一座可上下客的右側站，含站牌、候車亭、車格、排隊區與目的地縮寫。新增四條環線，各與內城共用一站。以現有 [compute_bus_route](../scripts/metro_city_roads.gd#L237) 驗證出發方向、下一站靠右抵達及末站返回首站。

| 新線 | 行經站點，末站回到首站 | 路網試算單圈 |
| --- | --- | ---: |
| M4 | Civic Circle → West End → Foundry Row → Civic Circle | 2.55 km |
| M5 | Central Terminal → Northgate → North Heights → Central Terminal | 3.19 km |
| M6 | Arts Museum → East Shore → Quayside → Arts Museum | 3.38 km |
| M7 | Harbor Pier → Southbank → South Gardens → Harbor Pier | 4.37 km |

計程車由 16 個地點擴至 32 個，每新區兩個能招手也能下車的點。保留同時五組不同區的候客，補客時讓外圍區也會輪到。仍按路程分短程、跨區和 VIP。長程計時要依實際路程與等紅燈規則校準，不能讓最遠的正常駕駛注定遲到。

## 城市和任務各自管理什麼

- [城市配置](../scripts/metro_city_layout.gd#L46)管理固定場址。每個場址有穩定識別、用途、道路、沿路距離、側別、占地和朝向。工作格、門、設備與鏡頭用場址的局部座標。先保留建物與車道入口，再放一般店面、停車、樹、燈柱和站牌。原有建物的招牌不要因前一棟被換掉而整排改名。
- [任務派發](../scripts/game.gd#L625)分開選工作區和玩法變體。分區輪替不放回，原有水量、吊裝順序、貨架樓層等照原規則抽取。車庫直入先選定同一張工單，再決定出生位置。續單從目前車位出發，不傳送回內城。修車、暫停和取消修車導航後，保留原單與分站。
- 警車與[違規護送](../scripts/metro_station_escort.gd#L96)取得同一座分局的門、停靠位與觀察位置。[急救交接](../scripts/metro_ambulance_duty.gd#L71)對準當地院門。[修車判定和路線](../scripts/metro_city.gd#L178)、平板拖車、吊車及[自動救援](../scripts/game.gd#L1546)共用同一座修車廠的朝向與可用範圍，不能只平移舊車格。
- 固定任務綁定指定分站。臨時求援則按可通行路程選最近可收車的站。警局、急診、維修、貨運與垃圾分開驗收，停進另一個同類建物不會誤結單。單次派工的臨時人物、火場與設備在換單時清除。

## 場址試排與驗證邊界

2027-01-01 使用 WTFC 版本 c3f2ee9、Godot 4.7 headless 在記憶體試排。下表是設計座標，未寫入遊戲地圖。道路代號沿用 [MetroCityRoads](../scripts/metro_city_roads.gd#L931)。數值是從道路起點沿線量出的公尺數，左右以起點朝終點方向判定。例如「76 右」表示從起點沿路走 76 m，取右側路緣。

<details>
<summary>47 個新設施與 1 個既有修車廠</summary>

| 區域 | 分局 | 急診 | 修車廠 |
| --- | --- | --- | --- |
| West End | `west_market_outer__west_south_outer` 76 左 | `west_market_inner__ring_w_old` 104 左 | 沿用 West End Repair |
| East Shore | `east_north_outer__quay_north` 76 左 | `ring_e_arts__east_shore_inner` 96 右 | `east_north_inner__east_mid_inner` 100 左 |
| Northgate | `north_park_outer__north_park_inner` 108 左 | `north_park_outer__north_park_inner` 108 右 | `north_park_inner__ring_n_park` 104 左 |
| Southbank | `south_west_outer__south_market_outer` 96 右 | `south_market_outer__south_financial_outer` 92 左 | `south_financial_outer__south_marina_outer` 60 左 |
| North Heights | `heights_east__north_arts_outer` 24 左 | `heights_west__heights_east` 556 左 | `heights_east__north_arts_outer` 68 左 |
| Foundry Row | `west_park_outer__foundry_north` 124 右 | `foundry_south__west_south_outer` 64 右 | `west_civic_outer__foundry_center` 168 右 |
| Quayside | `east_north_outer__quay_north` 180 左 | `quay_north__quay_south` 288 左 | `quay_south__east_shore_outer` 28 右 |
| South Gardens | `south_west_outer__gardens_west` 176 右 | `south_marina_outer__gardens_east` 120 右 | `gardens_west__gardens_east` 400 左 |

| 區域 | 客運站 | 貨運倉庫 | 垃圾轉運站 |
| --- | --- | --- | --- |
| West End | `west_market_outer__west_south_outer` 76 右 | `west_park_outer__west_civic_outer` 96 左 | `west_market_inner__ring_w_old` 104 右 |
| East Shore | `east_north_outer__east_mid_outer` 104 左 | `east_north_outer__east_mid_outer` 112 右 | `east_shore_inner__east_shore_outer` 108 左 |
| Northgate | `north_terminal_outer__north_arts_outer` 160 右 | `north_park_outer__north_terminal_outer` 128 右 | `north_park_inner__ring_n_park` 104 右 |
| Southbank | `south_financial_outer__south_marina_outer` 60 右 | `south_west_outer__south_market_outer` 96 左 | `south_financial_inner__south_marina_inner` 60 左 |
| North Heights | `north_park_outer__heights_west` 128 左 | `north_park_outer__heights_west` 180 左 | `heights_west__heights_east` 552 右 |
| Foundry Row | `foundry_north__foundry_center` 92 左 | `west_park_outer__foundry_north` 124 左 | `west_civic_outer__foundry_center` 116 左 |
| Quayside | `east_north_outer__quay_north` 128 左 | `east_north_outer__quay_north` 124 右 | `east_north_outer__quay_north` 160 右 |
| South Gardens | `south_west_outer__gardens_west` 128 右 | `south_marina_outer__gardens_east` 160 右 | `south_west_outer__gardens_west` 112 左 |

</details>

<details>
<summary>8 個公車站與 16 個計程車點</summary>

| 區域 | 公車站 | 計程車 A | 計程車 B |
| --- | --- | --- | --- |
| West End | `west_market_inner__west_south_inner` 76 左 | `west_park_inner__ring_w_park` 104 右 | `west_south_inner__ring_w_s` 104 左 |
| East Shore | `ring_e_arts__east_shore_inner` 120 左 | `east_mid_inner__east_mid_outer` 108 右 | `east_north_inner__east_north_outer` 116 左 |
| Northgate | `north_terminal_outer__north_arts_outer` 160 左 | `north_terminal_inner__north_arts_inner` 160 左 | `north_park_outer__north_terminal_outer` 128 左 |
| Southbank | `south_market_outer__south_financial_outer` 92 右 | `south_market_inner__south_financial_inner` 92 右 | `south_west_outer__south_west_inner` 112 左 |
| North Heights | `north_park_outer__heights_west` 112 右 | `heights_east__north_arts_outer` 84 右 | `north_park_outer__heights_west` 152 左 |
| Foundry Row | `foundry_center__foundry_south` 164 左 | `foundry_south__west_south_outer` 88 左 | `foundry_center__foundry_south` 160 右 |
| Quayside | `quay_north__quay_south` 164 右 | `quay_north__quay_south` 192 左 | `quay_south__east_shore_outer` 84 左 |
| South Gardens | `south_marina_outer__gardens_east` 112 左 | `gardens_west__gardens_east` 240 左 | `south_west_outer__gardens_west` 136 左 |

</details>

| 實際執行的檢查 | 結果 |
| --- | --- |
| 沿路以 4 m 間隔找候選地，從人行道外退 3 m，以朝向後的地塊與外擴 1 m 的角點檢查道路、海岸、區界、地標保留區、餐飲店和其餘候選設施 | 47 處都有從出生點到路側的路線。North Heights 要重新配置 4 棟普通建築和 1 格停車，Foundry Row 涉及 3 棟普通建築。其餘候選未碰到現有普通建築 |
| 公車按前一站方向逐段計算，每隔最多 1 m 採樣。計程車檢查新舊地點所有不同起終點 | 公車 12／12 段可達且中心線在路面內。計程車 992／992 組有有效路線，路程大於 1 m |
| 全城排除背景後共 356 棟。以咖啡、拉麵、烘焙、披薩、熟食等餐飲招牌初選 78 棟。檢查正面、雙向道路寬至少 14 m、交接距離最多 10 m、同區同側、避開路口、保留區、停車與施工 | 初選有 70 家可取餐、312 個可交付點。再排除設施占地涉及的原樓與新增入口、站點附近的位置，留下 **70 家、306 點** |
| 用公車的有向路由作保守試算。從原出生點到 70 家店，從每家店到其餘 305 點。檢查路線、末段朝向、路程至少 120 m、直線至少 60 m | 70 家皆可從出生點抵達。21,350 組中 4 組未取得有效路線或足夠路徑點，172 組過短，餘 **21,174 組**。16 × 16 區對全涵蓋，包括同區單，306 點皆可收餐 |

目前只證實候選座標與路網。實際生成分站後須重新檢查門口、路燈、站牌、轉彎掃過範圍、坡度、拖車尾端、吊臂及行人碰撞。餐飲候選最少的區僅一家，須保住現有店面或安排有建物的替代店。

## 完成條件

1. 每個新區逐一跑完上表各工作與分支。每種救援用同一場事故分別驗警車、吊車、救護車。人車進正確的門、工作完成、只結算一次、原地續單。倒車、重試和修車後仍可完成。
2. 跑完 M4–M7 含回程，實際載客並下客。每新區至少做一次當地叫車、當地下車和跨區行程。舊三線、舊地點和原工作變體仍可用。
3. 外送跑一輪 16 區，逐區檢查真實取餐建築、同側停車、可見騎士和唯一餐袋。錯側、未停穩、未裝箱和重按工作鍵都不能跳關。
4. 三檔分別驗證在區內有車、車格能進出、事件不封死唯一通路，並按[近距離 AI 驗收](metro-traffic-design.md)確認休眠、重返和事故保留。
