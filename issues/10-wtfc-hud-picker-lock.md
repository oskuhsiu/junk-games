# 用既有 HUD 方法鎖定與解鎖選擇器

**P3 · Simplification**

## 證據與影響

`set_selection()` 手動解鎖賽事選擇器並顯示箭頭。`set_local_race_selection()` 手動鎖定賽道選擇器並隱藏箭頭。兩組操作與同檔的 `_set_picker_locked()` 相同。勤務選擇也手動設定鎖定和箭頭，外加焦點轉移。修改箭頭行為時有數個相同入口要維護。[賽事重設](../what-the-fun-car/scripts/driving_hud.gd#L1204) · [本機賽](../what-the-fun-car/scripts/driving_hud.gd#L1248) · [共用方法](../what-the-fun-car/scripts/driving_hud.gd#L1275) · [勤務選擇](../what-the-fun-car/scripts/driving_hud.gd#L1493)

## 建議

在 `set_selection()` 用 `_set_picker_locked(_event, false)` 解鎖賽事選擇器，在 `set_local_race_selection()` 與 `set_duty_selection()` 用 `_set_picker_locked(_course, true)` 鎖定賽道選擇器。勤務保留 `ROUTE` 標題和從賽道轉到車種的焦點行為。

## 驗收

執行 `game_smoke.gd`、`postcard_smoke.gd`。從計時賽切到本機賽再切回，檢查賽事與賽道選擇器的箭頭及可用狀態。從賽道選擇器有焦點的狀態進入勤務，確認顯示 `ROUTE` 且焦點移至車種選擇器。
