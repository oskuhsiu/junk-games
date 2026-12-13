# Junk Games

這個倉庫收錄五款獨立的 Godot 4.7 遊戲。每款遊戲都有自己的 `project.godot`、素材與測試。下表的遊戲名稱連到各自的 README，可查操作、匯出與測試方式。

## 遊戲目錄

| 遊戲 | 玩法 | Godot 專案目錄 | 主場景掛載的腳本 |
| --- | --- | --- | --- |
| [Drop Line](drop-line/README.md) | 長板滑降，沿山路穿越十個賽段 | [`drop-line/game/`](drop-line/game/) | [`scripts/main.gd`](drop-line/game/scripts/main.gd) |
| [噁作劇前哨站](gross-outpost/README.md) | 轉動平板瞄準，守住前哨站 | [`gross-outpost/game/`](gross-outpost/game/) | [`main.gd`](gross-outpost/game/main.gd) |
| [紙箱逃亡](maze/README.md) | 在同一座迷宮切換紙面俯視與老鼠第一人稱視角 | [`maze/game/`](maze/game/) | [`main.gd`](maze/game/main.gd) |
| [Plane Jump](plane-jump/README.md) | 第一人稱平台跑酷，可選天空或熔岩路線 | [`plane-jump/game/`](plane-jump/game/) | [`main.gd`](plane-jump/game/main.gd) |
| [What the Fun Car（WTFC）](what-the-fun-car/README.md) | 賽車、自由駕駛、鐵路、飛行與 VR | [`what-the-fun-car/`](what-the-fun-car/) | [`scripts/game.gd`](what-the-fun-car/scripts/game.gd) |

## 共用程式與工具

| 目錄 | 用途 |
| --- | --- |
| [`shared/`](shared/) | 五款遊戲都透過符號連結載入 `shared/posture_guard/`。修改[防低頭判定與暫停提示](shared/posture_guard/posture_guard.gd)會影響全部遊戲。 |
| [`vr-ble/`](vr-ble/) | [`controller/`](vr-ble/controller/README.md) 是獨立的 Android 藍牙遙控器。[`protocol/`](vr-ble/protocol/README.md) 定義通訊格式，提供 Kotlin 編解碼器與測試資料。WTFC 的[接收端外掛](what-the-fun-car/android-plugins/wtfc-ble-host/)在遊戲專案內。 |
| [`skills/`](skills/) | [procedural-game-models](skills/procedural-game-models/SKILL.md) 用 Three.js 產生、預覽及匯出 3D 模型。 |
| [`docs/`](docs/README.md) | 跨遊戲的開源調查、玩法研究與素材工具索引。各遊戲專屬的規格與圖解可從該遊戲的 README 找到。 |
| `plans/` | 本機規劃文件與任務拆分。[Git 忽略此目錄](.gitignore)，新複製的倉庫裡可能看不到。 |

## 啟動與測試

用 Godot 4.7 開啟表中專案目錄的 `project.godot`，按 F5 執行。若 `godot` 已加入 `PATH`，也可以從倉庫根目錄執行。以紙箱逃亡為例，首次啟動前先匯入素材。

```sh
godot --headless --path maze/game --import
godot --path maze/game
```

切換遊戲時，把兩行的 `maze/game` 換成表中的專案目錄。Godot 的 `res://` 指向該目錄，各遊戲的測試腳本都放在 `res://tests/`。
