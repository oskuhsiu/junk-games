# WTFC 全程式庫審查

以 `09dd6bd15a53833f67ef061eec9eeff77a9b33ab` 的 `what-the-fun-car/` 版本為基準，涵蓋賽局、車庫、HUD 與輸入、車輛與音效、勤務、飛行、鐵路、地圖、測試和工具。P2 代表具體維護成本或既有測試失敗，P3 代表可獨立處理的簡化或文件問題。

## Standards

依 Working Agreements 檢查既有方法的重用與資料責任。車身建構有重複實作，車型資料分散在數份依賴相同索引的表。兩項都對應到簡化工單。[車身建構](02-wtfc-bodywork-builders.md) · [車型資料](03-wtfc-vehicle-catalog.md)

## Spec

比對產品規格、已驗收的工單、車隊文件和飛行起降計畫。確認一項飛行規格與現行操作的落差。[降落與撞擊規格](14-wtfc-landing-spec.md)

## Simplification

| 優先度 | 工單 | 影響 |
| --- | --- | --- |
| P2 | [15 · 修正 Port Alder 警笛測試分類](15-wtfc-port-alder-siren-smoke.md) | 測試將工作車誤判為應急車，headless 已重現。 |
| P2 | [01 · 共用圈次判定](01-wtfc-race-progress.md) | 玩家與 AI 各維護一套規則，本機雙人賽借用 AI 車。 |
| P2 | [02 · 共用車殼與字樣建構](02-wtfc-bodywork-builders.md) | 公務車和工作車各維護相同網格和標牌程式。與 Standards 共用。 |
| P2 | [03 · 集中基本車型資料](03-wtfc-vehicle-catalog.md) | 車名、ID、漆色和起降速度依賴跨檔案的相同順位。與 Standards 共用。 |
| P2 | [04 · 統一引擎音訊設定](04-wtfc-engine-audio-profile.md) | 四款民用車各有一條額外的選音與音高路徑。 |
| P2 | [05 · 共用勤務格線尺寸](05-wtfc-duty-grid-layouts.md) | 場景和勤務各自決定掃街、鋪路與播種的格數。 |
| P2 | [06 · 共用灌注門檻](06-wtfc-mixer-fill-limits.md) | 告示牌另存一份已由灌注規則定義的比例。 |
| P2 | [07 · 共用建築基底色](07-wtfc-port-alder-building-paint.md) | 完好和破壞後的外觀各自選色。 |
| P2 | [08 · 共用索引網格追加](08-wtfc-indexed-mesh-append.md) | 城鎮、鐵路景觀和列車各維護網格陣列的轉換與追加。 |
| P3 | [09 · 共用門線交點](09-wtfc-gate-plane-crossing.md) | 五種玩法重複計算相同平面交點。 |
| P3 | [10 · 沿用 HUD 選擇器鎖定](10-wtfc-hud-picker-lock.md) | 個別入口重複設定禁用狀態和箭頭。 |
| P3 | [11 · 直接呼叫地形投影](11-wtfc-terrain-projection-wrapper.md) | 轉呼叫的名稱掩蓋了道路會沿地形生成的事實。 |
| P3 | [12 · 共用測試駕駛輸入](12-wtfc-smoke-waypoint-driver.md) | 地形與飛行測試各自維護相同的逐幀導航輸入。 |
| P3 | [13 · 共用測試觸控輸入](13-wtfc-smoke-touch-helper.md) | 賽局測試內兩個函式送出相同事件。 |

## 基準驗證

使用 Godot 4.7 對同一提交的暫存副本執行 headless 檢查。

- 9 個案例完成且退出碼為 0。`opponent_smoke`、`postcard_smoke`、`civic_smoke`、`works_smoke`、`pedal_gesture_smoke`、`driving_audio_smoke`、`railway_smoke`、`flight_cycle_smoke -- --scenario=landing` 和 `game_smoke -- --large-hud`。`civic_smoke` 通過勤務檢查後，在程序退出時回報有兩個資源仍在使用。
- `port_alder_smoke` 退出碼為 1，297 項檢查中 17 項失敗，全是工作車的警笛斷言。[重現與建議](15-wtfc-port-alder-siren-smoke.md)
- 07 與 08 共用 `port_alder_smoke.gd`。完成 15 的警笛修正後，再以全套測試零失敗驗收這兩張工單。[建築基底色](07-wtfc-port-alder-building-paint.md) · [索引網格追加](08-wtfc-indexed-mesh-append.md)

共 15 項，P2 9 項，P3 6 項。Standards 獨立 0 項、最高 P2，Spec 獨立 1 項、最高 P3，Simplification 獨立 12 項、最高 P2。Standards 與 Simplification 共用 2 項。
