# 移除賽局測試內重複的觸控事件建構

**P3 · Simplification**

## 證據與影響

`game_smoke.gd` 的 `_session_touch()` 和 `_hud_touch()` 都建構同一種觸控事件，設定手指索引、座標與按壓狀態後立即呼叫 `root.push_input(event, true)`。欄位均在事件送出前設定，結果相同。同檔維護兩組相同的輸入建構。[賽局觸控](../what-the-fun-car/tests/game_smoke.gd#L332) · [HUD 觸控](../what-the-fun-car/tests/game_smoke.gd#L522)

## 建議

把 `_hud_touch()` 的呼叫改接 `_session_touch()` 後刪除重複函式。呼叫端仍逐一傳入既有索引、座標及按放狀態。

## 驗收

從儲存庫根目錄分別執行兩個情境，確認 Hot Seat 的選單與踏板輸入，以及大型 HUD 的雙踏板、獨立放開和相機切換。

```sh
godot --headless --fixed-fps 60 --path what-the-fun-car --script res://tests/game_smoke.gd -- --hot-seat-only
godot --headless --fixed-fps 60 --path what-the-fun-car --script res://tests/game_smoke.gd -- --large-hud
```
