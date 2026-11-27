# 讓飛行規格反映已驗收的降落與撞擊行為

**P3 · Spec**

## 證據與影響

起降計畫要求在安全下降時自動啟動降落輔助。現有流程在合格的近地平飛或下降時都可顯示 **LANDING**，載具會繼續飛行，直到玩家按 `F` 或點按按鈕才進場。產品規格將撞島與墜海寫成同一種重生結果。現有載具撞到島上障礙物後可帶著車損繼續飛行。這兩處落差會讓後續實作者使用不同的驗收條件。[起降計畫](../plan/wtfc-flight-landing-takeoff-spec.md#L9) · [產品規格](../what-the-fun-car/docs/SPEC.md#L39) · [README](../what-the-fun-car/README.md#L19) · [驗收紀錄](../what-the-fun-car/docs/verification.md#L10) · [降落入口](../what-the-fun-car/scripts/airplane_flight.gd#L174) · [撞擊判定](../what-the-fun-car/scripts/airplane_flight.gd#L449)

## 建議

更新起降計畫的解法、第一個使用者故事、飛行狀態與驗收表。說明合格的近地平飛可顯示 **LANDING**，玩家在按鈕出現後按 `F` 或點按才開始進場，離開可用範圍時按鈕隱藏。更新產品規格的載具撞擊敘述，區分輕觸回饋、仍可飛行且在起降時保留的車損，以及致命撞擊、不安全接地或墜海後以同款載具修復重生。鳥類沿用原有撞擊規則。

## 驗收

核對起降計畫和產品規格是否符合 README、驗收紀錄與 `flight_cycle_smoke.gd`。分別執行 `-- --scenario=rejections` 與 `-- --scenario=contacts`，確認近地平飛時等待新輸入、撞擊後保留車損，以及致命撞擊或墜海後修復重生。[起降條件與輸入](../what-the-fun-car/tests/flight_cycle_smoke.gd#L223) · [障礙撞擊](../what-the-fun-car/tests/flight_cycle_smoke.gd#L455)
