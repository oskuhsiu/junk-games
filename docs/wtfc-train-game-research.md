# WTFC 火車模式玩法調查

查核日期 2026-11-27。玩法來自開發商手冊、官方說明和公開原始碼。各案例標明所查版本或模式，操作手感與停站節奏尚未實機比較。

## WTFC 的起點

Alder Vale Railway 從車庫進入，玩家駕駛柴油機車和一節觀景車廂。按住 **GO** 前進，上拖切到 **FAST**、**MAX**，三段分別逐步接近 75.6、100.8、126 km/h。段位決定速度上限，輸入力度影響接近速度的快慢。前進中下拖會減速，停定後可倒車，另有獨立煞車。現有路網可用 **POINTS** 選支線，各路線都繞回同一個站。 [鐵路操作說明](../what-the-fun-car/README.md#railway) · [速度與路徑邏輯](../what-the-fun-car/scripts/alder_railway.gd#L58-L85) · [段位驗證程式](../what-the-fun-car/tests/railway_smoke.gd#L395-L425)

## 其他遊戲怎麼玩

### Trainz 行動版 · 滑桿選速度

在簡易 DCC 模式中，拖動畫面左下的滑桿。往上逐步前進加速，往下逐步倒車加速，拉回中央會減速停車。滑桿離中央越遠，列車行駛越快。DCC 調校文件把最高速、加速力和減速力列為不同參數，示例也用碼錶測量達到特定速度所需的時間。駕駛室模式則把方向、牽引、煞車分開操作。 [Trainz 行動駕駛手冊](https://wiki.trainzsimulator.com/wiki/Help:Mobile_Driver#Simple_Controls) · [DCC 調校文件](https://wiki.trainzsimulator.com/wiki/HowTo/Tune_a_DCC_EngineSpec)

### 電車でGO！！ · 多段操作與精準停車

大型機台用主控桿加減速。進站要兼顧到站時刻與停止位置，官方入門指南要求在停止標前後 5 公尺內停車，停下後會重播停靠畫面。《はしろう山手線》Switch 版在畫面上顯示距停止位置的距離，越接近零分數越高。手把可選逐段切換或直接輸入。DS《復活！昭和の山手線》的觸控主控桿也會顯示目前段位，牽引各段改變的是加速力。 [TAITO 大型機台入門](https://denshadego.net/AC/guide.html) · [任天堂 Switch 版玩法](https://www.nintendo.com/jp/topics/article/28118818-327c-425d-aaa6-9a94aca9d692) · [Square Enix DS 版操作 FAQ](https://support.jp.square-enix.com/faqarticle.php?id=1263&kid=56176&la=0&ret=main)

### SubwaySim 2 · 停定才可解鎖月台側車門

主選單可先進車型教學。時刻表模式選城市、車型、起站和班次，按路線逐站靠停，跑完看準點紀錄。柏林 HK 用 `A`／`D` 移動駕駛桿，`W`／`S` 調整預選速度。進站要煞停在標記附近，列車停在月台後才能解鎖月台那一側的門。手冊列出駛過月台後的兩個選擇，繼續到下一站辦理上下車，或換端駕駛回到錯過的月台。 [Aerosoft 手冊，第 32–40 頁](https://subwaysim-2.aerosoft.com/SubwaySim2_Manual_de_en.pdf)

### Train Sim World · 開門、等乘客、關門

VR: New York 的操作教學用車內按鈕開門，等乘客上車後再按一次關門。下一站有停止區與目標標記，越靠近標記停下，得到的 Action Points 越多。TSW2 的 Rush Hour 開發者另記錄了月台候車設計，列車到站前月台就已有乘客，候車者會分散在月台上。 [Dovetail VR: New York 操作指南](https://support.dovetailgames.com/hc/en-us/articles/28572859651218-How-to-get-started-with-Train-Sim-World-VR-New-York) · [Rush Hour 乘客開發訪談](https://live.trainsimworld.com/news/rush-hour-creating-passengers)

### Conduct THIS! · 送乘客到目的地賺硬幣

iPad 上點列車就能起停，點道岔會改變行車路線。玩家在關卡時間內把乘客送到目的地，並避開其他列車。運送乘客獲得硬幣，可解鎖新區域。發行商頁面描述的是關卡限時，未列出每位乘客的計時或單人硬幣金額。 [Northplay 的 App Store 說明](https://apps.apple.com/gb/app/conduct-this-train-action/id1151455384)

### OpenTTD 與 NIMBY Rails · 乘客狀態和結算

- **OpenTTD** 的 Cargodist 模式會替乘客指定目的地，讓乘客搭能送自己往目的地的車並在需要時轉乘。停站程式逐一處理車廂，同一車廂先卸載，之後的處理輪次才進入載入。運送收入依完成交付的數量、距離和車內運送時間等因素計算。 [Cargodist 手冊](https://wiki.openttd.org/en/Manual/Passenger%20and%20cargo%20distribution) · [OpenTTD 停站程式](https://github.com/OpenTTD/OpenTTD/blob/b6b3860ae9357252511218865defd360b19feae4/src/economy.cpp#L1645-L1717) · [運送收入手冊](https://wiki.openttd.org/en/Manual/Game%20Mechanics/Main%20Page#delivery-payment-rates)
- **NIMBY Rails** 由玩家安排站點和班次，乘客選擇可到達目的地的路線。2020 年開發日誌記錄過乘客始終留在車內的測試情況，最後由旅程超時計時器移除乘客，並退款補償。該紀錄未說明目前版本的超時門檻，以及移除是否等到下一次停站。 [Carlos Carrasco 開發日誌](https://carloscarrasco.com/nimby-rails-december-2020/)

## 對照 WTFC 的改版需求

| WTFC 要研究的玩法 | 可對照的例子 |
| --- | --- |
| 推桿力度選目標速度，車速緩緩跟上，增加可用段位 | Trainz DCC 的滑桿與漸進加減速，以及《電車でGO！！》的段位顯示與逐段輸入。兩者的桿位語意不同，低速能否細調需要在 WTFC 試開。 |
| 多站、停止線、排隊線，以及停定後車門須靠近排隊線 | 《電車でGO！！》提供停止標和容差，SubwaySim 2 提供月台側開門條件，TSW2 提供到站前已有人候車的例子。查到的來源未確認用車門與地面排隊線的距離來判定上車。 |
| 玩家開關車門，開門後先下後上 | Train Sim World VR 有玩家開門、等乘客和關門的節奏。OpenTTD 有同一車廂先卸後載的順序。 |
| 各有目的站、到站下車得 1 元、超時下車得 0 元 | OpenTTD 的目的地與交付結算、Conduct THIS! 的運送獎勵、NIMBY Rails 舊版開發日誌的車上超時，各對應一部分。每位乘客的 1 元／0 元是 WTFC 需求中的規則。 |

WTFC 仍待試玩的數值包括低速段位的間隔、加減速時間、車門對排隊線的容差，以及乘客的耐心時間。既有道岔可讓同一輪開往不同支線，停站順序與旅程超時需一起檢查。操作手感、停站和回饋的試玩檢查另見 [sakurai-skill 研究筆記](wtfc-train-sakurai-notes.md)。
