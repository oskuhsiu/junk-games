# Gross Outpost · 噁作劇前哨站

一款獨立的 iPad 體感定點防守遊戲。玩家守在圓弧形工事內側，敵人從正前方左右各 60° 的扇面逼近，分散抵達整條防線。玩家轉動橫持的 iPad，用中央略偏上的準星手動迎敵。開局從嘴吐口水，達分選卡後能用手指彈鼻屎、徒手扔大便炸彈，或走口水連發的升級路徑。

首章是 [game/](game/) 內的獨立 Godot 4.7 專案。本資料夾也收錄詳細規格、玩法研究、可用開源與示意圖。

![關前任務票與發條鼓長](docs/screenshots/lobby.webp)

在 Godot 開啟 `game/project.godot` 並執行主場景。使用命令列時，先從倉庫根目錄匯入素材，再啟動遊戲。

```sh
godot --headless --path gross-outpost/game --import
godot --path gross-outpost/game
```

iPad 橫持轉動機身瞄準，按住右下角開火。桌面可用方向鍵或按住滑鼠右鍵拖曳瞄準，按住空白鍵射擊。R 回正、Q 換用武器、E 開啟強化、Esc 暫停或繼續。第三關可用 Z／X 從左／右啟動翻板。在選單用 Tab、Shift+Tab 或方向鍵移動焦點，Enter 或空白鍵確認。匯出 iPad 版時，在 Godot 的 iPad 預設填入開發團隊 ID。

關前任務票顯示關卡目標與開放條件。戰鬥時，左上角顯示工事剩餘耐久，中央敵情雷達用金色圓點標出敵人、紅色菱形標出蓄力目標。左右翼受擊會分別顯示傷害，Boss 露出弱點時會顯示部位。100、200 分各可領一次強化，預設從側邊開啟，也能在設定改成達分自動跳卡。選好後直接回到原視線。[iPad 防線](docs/screenshots/ipad-battle.webp) · [鐘王弱點](docs/screenshots/battle.webp) · [強化選卡](docs/screenshots/supply.webp)

以無頭模式執行首章重播：

```sh
godot --headless --path gross-outpost/game --script res://tests/campaign_smoke.gd
```

關前封面、強化卡插畫與戰場全景採用生成美術。介面字型隨遊戲收錄。[Barlow Condensed 授權](game/art/type/BarlowCondensed-OFL.txt) · [Noto Sans TC 遊戲字集授權](game/art/type/NotoSansTC-OFL.txt)

[Plan v1.0 · 首次試玩前的首章規格及驗收](docs/plan.md) · [審查處置](docs/plan-review.md) · [玩法與開源研究](docs/scouting-report.md)

早期資料　[v0.4 草案](docs/draft-plan.md) · [戰鬥動效預演](docs/combat-direction.md) · [天賦樹草案](docs/talent-tree.md) · [轉動 iPad](docs/aim.png) · [早期交戰圖](docs/combat.png) · [達分選卡示意](docs/cards.png)
