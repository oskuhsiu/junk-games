# 讓同一筆定義識別車型及其基本資料

**P2 · Standards / Simplification**

## 證據與影響

`RacingGame` 的車名和存檔 ID 是兩份平行陣列，`ArcadeCar` 的原廠漆色及飛行速度又各有同順序的陣列。外型選擇也直接比對車型數字。四份陣列各自合法，即使順位錯配仍能讀取元素。新增車型時，同一個 ID、名稱和調校的關聯必須以跨檔案的相同位置維護。[車名與 ID](../what-the-fun-car/scripts/game.gd#L40) · [原廠漆色](../what-the-fun-car/scripts/arcade_car.gd#L18) · [飛行速度](../what-the-fun-car/scripts/arcade_car.gd#L43) · [外型選擇](../what-the-fun-car/assets/cars/exterior.gd#L10)

## 建議

將目前按位置對齊的車名、ID、原廠色及起降速度放在同一筆車型定義，保留車庫排列和既有索引。`RacingGame` 與 `ArcadeCar` 共同讀取這份獨立的資料定義。此次改動涉及的車型數字比對可沿用相應的具名識別，車體建構、操控與個別勤務規則仍由原模組處理。

## 驗收

逐筆比對 32 款車的車庫排列、存檔 ID、原廠漆色與起降速度。用重構前的紀錄檔確認漆色、套件和成績仍可用原有鍵值讀回。執行 `game_smoke.gd`，另以 `-- --scenario=fleet` 執行 `flight_cycle_smoke.gd` 的全車隊情境。
