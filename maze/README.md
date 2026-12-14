# 紙箱逃亡

從左下角出發，穿過紙箱迷宮，吃到右上角的巧克力餅乾。紙面與鼠眼都能獨立走完全程，也可以隨時切換。

先選難度，再選紙面或鼠眼。每次開局都會換圖，重開或重啟遊戲也會避開上一張和同一玩法最近一張。暫停、切換視角、改主題或畫質會保留當前迷宮。

輕鬆、標準、挑戰共用本機通關數。每吃到一次終點餅乾就增加一關。累計通過 1、3、7、15、31 關時地圖擴大，之後繼續計數並維持最大尺寸。教學與特別關卡可練習，不計入進度。封面顯示接下來是第幾關和各難度目前的尺寸。

| 難度 | 初始尺寸 | 最大尺寸 | 初始正路長度 |
| --- | --- | --- | --- |
| 教學 | 13 × 9 | 13 × 9 | 20–28 步 |
| 輕鬆 | 15 × 11 | 23 × 15 | 30–44 步 |
| 標準 | 19 × 13 | 27 × 17 | 46–70 步 |
| 挑戰 | 23 × 17 | 31 × 21 | 72–114 步 |

「下一關」沿用難度，重新選擇視角。「換一張」沿用難度和視角。「重新開始」可重選視角。「回封面」可換難度。特別關卡保留機關與必要路線，每次重排其他支路。

在封面或暫停選單開啟「主題與畫質」。可切換牆面，並獨立選擇介面、材質和模型的自動、低、中、高檔。切換主題會保留位置、視角和提示。暫停時換完主題，按「繼續」才恢復移動。

在 Mac 雙擊已匯出的 `game/build/紙箱逃亡.app`，或用 Godot 4.7 開啟 `game/project.godot` 後按 F5。從倉庫根目錄也能啟動。

```sh
godot --headless --path maze/game --import
godot --path maze/game
```

| 操作 | 鍵盤 |
| --- | --- |
| 選起始視角或選單項目 | 方向鍵選擇，Enter 確認，也可用滑鼠點選 |
| 紙面 | WASD 或方向鍵移動，可斜走 |
| 鼠眼 | W、S 前進和倒退，A、D 左右轉頭，也可用方向鍵 |
| 切換視角 | C。持續按著移動鍵會沿原方向走，放開再按才按新視角移動 |
| 求助 | H 或點鼻子，選「小鼠嗅覺」看下一步、「指引一段」走到下個路口或「完整解答」。Esc 取消選擇 |
| 暫停或繼續 | Esc。重玩選視角時按 Esc 可回封面 |

移動時偶爾能聽見輕微的紙面摩擦聲，碰到紙牆時會聽到一聲悶響。選「指引一段」後，走到標記的路口會響起兩聲輕鈴。特別關的印泥腳印每走一格音調就降低，靠近週期閘時，連續兩聲短響提醒你閘門即將關閉。

用 Godot 4.7 的 Mac 匯出範本建立本機應用程式。

```sh
mkdir -p maze/game/build
touch maze/game/build/.gdignore
godot --headless --path maze/game --export-release Mac build/紙箱逃亡.app
```

檢查不同進度的地圖、1,000 組特別關變體，再重播鍵盤操作，檢查四種難度的紙面、鼠眼、交替通關與進度儲存。

```sh
godot --headless --path maze/game --script res://tests/generation.gd
godot --headless --path maze/game --fixed-fps 60 --script res://tests/playthrough.gd
godot --headless --path maze/game --fixed-fps 60 --script res://tests/guidance.gd
```

執行 `node maze/art/textures.mjs` 可重製牆面、紙張與切割墊貼圖。選單使用 [Noto Sans TC 字集與授權](game/art/NotoSansTC-OFL.txt)。

## 特別關卡

在封面選「特別關卡」，再選玩法與視角。除了洞裡的餅乾，各關都可按 H 求助。

| 玩法 | 目標 |
| --- | --- |
| 洞裡的餅乾 | 從星星北側繞到牆洞看餅乾，再從另一側靠近 |
| 餅乾快遞 | 叼到餅乾會打開紙門。回到起點讓火車發車 |
| 印泥腳印 | 在三個小環路交會處沾印泥，接下來六格留下足跡。每個環路都能走四步回來補墨 |
| 多繞一口 | 兩顆巧克力豆可替餅乾加料，也可直奔終點 |
| 撕線閘 | 把餅乾送回車站。穿過紙門後拉環撕斷，回程要改道 |
| 週期閘 | 兩側警示摺片立起時仍能通行，停在門中不會被夾住。也可繞行外圈 |

重播各特別關的紙面、鼠眼、交替過關與重玩。

```sh
godot --headless --path maze/game --fixed-fps 60 --script res://tests/challenges.gd
```

## iPad 橫持

螢幕朝上、與水平面夾角不超過 20° 持續一秒時，遊戲會暫停並顯示黑底「抬頭玩」。抬到 30° 以上或翻面即可解除。重新碰觸搖桿或滑動畫面才會移動。原先手動暫停的遊戲仍需按「繼續」。

紙面可直接在空白處滑動移動，也能推左側搖桿。鼠眼用左側搖桿前後走，在搖桿及按鈕以外的畫面左右滑動轉頭。教學裡的手勢圖示會在第一次滑動後收起。右上方依序是切換視角、暫停、求助。

在封面或暫停選單打開「操作與畫質」，以「上移」「下移」或滑桿預覽搖桿位置。按「套用」會保留到下次啟動。「預設」回到螢幕高度的 58%。

在 Godot 4.7 安裝 iOS 匯出範本後，從倉庫根目錄執行以下命令。

```sh
mkdir -p maze/game/build/xcode
touch maze/game/build/.gdignore
godot --headless --path maze/game --export-debug iPad build/xcode/CardboardMaze.ipa
```

用 Xcode 開啟匯出的 `game/build/xcode/CardboardMaze.xcodeproj`。在 Signing & Capabilities 選擇自己的開發團隊取代預設的 `0000000000`，選取執行 iPadOS 15 以上版本的 iPad，按 Run。

用合成觸控事件重播兩指移動、切鏡、求助與通關。

```sh
godot --headless --path maze/game --fixed-fps 60 --script res://tests/touch.gd
```
