# 讓勤務格線的建構和計分採用同一組尺寸

**P2 · Simplification**

## 證據與影響

掃街和鋪路場景每段建立八格，勤務用另一個八格常數把下一格換算為路段。播種場景建立三列各六格，勤務另用這些數值計算目標、命中範圍、目前列和完成總數。調整格數需要同時更新可見場地、目標與計分，否則兩邊會使用不同場地尺寸。[路段格線](../what-the-fun-car/scripts/civic_worksite.gd#L52) · [路段目標](../what-the-fun-car/scripts/civic_duty.gd#L137) · [播種格線](../what-the-fun-car/scripts/works_scenery.gd#L54) · [播種目標及計分](../what-the-fun-car/scripts/works_duty.gd#L428)

## 建議

讓兩個已負責定義相應場地的物件提供尺寸。用同一個每段格數建構路段及換算目標。播種的繪製、取樣和進度共用列數與每列格數，總格數由尺寸算得。維持目前的單格位置、第二列反向順序、完成門檻及重播種的處理。

## 驗收

執行 `civic_smoke.gd` 和 `works_smoke.gd`。比對每格位置、目標順序、路段切換、進度分母、重做與場外播種判定。
