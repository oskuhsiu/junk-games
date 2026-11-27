# 直接呼叫 Port Alder 的地形投影

**P3 · Simplification**

## 證據與影響

`PortAlder._flat_polygon()` 原樣把四個參數轉交 `_terrain.project()`。呼叫端需要多讀一層才能看到道路、標線及前院都沿地形生成，`flat` 也與實際投影的高度變化不符。[轉呼叫](../what-the-fun-car/scripts/port_alder.gd#L362) · [地形投影](../what-the-fun-car/scripts/port_alder_terrain.gd#L102)

## 建議

將呼叫端就地改為 `_terrain.project()`，保留各自的頂點、法線陣列和高度偏移，然後刪除轉呼叫。

## 驗收

執行 `port_alder_terrain_smoke.gd`，確認果園道路、山頂和前院的既有高度與車輪支撐檢查。
