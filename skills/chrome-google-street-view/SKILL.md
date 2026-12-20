---
name: chrome-google-street-view
description: 在 macOS 的 Google Chrome 使用既有 Google Maps 分頁進入 Google 街景（Street View），沿路移動、調整視角並核對地標。適用於「我開了 Google Map 在 Chrome」「幫我看街景」或以街景核對遊戲場景。包含 Chrome 分頁連線失敗時的原生視窗操作。
---

# 用 Chrome 查看 Google 街景

## 接到使用者的分頁

1. 使用 `mcp__cua_repl`。先遵守當前工具的首次呼叫規則，每次只用已提供的 API。若使用者已指定分頁，直接沿用。若只知道 Chrome 已開啟，先單獨執行 `await cua.getState()`，從清單找 Google Maps。分頁介面可用時，以清單中的實際 ID 呼叫 `let maps = await cua.getTab(tabId, { browser: "chrome" })`。
2. **Chrome 分頁服務失聯時，改從 macOS 原生 Chrome 視窗操作。** 即使出現 `The browser access host is unavailable`，仍可單獨執行 `let chrome = await cua.getApp("Google Chrome")`。讀取回傳的視窗狀態與控制方式，在 Google 地圖所在視窗使用原生鍵盤、滑鼠和畫面觀察。內建瀏覽器的連線狀態無法判定這條路是否可用。
3. 確認目前作用中的分頁確實是目標地圖，再操作網址列。保留使用者選好的地點和朝向作為起點。多個分頁難以區分時請使用者把目標分頁切到前景。若原生視窗也無法使用，說明實際缺少的存取能力，依工具規則處理必要的接手步驟。

## 進入街景

- **已看到全景**時，先辨認所在道路、路口與地標，避免重新導覽而丟失視角。
- **只有平面地圖**時，將右下角小黃人拖到目標道路的藍線。等街景載入後，沿地面箭頭前進，拖曳畫面轉頭。每次移動後重新觀察，依目前視窗位置操作，不沿用上一次的螢幕座標。
- **已有經緯度和方向**時，在確認可導覽的地圖分頁按 `⌘L`，輸入完整的 [Google Maps 街景網址](https://developers.google.com/maps/documentation/urls/get-started#street-view-action) 再按 Return。這個方式不需 API 金鑰。用緯度、經度的順序，以 `%2C` 分隔。`heading` 從正北順時針計算，東為 90，南為 180，西為 270。`pitch=0` 是平視，`fov=90` 可作為起點。

將 `LAT`、`LON` 和 `HEADING` 分別換成目標地點的緯度、經度和朝向。若要從同一拍攝點轉頭，只需調整 `heading`。

```text
https://www.google.com/maps/@?api=1&map_action=pano&viewpoint=LAT%2CLON&heading=HEADING&pitch=0&fov=90
```

## 核對與收尾

- 確認真的看到街道全景，對照畫面標示的道路與可辨識地標。只有分頁標題、平面圖或網址時，回報尚未確認街景。拍攝年月只採用檢視器顯示的資訊，勿從版權年份推算。
- Google 可能選用附近的拍攝點。若落在支巷或路口另一側，沿箭頭退回主路，或重新把小黃人放在正確藍線。核對路口前、路口旁和回頭看的相對位置。將拍攝點偏移、遮擋與確定的場景差異分開說明。
- 用於遊戲核對時，先對齊行進方向與可見地標，再看屋脊何時露出、前排棚架高度與巷口開口。相機高度會改變遮擋關係。僅做視覺核對，保留來源標示，不擷取或批次下載街景、不描圖建資料，也不把街景影像當遊戲貼圖。只要求查看時，保持專案及執行中的遊戲原樣。
- 保留使用者原有分頁，依要求停在指定視角。若巡覽多處又未指定終點，回到主要地標。依目前 CUA 工具規則完成分頁標記和瀏覽結束訊息，再回報實際看到的範圍與未確認項目。

## 新工作副本

需要讓 Codex 在此專案探索技能時，從儲存庫根目錄執行一次。

```sh
mkdir -p .agents/skills
test -e .agents/skills/chrome-google-street-view || ln -s ../../skills/chrome-google-street-view .agents/skills/chrome-google-street-view
```
