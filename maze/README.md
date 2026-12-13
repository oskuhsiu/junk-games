# 紙箱逃亡

從左下角出發，穿過紙箱迷宮，吃到右上角的巧克力餅乾。紙面與鼠眼都能獨立走完全程，也可以隨時切換。

先選教學或難度，再選紙面或鼠眼。教學固定使用第一張圖。輕鬆、標準和挑戰會生成新迷宮，三檔走速和地圖大小相同。

| 難度 | 正路長度 | 轉彎數 |
| --- | --- | --- |
| 輕鬆 | 20–24 步 | 最多 11 |
| 標準 | 26–36 步 | 12–21 |
| 挑戰 | 至少 40 步 | 至少 22 |

暫停或過關後，「再玩一次」保留原圖，可換視角重走。「換一張」保留難度和視角，在隨機關換新題。「回封面」可改選難度。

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

用 Godot 4.7 的 Mac 匯出範本建立本機應用程式。

```sh
mkdir -p maze/game/build
touch maze/game/build/.gdignore
godot --headless --path maze/game --export-release Mac build/紙箱逃亡.app
```

檢查每檔 1,000 個種子的生成結果，再重播鍵盤操作，檢查教學和三檔隨機關的純紙面、純鼠眼與交替通關。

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
