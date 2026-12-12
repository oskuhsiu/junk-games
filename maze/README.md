# 紙箱逃亡

從左下角出發，穿過紙箱迷宮，吃到右上角的巧克力餅乾。紙面與鼠眼都能獨立走完全程，也可以隨時切換。

在 Mac 雙擊已匯出的 `game/build/紙箱逃亡.app`，或用 Godot 4.7 開啟 `game/project.godot` 後按 F5。從倉庫根目錄也能啟動。

```sh
godot --headless --path maze/game --import
godot --path maze/game
```

| 操作 | 鍵盤 |
| --- | --- |
| 選起始視角或選單項目 | 左右方向鍵選擇，Enter 確認 |
| 紙面 | WASD 或方向鍵移動，可斜走 |
| 鼠眼 | W、S 前進和倒退，A、D 左右轉頭，也可用方向鍵 |
| 切換視角 | C。持續按著移動鍵會沿原方向走，放開再按才按新視角移動 |
| 暫停或繼續 | Esc。暫停或過關可選「再玩一次」 |

用 Godot 4.7 的 Mac 匯出範本建立本機應用程式。

```sh
mkdir -p maze/game/build
touch maze/game/build/.gdignore
godot --headless --path maze/game --export-release Mac build/紙箱逃亡.app
```

重播鍵盤操作，檢查純紙面、純鼠眼和交替通關。

```sh
godot --headless --path maze/game --fixed-fps 60 --script res://tests/playthrough.gd
```

執行 `node maze/art/textures.mjs` 可重製紙箱、紙張與切割墊貼圖。選單使用 [Noto Sans TC 字集與授權](game/art/NotoSansTC-OFL.txt)。
