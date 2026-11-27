# 共用玩家、AI 與本機雙人賽的圈次判定

**P2 · Simplification**

## 證據與影響

玩家賽局和 AI 車各自判定單幀賽道進度增量是否小於 25 m、檢查點是否依序通過，以及跨起終點時的完賽時間。名次表再從兩種狀態欄位組裝排名資料。本機雙人賽用 `CircuitOpponent` 建立兩台由人控制的車，直接重設它的圈次與檢查點欄位。修改圈次規則需要同步玩家和 AI 路徑，並確認使用 AI 進度判定的雙人賽仍照常運作。[玩家判定](../what-the-fun-car/scripts/game.gd#L1375) · [排名](../what-the-fun-car/scripts/game.gd#L662) · [AI 判定](../what-the-fun-car/scripts/circuit_opponent.gd#L56) · [雙人賽車輛](../what-the-fun-car/scripts/local_race_room.gd#L47) · [雙人賽重設](../what-the-fun-car/scripts/local_race_room.gd#L186)

## 建議

共用檢查點、圈數與完賽時間的判定及狀態，保留現有車輛類別。各呼叫端維持原有的橫向距離判定、倒車條件與單圈分段要求。玩家仍先更新郵戳和分段再判定完賽，AI 完賽後照常煞車。本機雙人賽仍由主機判定進度，並將檢查點與完賽結果同步至客戶端。[雙人賽同步](../what-the-fun-car/scripts/local_race_room.gd#L274)

## 驗收

執行 `game_smoke.gd`、`opponent_smoke.gd`、`reverse_smoke.gd`。比對漏門、倒車、重生、單圈與三圈的進度、排名和完賽時間插值。用兩個桌面實例完成一場本機賽並重賽，確認雙方收到相同的檢查點與完賽結果，下一場從零圈、零個檢查點開始。
