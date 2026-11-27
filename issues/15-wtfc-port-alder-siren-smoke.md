# 讓 Port Alder 煙霧測試用警笛能力挑選車款

**P2 · Simplification**

## 證據與影響

`port_alder_smoke.gd` 用 `RacingGame.CALLS` 判定要測警笛的車。這個表在初始化時也納入貨運、工程等勤務。實際遊戲用 `RaceAudio.SIRENS` 決定警笛按鈕及切換行為，只有巡邏車、消防車和救護車有音源。Godot 4.7 headless 完整執行 297 項檢查，退出碼為 1。17 項失敗都來自無裝配警笛的勤務車，例如 Box Truck、Road Roller、City Bus 和 Parade Tank。這些假失敗使全套 Port Alder 驗收一直報錯。[測試判定](../what-the-fun-car/tests/port_alder_smoke.gd#L344) · [勤務表初始化](../what-the-fun-car/scripts/game.gd#L206) · [警笛按鈕行為](../what-the-fun-car/scripts/game.gd#L1542) · [警笛表](../what-the-fun-car/scripts/race_audio.gd#L27)

## 建議

沿用 `game_smoke.gd` 的 `RaceAudio.SIRENS.has(vehicle_id)` 判定。確認三款應急車都走過開關斷言，並保留一組工作車忽略警笛訊號的檢查。維持各車的自由駕駛、倒車和回車庫測試。[既有賽局檢查](../what-the-fun-car/tests/game_smoke.gd#L725)

## 驗收

執行 `godot --headless --fixed-fps 60 --path what-the-fun-car --script res://tests/port_alder_smoke.gd`。三款應急車的警笛能開關，無警笛的工作車忽略訊號，完整測試以零失敗結束。
