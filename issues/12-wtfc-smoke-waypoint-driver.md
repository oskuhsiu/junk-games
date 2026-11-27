# 共用地形與降落測試的逐幀駕駛輸入

**P3 · Simplification**

## 證據與影響

地形測試和飛行循環測試各計算往目標點的航向、轉彎降速及沿車身方向的速度，再按相同順序送出向右、向左、油門、煞車輸入。兩者已載入 `tools/circuit_driver.gd`。更新這組駕駛係數時得同步兩份程式。[地形駕駛](../what-the-fun-car/tests/port_alder_terrain_smoke.gd#L73) · [降落後滑行](../what-the-fun-car/tests/flight_cycle_smoke.gd#L835) · [既有測試駕駛工具](../what-the-fun-car/tools/circuit_driver.gd#L6)

## 建議

把這段逐幀計算和送出輸入放進 `CircuitDriver`，傳入車輛、目標方向與目標速度。到達距離、時限、中止條件、車輪支撐檢查及何時釋放輸入仍留在各測試內。維持目前四個輸入事件的順序與強度。

## 驗收

跑 `port_alder_terrain_smoke.gd` 的各路線及 `flight_cycle_smoke.gd` 的降落情境。比對既有檢查、完成時間與滑行測量結果。
