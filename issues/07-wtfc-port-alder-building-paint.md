# 共用 Port Alder 建築外觀和破壞碎片的基底色

**P2 · Simplification**

## 證據與影響

`PortAlderScenery.build()` 先為 `BreakableBuilding` 選色，但店面、住家、罐頭工廠和穀倉筒體的繪製各重新依 `variant` 選出同一色。更新配色時要同步選色與繪製兩處，才能讓完好建築和破壞視覺保持一致。[建築選色](../what-the-fun-car/scripts/port_alder_scenery.gd#L39) · [店面](../what-the-fun-car/scripts/port_alder_scenery.gd#L278) · [住家](../what-the-fun-car/scripts/port_alder_scenery.gd#L323) · [罐頭工廠](../what-the-fun-car/scripts/port_alder_scenery.gd#L342) · [穀倉筒體](../what-the-fun-car/scripts/port_alder_scenery.gd#L439)

## 建議

把 `build()` 已選出的 `paint` 傳給各繪製函式，移除重複的顏色選擇和住家、穀倉筒體繪製函式的 `variant` 參數。店面等仍使用 `variant` 的裝飾和招牌維持目前規則。

## 驗收

執行 `port_alder_smoke.gd` 和 `scenery_destruction_smoke.gd`。比對四種建築各變體的基底色與碎片顏色，並確認碰撞體及破壞階段照常運作。
