# 共用城鎮、鐵路與列車網格的索引追加

**P2 · Simplification**

## 證據與影響

Port Alder、Alder Vale 鐵路景觀及列車各自轉換頂點、用逆轉置基底轉換法線、寫入顏色並重算索引偏移。三處都維護這組網格操作。城鎮另記錄可破壞建築的連續區間，鐵路景觀能乘上來源頂點色，列車直接追加至自身陣列。[城鎮追加](../what-the-fun-car/scripts/port_alder_scenery.gd#L158) · [鐵路景觀追加](../what-the-fun-car/scripts/alder_rail_landscape.gd#L70) · [列車追加](../what-the-fun-car/scripts/alder_rail_stock.gd#L286)

## 建議

共用頂點、法線、顏色和索引的追加運算。保留各建構器的網格分區、來源頂點色規則、破壞區間、圓柱細分與批次提交。保留原本先轉換頂點再扣除分區原點的運算順序，並保留列車直接使用轉換結果的路徑。

## 驗收

逐項比對三種代表網格的頂點、法線、顏色、索引及城鎮破壞區間。執行 `port_alder_smoke.gd`、`scenery_destruction_smoke.gd` 和 `railway_smoke.gd`。以有渲染的 Port Alder 檢查確認破壞及重設時的批次網格。
