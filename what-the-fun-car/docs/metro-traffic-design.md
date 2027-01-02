# Metro City｜低、中、高車流與近距離 AI

[外送玩法](metro-delivery-concept.md) · [八區派工與場址](metro-district-jobs.md)

**玩家調整的是路上遇到車的頻率。** 低檔在原內城維持現況，外圍八區也有車。城市擴大後，全市可以有更多車，只有玩家附近的車需要實體、碰撞與駕駛 AI。

## 玩家設定

在「設定 → 操控」的 Metro City 規則旁放一列「車流　低　中　高」。沿用 [DrivingPreferences](../scripts/driving_preferences.gd) 的套用、取消、預設值與本機記錄。一般駕駛和外送共用這一列。尚未選過時，一般駕駛及原有任務預設低，外送預設中。玩家主動選擇並套用後，全市各種地面駕駛都遵守該選擇。修改其他設定不視為手動選車流。還原預設後恢復上述初始行為。

下次進城或 Restart 生效，交餐、接下一單、暫停或恢復不重建車群。變更畫質、開關交通規則、進入活動現場都不改車流。其他地圖維持原狀。

| 檔位 | 原內城 9 線 | 新區 4 線 | 全市等效車數 | 每公里路線約有幾輛車 |
| --- | ---: | ---: | ---: | ---: |
| 低 | 42 | 35 | **77** | 4.8 |
| 中 | 63 | 53 | **116** | 7.2 |
| 高 | 84 | 70 | **154** | 9.6 |

全市等效車數用來換算**出車間距**。以一條 1 km 的循環路線配置 5 輛為例，空車道上的目標間距是 200 m。在 12 m/s 下，站在路邊約每 17 秒看見一輛。號誌與排隊會改變實際間距。同一輛車不必繞完整座城市。路邊靜止車、事故車、任務車及玩家車輛不占此配額。

### 低檔如何延續現況

實讀 [traffic_loops](../scripts/metro_city_layout.gd#L303) 的 9 條閉合路線，包含名叫 outer_ring 的那條，全部落在內城 8 區。路線中心軌跡合計約 8.75 km，42 ÷ 8.75 = 4.8 輛／km。新線約 7.28 km，按相同疏密換算約 35 輛。里程是車流路線長度，共用路段分線計算。中、高取約 1.5 倍、2 倍，逐線取整。三檔保持相同速限、號誌、車種和跟車規則。

| 內城路線，依現有排列 | 低 | 中 | 高 |
| --- | ---: | ---: | ---: |
| financial、financial_return、civic | 2／3／4 | 3／5／6 | 4／6／8 |
| harbor、uptown、arts_express | 7／4／5 | 10／6／8 | 14／8／10 |
| liberty、outer_ring、old_town | 5／9／3 | 7／14／4 | 10／18／6 |

| 新增迴圈 | 經過區域 | 長度 | 低／中／高 |
| --- | --- | ---: | ---: |
| 北 | Northgate、North Heights | 1,953 m | 9／14／18 |
| 東 | East Shore、Quayside | 1,551 m | 8／12／16 |
| 南 | Southbank、South Gardens | 1,850 m | 9／14／18 |
| 西 | West End、Foundry Row | 1,921 m | 9／13／18 |

以下按 [道路節點](../scripts/metro_city_roads.gd#L73) 順序回到各列首點。只新增車流路徑，街道已存在。

    北  north_park_outer → heights_west → heights_east → north_arts_outer
        → north_arts_inner → north_terminal_inner → north_park_inner
    東  east_north_outer → quay_north → quay_south → east_shore_outer
        → east_shore_inner → east_mid_inner → east_north_inner
    南  south_west_outer → gardens_west → gardens_east → south_marina_outer
        → south_marina_inner → south_financial_inner → south_market_inner → south_west_inner
    西  west_park_outer → foundry_north → foundry_center → foundry_south
        → west_south_outer → west_south_inner → west_market_inner → west_civic_inner → west_park_inner

以現有車道偏移與彎道算法試排，每隔最多 1 m 檢查路面，四線中心軌跡都在柏油範圍內，最小餘裕約 2.49 m。此處未計車身掃過的範圍。北線最高 12 m，[現行車輛放置](../scripts/metro_city_actors.gd#L1186) 固定 y = 0。北線需用 [ground_height](../scripts/metro_city_roads.gd#L605) 取得前後輪高度及坡度，並以相對高度處理避讓。上坡車、碰撞體、煞車燈與事故位置要在同一層。

## 常見做法與採用範圍

| 一手資料 | 文件明確說的做法 | 在 WTFC 的用途 |
| --- | --- | --- |
| [BeamNG.drive 交通](https://documentation.beamng.com/tutorials/ai/quick_start/) | 在玩家周圍生成、重新生成車輛，可輪用車池，會增加記憶體和載入成本 | 在附近補車。車池隨實際需求成長，避免一次建出全市車輛 |
| [CARLA 大型地圖](https://carla.readthedocs.io/en/latest/large_map_overview/) 與 [Traffic Manager](https://carla.readthedocs.io/en/latest/adv_traffic_manager/) | 遠方角色可休眠。重生有距離上下限，位置會碰撞時稍後重試。混合物理另可讓遠車簡化移動 | 一般遠車可以沒有實體。車格不足跳過一次出車，事故保留原車 |
| [Unreal Mass Gameplay](https://dev.epicgames.com/documentation/unreal-engine/overview-of-mass-gameplay-in-unreal-engine?application_version=5.9) | 外觀呈現與模擬更新可分開控制，支援回收物件和不同更新頻率 | 判斷玩家能看見什麼和哪些車需要決策，分成兩件事 |
| [Unity 6 CullingGroup](https://docs.unity3d.com/6000.0/Documentation/Manual/CullingGroupAPI.html) | 可按距離分級，查找鏡頭看不到的生成點 | 計入車身大小，視野內不憑空出車。轉頭不會讓身後車輛停駛 |
| [Godot 4.7 可視範圍](https://docs.godotengine.org/en/4.7/tutorials/3d/visibility_ranges.html) 與 [VisibleOnScreenEnabler3D](https://docs.godotengine.org/en/4.7/classes/class_visibleonscreenenabler3d.html) | 可用兩個邊界避免反覆切換，螢幕啟用器改的是目標節點的 process_mode | 將遲滯原則套在距離。AI 由城市集中更新，單獨隱藏車模仍會被遍歷 |

## 近車怎麼運作

    只存路線與出車節奏 ── 進入 160 m 且位置安全 ──→ 近車 AI、車身與碰撞
           ↑                                            │
           └──── 離開 220 m 且可安全回收 ───────────────┘
                                      事故、拖吊、任務占用由原流程接管

1. **遠處不用跑車。** 每條線只保存幾何、方向、間距、相位與城市遊戲時間。按附近路段和時間推算下一個會入場的位置，遠處不用逐車更新、找前車或做碰撞。即使玩家停在路口，後續仍有車抵達。離開車隊不必在遠方完成繞圈。
2. **距離控制 AI。** 用玩家位置檢查周圍路段，首輪試每 0.2 秒補一次，進入 160 m 才啟動 AI。已在運作的車到 220 m 才退出。兩圈之間維持原狀態。起跑、重開、吊車移送和接手列車時，在畫面切回前重算附近車輛。暫停凍結出車時鐘。
3. **保持車輛移動連貫。** 一般補車優先用 100–160 m 內、鏡頭外且前後有安全間距的車道。車身要避開玩家、路口、斑馬線、事故封鎖、工作格和車隊列尾。沒空位就等。長直路一直在鏡頭內時，從遠處遮擋後或視距外帶入簡化車影，沿線移動，進入近圈後原位接手。離開近圈後仍看得到的車也保留這種外觀，離開視野再回收。遠景不跑跟車 AI，身後近車仍會煞停。檢查生成點可用[相機視錐](https://docs.godotengine.org/en/4.7/classes/class_camera3d.html)和車身範圍。[Godot 的可見性通知要等一幀](https://docs.godotengine.org/en/4.7/classes/class_visibleonscreennotifier3d.html)，剛生成的第一幀不能據此判定車子在畫面外。
4. **把 AI 真正移出迴圈。** [step_city](../scripts/metro_city_actors.gd#L640) 現在每幀蒐集可行駛車，[跟車檢查](../scripts/metro_city_actors.gd#L1058) 再逐輛比對其他車。只讓近車進入此清單，繼續使用現有號誌、行人、煞車與碰撞。回收時退出碰撞和更新，清掉前次煞車、輪角、煙霧與傷害。近車多時先停止補車，不能把正在互動的車抽走。
5. **保護有任務的車。** 事故、殘骸、拖吊中和任務持有的車不進一般車池。由[事故流程](../scripts/metro_city_actors.gd#L607)完成交接及清場，遠處不執行駕駛決策。被拖走的車不能在原地復活。外送騎士下車期間以停放的速克達為中心。

## 距離試算與驗收

Godot 4.7 在現有路網用 306 個候選交接地點取樣。各線按表等距配置，舊線用原相位，新線用半個車距。為比較距離，只把位置按 12 m/s 沿線推移，每 5 秒取樣一次，共 24 次。每檔每半徑有 7,344 個「位置 × 時間」樣本。下表是半徑內的幾何車數，括號為最小至最大。

| 半徑 | 低檔中位數 | 中檔中位數 | 高檔中位數 | 中檔半徑內無車的樣本 |
| --- | ---: | ---: | ---: | ---: |
| 120 m | 1（0–9） | 2（0–12） | 2（0–16） | 733 |
| 160 m | 2（0–13） | 3（0–18） | 4（0–23） | 194 |
| 220 m | 3（0–18） | 5（1–26） | 6（1–33） | 0 |

160 m 可讓中檔無車樣本從約 10% 降至約 2.6%，220 m 用作退出緩衝。這些門檻為本案試作值。試算未模擬紅燈排隊、視野、遮擋、生成拒絕或歷史滯留，不代表實際啟用數、幀率或效能提升。

實作後在同一裝置、畫質、種子與路線交替重跑。每檔至少三趟，記錄每分鐘通過路口的車數、活躍 AI 數、物理與畫面幀時間的中位數、範圍和第 95 百分位。比較舊版內城低檔、三檔全區、同檔全量更新與近距離更新。車流須依序增加，不能靠降速塞車製造密度。另驗證下列場景。

- 在內城紅燈、四條外線各停兩分鐘，車流持續補入。來回跨邊界、回頭、切第一人稱、倒車、飛越與切回地面，不得在眼前換車或撞到隱形車。
- 高檔在 Skyline Drive 會車、轉彎進站、堵住餐廳前車格再離開，檢查坡度、排隊與讓行。低檔在各外區仍有行駛中的車。
- 拖吊途中離開再返回、開關交通規則、切換任務、暫停後恢復、重開和回車庫，確認車數與碰撞體不累積。電腦和 iPad 各自判定。
