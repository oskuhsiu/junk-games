# 共用引擎音訊與音高設定的查詢路徑

**P2 · Simplification**

## 證據與影響

`DrivingSoundscape` 已按車型選出引擎音源，再用音源對應的係數計算音高。`RaceAudio` 另外為四款民用車查音源，並在每幀先走通用音高查詢後又用車型分支覆寫。引擎音源與音高在兩個物件各有一套擴充入口。[共用音源與音高](../what-the-fun-car/scripts/driving_soundscape.gd#L12) · [民用車音源](../what-the-fun-car/scripts/race_audio.gd#L32) · [播放時選擇音源](../what-the-fun-car/scripts/race_audio.gd#L160) · [音高覆寫](../what-the-fun-car/scripts/race_audio.gd#L219)

## 建議

把四款民用車的音源與音高係數納入既有 `DrivingSoundscape` 表格，刪除 `ROAD_ENGINES` 與對應音高分支。維持預設引擎的音源和公式、音高插值、暫停及切車時的重設順序。Family Sedan 的輪胎音和其他車型的專屬一次性音效留在原本的混音路徑。

## 驗收

透過 `RaceAudio.set_road_vehicle()` 選車，再用 `update_car()` 測靜止及不同速度和負載。以相同輸入和時間步進比對重構前後四款民用車與預設引擎的音源及插值後音高。另比對 Family Sedan 在 `_wind` 播放的輪胎音源、音高和音量。執行 `driving_audio_smoke.gd` 和 `foreground_smoke.gd` 檢查碰撞音效與暫停流程。[車輛音源設定](../what-the-fun-car/scripts/race_audio.gd#L160) · [每幀混音](../what-the-fun-car/scripts/race_audio.gd#L206)
