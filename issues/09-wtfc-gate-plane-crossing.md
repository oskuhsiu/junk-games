# 共用各活動的門線交點計算

**P3 · Simplification**

## 證據與影響

順風券、目的地挑戰、駕駛課、旗幟賽和 Parade Tank 勤務各從門的局部座標檢查前一幀的 Z 大於零、本幀的 Z 小於等於零，再用 `previous.z / (previous.z - current.z)` 算交點。數學規則相同，寬高、朝向、速度及通過門後的行為由各玩法決定。調整穿門插值或邊界時需要逐處查找。[順風券](../what-the-fun-car/scripts/tailwind_race.gd#L65) · [目的地挑戰](../what-the-fun-car/scripts/destination_trial.gd#L93) · [駕駛課](../what-the-fun-car/scripts/driving_lesson.gd#L86) · [旗幟賽](../what-the-fun-car/scripts/flag_arena.gd#L64) · [Parade Tank](../what-the-fun-car/scripts/works_duty.gd#L535)

## 建議

讓共用幾何函式接收已轉換的局部線段，回傳是否正向穿越及插值比例。各呼叫端保留自己的寬高範圍、端點包含條件、逆向和速度限制、位移上限，以及漏門或通過時的行為。`RoadTrial` 寬度判定採用本幀位置，保留它現在的判定方式。[RoadTrial 的寬度判定](../what-the-fun-car/scripts/road_trial.gd#L258)

## 驗收

執行 `tailwind_smoke.gd`、`destination_trial_smoke.gd`、`driving_lesson_smoke.gd`、`flag_arena_smoke.gd` 和 `works_smoke.gd`。比對門中心、兩側邊緣和反向穿越的結果。
