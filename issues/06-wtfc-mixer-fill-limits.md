# 讓預拌車的告示牌使用實際灌注門檻

**P2 · Simplification**

## 證據與影響

`CivicDuty` 的兩組灌注比例已供 HUD 與灌注成敗使用。`CivicWorksite` 又分別寫死 `60–75%` 和 `75–90%` 做告示牌。調整門檻時若只更新勤務，玩家看到的場內目標就會和 HUD 及實際判定不同。[門檻](../what-the-fun-car/scripts/civic_duty.gd#L16) · [灌注及溢出判定](../what-the-fun-car/scripts/civic_duty.gd#L416) · [停止灌注](../what-the-fun-car/scripts/civic_duty.gd#L450) · [告示牌](../what-the-fun-car/scripts/civic_worksite.gd#L181)

## 建議

把兩組比例移到 `CivicWorksite` 的模具定義旁，由告示牌、勤務及 `civic_smoke.gd` 以相同索引讀取。從數值格式化目前的文字，保留端點包含、溢出扣分、歸零與停止灌注的順序。[測試對門檻的引用](../what-the-fun-car/tests/civic_smoke.gd#L309)

## 驗收

執行 `civic_smoke.gd`，並核對兩座模具的告示和 HUD。確認低於下限時可續灌，恰好到下限或上限時停止灌注會計入完成，超過上限時會扣分並清空模具。
