# Gross Outpost · 噁作劇前哨站

一款獨立的 iPad 體感定點防守遊戲。玩家守在圓弧形工事內側，敵人從正前方左右各 60° 的扇面逼近，分散抵達整條防線。玩家轉動橫持的 iPad，用中央略偏上的準星手動迎敵。

每關開局就有三種武器。口水可以擊退步行中的小兵，鼻屎每秒可彈 4 發。把大便扔進小兵的來路，爆炸後會留下一堆路障，擋住經過這條路的普通兵。基礎路障可維持 3 秒，場上最多保留最近兩堆。[大便路障](docs/screenshots/wave.webp)

戰役共有 20 關。每關要守住 5 至 8 波，每波 28 隻小兵。先在中央練習迎擊鼓兵，再應付兩翼跳兵、持盾縱隊和夾擊。普通關清空最後一波就能開放下一關。[Godot 4.7 遊戲專案](game/)

第 10 關的獨槌鼓長與第 20 關的雙槌鐘樓王都在三分鐘以上的兵潮清空後單獨出場。三種武器都能瞄準蓄力中的槌扣，打斷攻擊。槌臂拆下前，首領會沿著弧牆換位再出槌。分三次擊中鼓長手肘，再打胸扣。鐘王左右肩各要擊中兩次，最後打鐘擺。

![關前任務票與發條鼓長](docs/screenshots/lobby.webp)

在 Godot 開啟 `game/project.godot` 並執行主場景。使用命令列時，先從倉庫根目錄匯入素材，再啟動遊戲。

```sh
godot --headless --path gross-outpost/game --import
godot --path gross-outpost/game
```

iPad 橫持時，機身往前傾就往下看，往後仰就往上看。左右轉動機身或拖曳戰場空白處都能瞄準。用舒服的姿勢握好平板，點左下角 **CENTER**，準星會回到正前方的水平線，並以當下握姿重新起算。右下角三顆武器鈕可點射或長按連發。多指同時按住時，最後按下的武器接手開火。要讓前一把再開火，需重新點它。[iPad 武器鈕](docs/screenshots/ipad-weapons.webp)

桌面可用方向鍵或按住滑鼠右鍵拖曳瞄準，按住空白鍵射擊。R 回正、Q 輪切武器、E 開啟強化、Esc 暫停或繼續。第 3 關起，每關的小兵階段可用 Z／X 從左／右啟動一次翻板。在選單用 Tab、Shift+Tab 或方向鍵移動焦點，Enter 或空白鍵確認。匯出 iPad 版時，在 Godot 的 iPad 預設填入開發團隊 ID。

關前可翻頁選擇已開放的任務。戰鬥時，左上角顯示工事剩餘耐久，中央雷達顯示當前波次與擊退數。金色圓點標出敵人，紅色菱形標出蓄力目標。左右翼受擊會分別顯示傷害。

100、200 分各可領一次強化。口水能升級為三連吐、五連吐，鼻屎能黏住小兵、再彈向另一隻，大便能擴大爆炸和阻擋範圍，路障也會延長到 4 秒、5 秒。可以連續強化同一把，也可以分開強化兩把。預設從側邊開啟選卡，也能在設定改成達分自動跳卡。[鐘王弱點](docs/screenshots/battle.webp) · [強化選卡](docs/screenshots/supply.webp)

無頭重播預設驗證第 1、3、10、20 關。加上 `-- --full-campaign` 可從新存檔依序打完全部 20 關。

```sh
godot --headless --path gross-outpost/game --script res://tests/campaign_smoke.gd
```

關前封面、強化卡插畫與戰場全景採用生成美術。介面字型隨遊戲收錄。[Barlow Condensed 授權](game/art/type/BarlowCondensed-OFL.txt) · [Noto Sans TC 遊戲字集授權](game/art/type/NotoSansTC-OFL.txt)

[Plan v1.0 · 首次試玩前的首章規格及驗收](docs/plan.md) · [審查處置](docs/plan-review.md) · [玩法與開源研究](docs/scouting-report.md)

早期資料　[v0.4 草案](docs/draft-plan.md) · [戰鬥動效預演](docs/combat-direction.md) · [天賦樹草案](docs/talent-tree.md) · [轉動 iPad](docs/aim.png) · [首版 iPad 防線](docs/screenshots/ipad-battle.webp) · [早期交戰圖](docs/combat.png) · [達分選卡示意](docs/cards.png)
