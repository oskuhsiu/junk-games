# Gross Outpost · 噁作劇前哨站

一款獨立的 iPad 體感定點防守遊戲。玩家守在圓弧形工事內側，敵人從正前方左右各 60° 的扇面逼近，分散抵達整條防線。玩家轉動橫持的 iPad，用中央略偏上的準星手動迎敵。開局從嘴吐口水，達分選卡後能用手指彈鼻屎、徒手扔大便炸彈，或走口水連發的升級路徑。

首章是 [game/](game/) 內的獨立 Godot 4.7 專案。本資料夾也收錄詳細規格、玩法研究、可用開源與示意圖。

從倉庫根目錄執行：

```sh
godot --path gross-outpost/game
```

桌面可用方向鍵或按住滑鼠右鍵拖曳瞄準。點開火或按空白鍵射擊，R 回正、Q 換用武器、E 開啟強化、Esc 暫停。iPad 使用體感瞄準與畫面觸控。iPad 匯出使用專案的 iPad 預設，在 Godot 中填入開發團隊 ID。

工事有 1000 HP。上方敵情條顯示各方位敵人的位置，紅點代表蓄力中。左右翼受擊時會各自顯示傷害。預設達分後從側邊開啟強化，也可以在設定選擇自動跳卡。選完直接回到戰鬥。

以無頭模式執行首章重播：

```sh
godot --headless --path gross-outpost/game --script res://tests/campaign_smoke.gd
```

[Plan v1.0 · 首次試玩前的首章規格及驗收](docs/plan.md) · [審查處置](docs/plan-review.md) · [玩法與開源研究](docs/scouting-report.md)

早期資料　[v0.4 草案](docs/draft-plan.md) · [戰鬥動效預演](docs/combat-direction.md) · [天賦樹草案](docs/talent-tree.md) · [轉動 iPad](docs/aim.png) · [早期交戰圖](docs/combat.png) · [達分選卡示意](docs/cards.png)
