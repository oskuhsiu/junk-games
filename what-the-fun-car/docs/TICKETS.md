# What the Fun Car 工單樹

從產品根節點往下讀，每張票各自驗收。已結案母票下的新分支有各自的交付範圍。展開「設計與驗收」可查看操作與完成條件。含豁免的票保留原單核准略過的檢查。[可先開始的工作](PLAN.md#可先開始的工作) · [36 個設計方向](ROADMAP.md)

共 134 張，可領 29 張，待前置 31 張，已完成 74 張（含豁免 3 張）。進行中 0 張，暫緩 0 張，取消 0 張。

在遊戲目錄執行 `python3 tools/ticket_tree.py` 可讀取本機 aye 的最新樹，執行 `aye show <工單 ID>` 可查看完整工單與驗收紀錄。

## 產品與分支

- <a id="t-be1daa7beb9de7c98b65"></a>**What the Fun Car｜產品規格、核心擴充與延伸藍圖** · 已完成 · `t-be1daa7beb9de7c98b65`
  - <a id="t-8bc09e9ca9a6a7cc0361"></a>**WTFC｜E01–E36 延伸設計藍圖** · 已完成 · `t-8bc09e9ca9a6a7cc0361`
    - <a id="t-1b89257d6ba1b514d27c"></a>**WTFC E01／W02｜保存轉向與踏板設定** · 已完成 · `t-1b89257d6ba1b514d27c`
      - <a id="t-ea9ab4a7fe11e00ee141"></a>**WTFC｜橫向底邊超過 120° 才翻面並安裝試玩版** · 已完成 · `t-ea9ab4a7fe11e00ee141`
      - <a id="t-d99b91b200126e780a94"></a>**WTFC｜全車種及兩種賽事開放倒車** · 已完成 · `t-d99b91b200126e780a94`
      - <a id="t-b18439508251b06aa49d"></a>**WTFC 操控｜三級滑動油門與直接倒車** · 已完成 · `t-b18439508251b06aa49d`
    - <a id="t-2e88f495abab7bb4db04"></a>**WTFC E02｜車輛手感與地面物理** · 待前置 · P3 · 等待 [`t-508c93ebac4f730628be`](#t-508c93ebac4f730628be) · `t-2e88f495abab7bb4db04`
      - <a id="t-8feb166295eecd239b45"></a>**WTFC · 開放地圖低速前進與倒車滿舵迴轉** · 已完成 · `t-8feb166295eecd239b45`
      - <a id="t-f40fa725e8fdddb7582e"></a>**WTFC 操控｜高速轉彎點放煞車可甩尾** · 已完成 · `t-f40fa725e8fdddb7582e`
      - <a id="t-508c93ebac4f730628be"></a>**WTFC E02 原型｜比較皮卡的抓地與原廠調校** · 可領 · P3 · `t-508c93ebac4f730628be`

        <details><summary>設計與驗收</summary>

        在原廠 Rally Pickup 的單人無道具計時試跑同一個彎。原型只調整側向抓地，玩家可從車庫選擇兩組設定，結果標出所用調校。

        工作範圍涵蓋 `scripts/arcade_car.gd`、`scripts/game.gd`、`scripts/driving_hud.gd`、`tests/car_smoke.gd`。

        對應藍圖 E02.5。

        **驗收**

        - 固定入彎速度、點煞與反打序列，各跑三次。記錄兩組峰值側滑角及回正時間，抓地組峰值中位數比原廠低 15% 作為擴大試做的門檻。
        - 切換車款或模式會回到該車原有手感。原廠圈速與調校試跑各自保存，舊原廠最佳可讀回。
        - 在相同路段實際跑兩種調校，再重試與換車。記錄能否感到差異、五車滿舵迴轉回歸結果，以及採用或暫緩的結論。

        </details>

    - <a id="t-6a8c1f1f5210aaf43940"></a>**WTFC E03／W03｜車種與簡易外型・車隊及勤務** · 已完成 · `t-6a8c1f1f5210aaf43940`
      - <a id="t-53fe358c3d49781b5610"></a>**WTFC V01｜警用巡邏車・遊行前導** · 已完成 · `t-53fe358c3d49781b5610`
      - <a id="t-02ccd0b080bf3ebe3dea"></a>**WTFC V02｜消防泵浦車・碼頭消防** · 已完成 · `t-02ccd0b080bf3ebe3dea`
      - <a id="t-e18dacfe484e735607fc"></a>**WTFC V03｜救護車・平穩送院** · 已完成 · `t-e18dacfe484e735607fc`
      - <a id="t-c0b2ce959c1f2e214408"></a>**WTFC V04｜市區公車（巴士）・海灣末班車** · 已完成 · `t-c0b2ce959c1f2e214408`
      - <a id="t-2890fdda35c90a45abaa"></a>**WTFC V05｜箱式貨運車・碼頭配貨** · 已完成 · `t-2890fdda35c90a45abaa`
      - <a id="t-c98c971e3671773247e1"></a>**WTFC V06｜平板拖吊車・路邊拋錨** · 已完成 · `t-c98c971e3671773247e1`
      - <a id="t-4dcf068f76314a01d601"></a>**WTFC V07｜郵務投遞車・海岸投遞** · 已完成 · `t-4dcf068f76314a01d601`
      - <a id="t-cefa0b747fcdbb6b55b8"></a>**WTFC V08｜機場行李牽引車・末班機行李** · 已完成 · `t-cefa0b747fcdbb6b55b8`
      - <a id="t-2e94a24c57fb2f74dbda"></a>**WTFC V09｜垃圾收運車・巷弄收運** · 已完成 · `t-2e94a24c57fb2f74dbda`
      - <a id="t-0cec203c399de06c208c"></a>**WTFC V10｜道路清掃車・散場清掃** · 已完成 · `t-0cec203c399de06c208c`
      - <a id="t-f8ded60c7e0d61e76fdb"></a>**WTFC V11｜除雪車・開通接駁道** · 已完成 · `t-f8ded60c7e0d61e76fdb`
      - <a id="t-d95202132ea58f4e2577"></a>**WTFC V12｜高空作業車・點亮夜路** · 已完成 · `t-d95202132ea58f4e2577`
      - <a id="t-779cda79f0f6661db12e"></a>**WTFC V13｜壓路機・最後一層柏油** · 已完成 · `t-779cda79f0f6661db12e`
      - <a id="t-5fd81abaae0e10693629"></a>**WTFC V14｜伸縮臂吊車・卸船日** · 已完成 · `t-5fd81abaae0e10693629`
      - <a id="t-52c33af7eb00149fc833"></a>**WTFC V15｜混凝土預拌車・澆築看台** · 已完成 · `t-52c33af7eb00149fc833`
      - <a id="t-490de27f153e3e907f79"></a>**WTFC V16｜履帶挖土機・清出排水溝** · 已完成 · `t-490de27f153e3e907f79`
      - <a id="t-942ab0e1cb50ea03d027"></a>**WTFC V17｜堆高機・倉庫補架** · 已完成 · `t-942ab0e1cb50ea03d027`
      - <a id="t-e66994c5598926ef3a64"></a>**WTFC V18｜農用曳引機・播種日** · 已完成 · `t-e66994c5598926ef3a64`
      - <a id="t-cad036ba0c1da1ae191d"></a>**WTFC V19｜外景轉播車・海岸連線** · 已完成 · `t-cad036ba0c1da1ae191d`
      - <a id="t-c6a02be980c57d9faa60"></a>**WTFC V20｜履帶戰車・老車展演** · 已完成 · `t-c6a02be980c57d9faa60`
      - <a id="t-3b077f99e7f1a3bd25ba"></a>**WTFC C01｜乘用廂型車・港邊穿廊** · 已完成 · `t-3b077f99e7f1a3bd25ba`
      - <a id="t-a66311ddd17a89934fcb"></a>**WTFC C02｜家用休旅車・峽谷緩坡** · 已完成 · `t-a66311ddd17a89934fcb`
      - <a id="t-1f2bb5dc47fbe2fc5ddd"></a>**WTFC C03｜都會掀背車・市集窄巷** · 已完成 · `t-1f2bb5dc47fbe2fc5ddd`
      - <a id="t-ebb26af7f036ddab24cd"></a>**WTFC C04｜四門房車・海堤試煞** · 已完成 · `t-ebb26af7f036ddab24cd`
      - <a id="t-071aa631c8623f18cff8"></a>**WTFC 車隊｜驗收 20 份勤務、4 款民用車與三套警笛** · 已完成 · `t-071aa631c8623f18cff8`
      - <a id="t-61b5832ec54195b58aea"></a>**WTFC 車隊｜接單、作業、交班與勤務紀錄** · 已完成 · `t-61b5832ec54195b58aea`
      - <a id="t-e9fbc04105dd8e1c6687"></a>**WTFC 車隊｜三種緊急車警笛、側邊開關與音量** · 已完成（含豁免） · `t-e9fbc04105dd8e1c6687`
    - <a id="t-ff556f399ea2f9edf244"></a>**WTFC E04｜車庫、外型與塗裝** · 待前置 · P3 · 等待 [`t-0bb2306daa981cd68193`](#t-0bb2306daa981cd68193) · `t-ff556f399ea2f9edf244`
      - <a id="t-0bb2306daa981cd68193"></a>**WTFC E04｜在車庫轉看選中的車** · 可領 · P3 · `t-0bb2306daa981cd68193`

        <details><summary>設計與驗收</summary>

        從靜止車庫開啟展示，以單指或滑鼠水平拖曳繞車觀察。回正恢復起始角度，返回後保留車款、車色及外型。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/driving_hud.gd`、`tests/game_smoke.gd`。

        對應藍圖 E04.4。

        **驗收**

        - 能依序看到車頭、兩側和車尾。檢查 31 款載具的取景，留存小車、重車及飛機的完整外廓畫面。
        - 拖曳從展示區開始才生效。放開或返回後停止轉動，第二指點選單不會搶走第一指。
        - 換色後重新檢視、回車庫開賽並切換駕駛視角。比較車色、起跑位置與兩視角，展示動作不會寫入成績。

        </details>

    - <a id="t-ab0029e55970448e3b62"></a>**WTFC E05｜賽局流程與競賽規則** · 待前置 · P3 · 等待 [`t-8cf0403cc6594fcbe54e`](#t-8cf0403cc6594fcbe54e) · `t-ab0029e55970448e3b62`
      - <a id="t-d3a1d7dd7c084af04907"></a>**WTFC W04｜賽局流程與依規則分類的成績** · 已完成 · `t-d3a1d7dd7c084af04907`
      - <a id="t-8cf0403cc6594fcbe54e"></a>**WTFC E05｜跑完一場三圈純競速** · 可領 · P3 · `t-8cf0403cc6594fcbe54e`

        <details><summary>設計與驗收</summary>

        Time Trial 可選三圈純競速。兩圖沿用現有載具、對手數與難度。名次先比有效圈數，再比當圈進度，第三次有效過線才結算總時。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/circuit_opponent.gd`、`scripts/driving_hud.gd`、`tests/opponent_smoke.gd`。

        對應藍圖 E05.2。

        **驗收**

        - 單人及三名對手各實跑。前兩圈只推進圈數，最後顯示三個圈時、總時與名次。領先整圈的車排名在前。
        - 逆向、漏門或第二圈中途重生不能完成三圈。重試回到第一圈，對手與玩家同步重置。
        - 第二圈暫停再繼續，兩圖都能完賽。重開讀回新的三圈最佳，一圈、郵戳與道具項目仍讀到原成績。

        </details>

    - <a id="t-8850113f82b1ecdfab17"></a>**WTFC E06／W05｜選圖與第二條封閉賽道** · 已完成 · `t-8850113f82b1ecdfab17`
      - <a id="t-270f3447e051daf0fcf2"></a>**WTFC E06｜從終點反向跑完 Breakwater Bay** · 可領 · P3 · `t-270f3447e051daf0fcf2`

        <details><summary>設計與驗收</summary>

        在 Breakwater Bay 的原廠單人計時選反向路線。從同一起終點反向發車、小地圖反向引導，依反序檢查點完成一圈，結果可重試。

        工作範圍涵蓋 `scripts/racing_track.gd`、`scripts/game.gd`、`scripts/driving_hud.gd`、`tests/game_smoke.gd`。

        對應藍圖 E06.4。

        **驗收**

        - 選反向時車頭、路線引導與重生朝向一致。以實際油門及轉向跑過反序各門才能結算。
        - 以正向順序或漏一門過線都不計圈。重試與跌出賽道均回反向起點。
        - 以同車各跑一次正向與反向，重開後能分別讀回兩筆最佳。原郵戳及對手賽可從車庫照常進入。

        </details>

    - <a id="t-1d59440eb754c6d9942f"></a>**WTFC E07／W06｜可調難度的電腦賽車對手** · 已完成 · `t-1d59440eb754c6d9942f`
    - <a id="t-813ab96599c4f65cd4e8"></a>**WTFC E08／W07｜可切換的純競速與順風券賽** · 已完成 · `t-813ab96599c4f65cd4e8`
      - <a id="t-70bc795f1769bb9881c0"></a>**WTFC W07｜順風券的取得、使用與純競速規則** · 已完成 · `t-70bc795f1769bb9881c0`
    - <a id="t-5cbc89f2b2243b212129"></a>**WTFC E09／W08｜行車回饋與舒適度設定** · 已完成 · `t-5cbc89f2b2243b212129`
      - <a id="t-1528b9c8d4d68091f45b"></a>**WTFC 自由駕駛｜樹幹、磚牆與農舍倒塌的撞擊聲** · 已完成 · `t-1528b9c8d4d68091f45b`
      - <a id="t-621263b1f1c9ef62f1be"></a>**WTFC 自由駕駛｜聽出塑膠路錐、橡膠輪胎與折疊招牌** · 已完成 · `t-621263b1f1c9ef62f1be`
      - <a id="t-f14695e8facca9528fd9"></a>**WTFC 自由駕駛｜木箱與金屬油桶撞出不同聲音** · 已完成 · `t-f14695e8facca9528fd9`
    - <a id="t-1aa8c6bf1e5580067496"></a>**WTFC E10｜成績、分段與幽靈車** · 待前置 · P3 · 等待 [`t-e82f69c1e0041a29396a`](#t-e82f69c1e0041a29396a) · `t-1aa8c6bf1e5580067496`
      - <a id="t-425460e50271a8df34c2"></a>**WTFC E10｜在重試時追逐上一圈的幽靈車** · 可領 · P2 · `t-425460e50271a8df34c2`

        <details><summary>設計與驗收</summary>

        原廠單人、單圈、道具關閉的 Time Trial 可開啟「上一圈幽靈」。有效完圈後按重試，半透明車按賽局時間播放剛完成的圈。軌跡按每秒 20 筆保存時間、位置與旋轉，另記精確起終點。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/arcade_car.gd`、`scripts/driving_hud.gd`、`tests/game_smoke.gd`。

        對應藍圖 E10.3。

        **驗收**

        - 兩圖分別完成一圈後重試。幽靈在起點、中段與終點對得上採樣姿態及完賽秒數，暫停與繼續跟隨賽局時鐘。
        - 中途重試、漏檢查點或重生不會取代上一個有效圈。穿過幽靈時玩家速度、碰撞與計分皆不受影響。
        - 新有效圈取代上一圈。換圖或換車清除本局軌跡，關閉比較可照常跑圈。樣本包含路線、車款、規則與物理版本，供最佳圈保存使用。

        </details>

      - <a id="t-e82f69c1e0041a29396a"></a>**WTFC E10｜重開遊戲後挑戰個人最佳幽靈** · 待前置 · P2 · 等待 [`t-425460e50271a8df34c2`](#t-425460e50271a8df34c2) · `t-e82f69c1e0041a29396a`

        <details><summary>設計與驗收</summary>

        在同一組原廠計時設定選「個人最佳」。刷新最佳圈時把該圈時間與版本化姿態軌跡一併保存，重開遊戲後仍能追逐該車及該路線的最佳圈。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/driving_hud.gd`、`tests/game_smoke.gd`。

        對應藍圖 E10.1、E10.3。

        **驗收**

        - 存入有效快圈、再跑慢圈並重啟。慢圈可用於本局上一圈，個人最佳仍播放快圈至正確終點。
        - 舊存檔只有圈速、軌跡損毀或版本與車圖不符時，顯示幽靈不可用。既有圈速與分段仍可讀寫。
        - 用兩車兩圖交叉讀回隔離存檔。可讀的 JSON 含格式／物理版本、車款、路線、規則、圈時與按時間排列的位置和四元數，結果回看可使用同份資料。

        </details>

    - <a id="t-e66ed429a671933fe02e"></a>**WTFC E11｜教學、教練與駕駛輔助** · 待前置 · P3 · 等待 [`t-436df76495d23d240f3c`](#t-436df76495d23d240f3c) · `t-e66ed429a671933fe02e`
      - <a id="t-436df76495d23d240f3c"></a>**WTFC E11｜用雙手握持完成第一堂駕駛課** · 可領 · P2 · `t-436df76495d23d240f3c`

        <details><summary>設計與驗收</summary>

        從車庫進第一堂可重玩的駕駛課，在 Breakwater Bay 依序校準、踩 GO 到 20 km/h、維持 GO 同時踩 BRAKE 煞停、放開踏板後重新起步轉過標門。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/driving_hud.gd`、`scripts/racing_track.gd`、`tests/game_smoke.gd`。

        對應藍圖 E11.1。

        **驗收**

        - 每次只顯示當前目標。校準前後場景對地一致，同踩兩踏板可降至 1 km/h 以下，最後通過彎道門才出現完成畫面。
        - 未達速、只滑行至停或提前穿終點都留在當步。碰撞或錯過目標可從當步起點重練。
        - 從完成畫面再練及返回車庫開賽各一次。教學不寫正式圈速，雙手握持能獨立放開雙踏板並讀到步驟。

        </details>

    - <a id="t-016e22b114aa0b7ed0a9"></a>**WTFC E12｜技巧與短局挑戰** · 待前置 · P3 · 等待 [`t-8f852efc95adeffb81f5`](#t-8f852efc95adeffb81f5) · `t-016e22b114aa0b7ed0a9`
      - <a id="t-8f852efc95adeffb81f5"></a>**WTFC E12｜在四十五秒內累積有效甩尾分數** · 可領 · P3 · `t-8f852efc95adeffb81f5`

        <details><summary>設計與驗收</summary>

        在 Breakwater Bay 用皮卡挑戰 45 秒甩尾。車在路面範圍內、正向前進且側滑時才累積 100 × 甩尾強度 × 有效秒數，歸零結算並可重試。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/driving_hud.gd`、`scripts/arcade_car.gd`、`tests/game_smoke.gd`。

        對應藍圖 E12.2。

        **驗收**

        - 用正常點煞進入甩尾。接地、速度至少 30 km/h、側滑角絕對值 0.15–0.8 弧度且沿路線前進時加分，結果列整數分與有效秒數。
        - 原地打轉、倒車、離地、碰撞當步與路外側滑不加分。跌出場地以失敗結束並保留既有最佳。
        - 暫停會凍結倒數，重試清零。實跑得分、零分及失敗各一次，重啟能讀回獨立挑戰最佳與原郵戳成績。

        </details>

    - <a id="t-f9044442221a05de6754"></a>**WTFC E13｜杯賽、挑戰集與長期進度** · 待前置 · P3 · 等待 [`t-055dde065d8f107ff329`](#t-055dde065d8f107ff329) · `t-f9044442221a05de6754`
      - <a id="t-055dde065d8f107ff329"></a>**WTFC E13｜接續完成海岸與峽谷雙站杯** · 可領 · P3 · `t-055dde065d8f107ff329`

        <details><summary>設計與驗收</summary>

        雙站杯以同車先跑 Breakwater Bay、再跑 Red Mesa，各一圈單人純競速。本站可重試，確認前往下一站才保存杯賽進度，兩站用時相加。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/driving_hud.gd`、`tests/game_smoke.gd`。

        對應藍圖 E13.1。

        **驗收**

        - 完成第一站並確認後離開、重啟，會回到同車的第二站。完成杯賽會顯示兩站時間及相加總時。
        - 第一站漏門不能晉級，第二站中途離開只重跑第二站。重試不會把同站用時加兩次。
        - 用兩個賽程走完續杯與從頭重開，只有完整兩站才更新獨立杯賽成績。既有單圈最佳可讀回。

        </details>

    - <a id="t-9bd130a48076c68acb55"></a>**WTFC E14｜日夜、天氣與地面條件** · 待前置 · P4 · 等待 [`t-fc7de356b63a978e9461`](#t-fc7de356b63a978e9461) · `t-9bd130a48076c68acb55`
      - <a id="t-fc7de356b63a978e9461"></a>**WTFC E14 原型｜在固定薄霧中完成同一路段** · 可領 · P3 · `t-fc7de356b63a978e9461`

        <details><summary>設計與驗收</summary>

        在 Breakwater Bay 單人計時原型選固定薄霧，沿原路面與抓地跑完一圈。結果標示天候，Retry 留在同一條件。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/driving_hud.gd`、`tests/game_smoke.gd`。

        對應藍圖 E14.2、E14.4。

        **驗收**

        - 用同一載具和視角留下晴、霧在起跑、彎前、終點的畫面。兩種條件均能辨認下一個門、護欄及踏板。
        - 漏門不能完圈。回車庫再選郵戳或其他地圖，會回到該模式預設光照。試跑使用獨立結果。
        - 完整走查暫停、完圈及重試。以路線是否清楚、能否跑完與畫面差異決定保留哪些霧參數。

        </details>

    - <a id="t-74879746924baa26bdf6"></a>**WTFC E15｜動態路障與場景互動** · 待前置 · P4 · 等待 [`t-28b98d87df06b2f315ec`](#t-28b98d87df06b2f315ec) · `t-74879746924baa26bdf6`
      - <a id="t-0522a673baa4d50a88a7"></a>**WTFC 自由駕駛｜重型車達到撞毀門檻時可撞塌一棟果園農舍** · 已完成 · `t-0522a673baa4d50a88a7`
      - <a id="t-42cf430ebdefc09dc97e"></a>**WTFC 自由駕駛｜依撞擊力折斷招牌、撞碎果箱** · 已完成 · `t-42cf430ebdefc09dc97e`
      - <a id="t-4fd6ba5ca8fb771fd2be"></a>**WTFC 自由駕駛｜為路錐、油桶和輪胎設定各自的撞毀門檻** · 已完成 · `t-4fd6ba5ca8fb771fd2be`
      - <a id="t-ea58af0701cd7ad50c17"></a>**WTFC 自由駕駛｜三張地圖的房屋與樹木依撞擊力受損並保留殘骸** · 已完成 · `t-ea58af0701cd7ad50c17`
      - <a id="t-28b98d87df06b2f315ec"></a>**WTFC E15 原型｜看懂平交預警後等待列車離場** · 可領 · P3 · `t-28b98d87df06b2f315ec`

        <details><summary>設計與驗收</summary>

        在 Breakwater Bay 封閉賽道選一班平交事件。玩家接近時先有燈號及鈴聲預警，橫越區淨空才落閘，列車通過後重新開放。沿用既有列車外觀。

        工作範圍涵蓋 `scripts/racing_track.gd`、`scripts/game.gd`、`scripts/driving_hud.gd`、`tests/game_smoke.gd`。

        對應藍圖 E15.3。

        **驗收**

        - 正常操控抵達時可見至少 4 秒預警。落閘後一班列車在 6 秒內清空路面，玩家可等候、通過及完圈。
        - 車身仍在橫越區時維持預警，不落閘。靜音仍可看懂燈號。未選事件的賽道與客運鐵路照常運作。
        - 在預警、通過兩階段各暫停，再重試。確認計時凍結、每局只有一班，並以停等可讀性及是否能順利離場決定是否擴充。

        </details>

    - <a id="t-23b5880b11cd08c8e49c"></a>**WTFC E16｜點對點、山路與拉力** · 待前置 · P4 · 等待 [`t-daebfa5e07a4bbd98a42`](#t-daebfa5e07a4bbd98a42) · `t-23b5880b11cd08c8e49c`
      - <a id="t-daebfa5e07a4bbd98a42"></a>**WTFC E16｜沿柏油山路完成單向攻頂** · 可領 · P2 · `t-daebfa5e07a4bbd98a42`

        <details><summary>設計與驗收</summary>

        從 Port Alder 自由駕駛選擇皮卡山路攻頂，在 Alder Ridge 柏油岔口起跑。依序向上穿三道門，在觀景台整車入框、低於 2 km/h 停滿一秒才完賽。

        工作範圍涵蓋 `scripts/alder_ridge.gd`、`scripts/game.gd`、`scripts/driving_hud.gd`、`tests/port_alder_terrain_smoke.gd`。

        對應藍圖 E16.1。

        **驗收**

        - 實際開完既有髮夾上坡。結果顯示三段與總時，可重試或回探索。最佳按車與路線版本獨立保存。
        - 走碎石捷徑到終點、反向穿門、車頭單獨入框均不結算。漏門可回頭補，全毀或跌出則結束該次嘗試。
        - 暫停後續跑、從岔口重試，重啟讀回攻頂最佳。原自由駕駛與封閉賽道成績各自保留。

        </details>

    - <a id="t-4e674704b73251da4f19"></a>**WTFC E17｜越野與特殊地形** · 待前置 · P4 · 等待 [`t-c1727a5239621fa5621e`](#t-c1727a5239621fa5621e) · `t-4e674704b73251da4f19`
      - <a id="t-a0ec3e032cebc3d8ce2d"></a>**WTFC 自由駕駛｜從 Cannery Row 岔入可穿越的乾溪谷** · 已完成 · `t-a0ec3e032cebc3d8ce2d`
      - <a id="t-e10259124a7fc6a7f74e"></a>**WTFC 自由駕駛｜沿 Orchard Lane 開上果園緩丘再下坡** · 已完成 · `t-e10259124a7fc6a7f74e`
      - <a id="t-f4531626adc9187897ee"></a>**WTFC 自由駕駛｜沿海岸高地的髮夾彎與岩坡開上稜線** · 已完成 · `t-f4531626adc9187897ee`
      - <a id="t-c1727a5239621fa5621e"></a>**WTFC E17｜在草甸支線依序找到越野門** · 可領 · P3 · `t-c1727a5239621fa5621e`

        <details><summary>設計與驗收</summary>

        從 Pine Pass 自由駕駛進入皮卡草甸定向。沿既有支線和路肩尋找四道編號門，小地圖只指向下一門，末門停妥後顯示用時。

        工作範圍涵蓋 `scripts/backcountry_drive.gd`、`scripts/game.gd`、`scripts/driving_hud.gd`、`tests/free_drive_maps_smoke.gd`。

        對應藍圖 E17.5。

        **驗收**

        - 用正常駕駛輸入從 0/4 跑到 4/4。門跟隨地形，通過最後一門、在終點區低於 2 km/h 一秒才寫入這條路線的最佳。
        - 繞門、倒著過門與先跑第四門不推進。漏門可折返，全毀或換圖會清除當局進度。
        - 暫停凍結時間，重試回第一門。走完、重試、換圖與重啟後能分別讀到原自由探索及獨立挑戰的資料。

        </details>

    - <a id="t-89a9ed1498445ae3890e"></a>**WTFC E18｜自由駕駛、交通與開放區域** · 待前置 · P4 · 等待 [`t-0aa68f506d10746d0e0e`](#t-0aa68f506d10746d0e0e) · `t-89a9ed1498445ae3890e`
      - <a id="t-2b572ab5a069fe5cbdf2"></a>**WTFC E18.2 · Port Alder 自由駕駛城鎮、建物碰撞與可撞路物** · 已完成 · `t-2b572ab5a069fe5cbdf2`
      - <a id="t-c3dee46415f7b808f2d4"></a>**WTFC 自由駕駛｜從車庫選擇 Copper Basin 採石場與 Pine Pass 林道** · 已完成 · `t-c3dee46415f7b808f2d4`
      - <a id="t-0aa68f506d10746d0e0e"></a>**WTFC E18 原型｜在獨立小路口練習依燈通行** · 可領 · P4 · `t-0aa68f506d10746d0e0e`

        <details><summary>設計與驗收</summary>

        用一台 City Hatch 在獨立路口試開，橫向只放一台無接觸的交通展示車。固定綠 6 秒、黃 2 秒、紅 4 秒，越線後停在對側終點框看本次結果。

        工作範圍涵蓋 `scripts/racing_track.gd`、`scripts/game.gd`、`scripts/driving_hud.gd`、`tests/game_smoke.gd`。

        對應藍圖 E18.3。

        **驗收**

        - 綠燈越線能得到有效結果，紅燈時橫向車通過並離場。連跑十個循環仍只有一台橫向車。
        - 紅燈越線會記為無效。停在停止線前不受罰，反向越線不完成活動。
        - 實跑綠燈與紅燈各一次。暫停凍結相位，重試回初始相位。以燈號可讀性與車輛能否穩定離場決定是否接入自由駕駛地圖。

        </details>

    - <a id="t-60d84951f6918d7a1d69"></a>**WTFC E19｜特技場與玩具沙盒** · 待前置 · P4 · 等待 [`t-f74b7979f1823f4d6adc`](#t-f74b7979f1823f4d6adc) · `t-60d84951f6918d7a1d69`
      - <a id="t-f74b7979f1823f4d6adc"></a>**WTFC E19 原型｜從跳台落入指定區域並停穩** · 可領 · P4 · `t-f74b7979f1823f4d6adc`

        <details><summary>設計與驗收</summary>

        用單一皮卡、跳台及落點框驗證短跳。正常加速入坡，車輪離地、首次落在框內並停穩才算成功，結果可重試。

        工作範圍涵蓋 `scripts/road_trial.gd`、`scripts/game.gd`、`scripts/driving_hud.gd`、`tests/road_trial_smoke.gd`。

        對應藍圖 E19.1。

        **驗收**

        - 在 20、30、40 km/h 三個入坡速度留下接地變化、首次落點與結果，至少一組能連續兩次落框停妥。
        - 沿地面繞進框、首次落框外或跌出都不能得分。暫停保留當前階段，重試回固定起點。
        - 用兩個駕駛視角確認能看清坡頂與落點。依可重複成功與鏡頭可讀性決定是否製作特技場，試跑不寫圈速。

        </details>

    - <a id="t-071315f9e4d344f2fcb1"></a>**WTFC E20｜工作車與生活任務** · 待前置 · P4 · 等待 [`t-df23dcf05493d8809d33`](#t-df23dcf05493d8809d33) · `t-071315f9e4d344f2fcb1`
      - <a id="t-df23dcf05493d8809d33"></a>**WTFC E20｜先挖通排水再換車送走土料** · 可領 · P3 · `t-df23dcf05493d8809d33`

        <details><summary>設計與驗收</summary>

        在同一份單人勤務先用挖土機移除一處堵塞，收斗停妥後交班給箱式貨車，再裝料並送到交付框。用既有工作鍵完成兩車操作。

        工作範圍涵蓋 `scripts/works_duty.gd`、`scripts/game.gd`、`scripts/driving_hud.gd`、`tests/works_smoke.gd`。

        對應藍圖 E20.6。

        **驗收**

        - 第一車有效卸料後才可交班，第二車卸貨後才結算。列兩段時間、總時、錯誤作業次數，錯誤較少優先、同分比總時。
        - 空鏟、未收斗、移動中交班及格外交貨都留在當段。交班時清除按住的踏板，等待中的車保持靜止。
        - 走完交班、交付、重試及回車庫。重試還原兩車、貨物與堵塞，重啟能讀回接力成績及兩份原有單車勤務紀錄。

        </details>

    - <a id="t-8da270274e2f3db17886"></a>**WTFC E21｜追逐、競技場與戰車分支** · 待前置 · P4 · 等待 [`t-d78aac46500d3c2ec452`](#t-d78aac46500d3c2ec452) · `t-8da270274e2f3db17886`
      - <a id="t-d78aac46500d3c2ec452"></a>**WTFC E21 原型｜在封閉小場把旗帶回基地** · 可領 · P4 · `t-d78aac46500d3c2ec452`

        <details><summary>設計與驗收</summary>

        用封閉場地測試單人取旗。玩家在 90 秒內到旗區減速取旗、穿兩個回程門，再停入基地交旗。以車上旗標與場地辨認目前目標。

        工作範圍涵蓋 `scripts/racing_track.gd`、`scripts/game.gd`、`scripts/driving_hud.gd`、`tests/game_smoke.gd`。

        對應藍圖 E21.2。

        **驗收**

        - 低於 5 km/h 才能在旗區取旗。帶旗依序過門，在基地低於 2 km/h 交旗，顯示成功及剩餘時間。
        - 空手、漏門或基地外按交旗均不能結算，時間歸零則失敗。
        - 實際走查成功、逾時與重試。以玩家能否從場地及旗標辨認下一步決定是否延伸搶旗玩法，原賽事不計此成績。

        </details>

    - <a id="t-09840f55d16d192dc8f3"></a>**WTFC E22｜損傷、能源與維修策略** · 待前置 · P4 · 等待 [`t-841d4d905a2702abdf4f`](#t-841d4d905a2702abdf4f) · `t-09840f55d16d192dc8f3`
      - <a id="t-77009dc4fc05025da01e"></a>**WTFC 自由駕駛｜玩家車輛碰撞後受損、失去動力與停駛** · 已完成 · `t-77009dc4fc05025da01e`
        - <a id="t-e5343758de8e5775d0ee"></a>**WTFC 自由駕駛｜停駛時從車外拉遠檢視撞壞的車身** · 已完成 · `t-e5343758de8e5775d0ee`
      - <a id="t-841d4d905a2702abdf4f"></a>**WTFC E22 原型｜停進維修格修車並保留探索現場** · 可領 · P3 · `t-841d4d905a2702abdf4f`

        <details><summary>設計與驗收</summary>

        Port Alder 的 Family Sedan 可為本趟探索開啟維修格。車有部分損傷、整車停在格內時按工作鍵，三秒後恢復車身與動力，原先撞倒的樹與旅程里程仍在。

        工作範圍涵蓋 `scripts/arcade_car.gd`、`scripts/game.gd`、`scripts/driving_hud.gd`、`tests/wreck_view_smoke.gd`。

        對應藍圖 E22.2、E22.4。

        **驗收**

        - 先撞出部分車損並留下倒木，入格停至 1 km/h 以下修車。比對修前修後的損傷值、同輸入加速、里程及倒木姿態。
        - 無傷、全毀、跨框或行進中按鍵都不啟動。維修時鎖住車，暫停會凍結進度，取消維修可續駛。
        - 實際修好後續駛，再試全毀後 Restart 還原整圖。以能否單獨修車且保留場景，決定是否採用維修點。

        </details>

    - <a id="t-737b2467970a1e3f009b"></a>**WTFC E23｜特殊車輛機構與附屬物** · 待前置 · P4 · 等待 [`t-c4a383f4a0ee9792f761`](#t-c4a383f4a0ee9792f761) · `t-737b2467970a1e3f009b`
      - <a id="t-c4a383f4a0ee9792f761"></a>**WTFC E23 原型｜掛上一節行李車後倒入停車格** · 可領 · P4 · `t-c4a383f4a0ee9792f761`

        <details><summary>設計與驗收</summary>

        以機場行李牽引車掛上一節空車，先拉直到標線，再用既有倒車操作把拖車倒入 3 × 5 公尺格內，停妥並脫鉤。沿用現有幾何跟隨模型。

        工作範圍涵蓋 `scripts/haul_duty.gd`、`scripts/game.gd`、`scripts/driving_hud.gd`、`tests/haul_smoke.gd`。

        對應藍圖 E23.1、E23.5。

        **驗收**

        - 整節拖車四角入框且車速低於 1 km/h 才能交付，結果列用時與最大折角。
        - 掛鉤錯位、尚在移動、少走標線或車廂跨線都不算成功。折角超過 60° 結束本趟並可重試。
        - 以直退及輕反打各完成一次，記錄車廂是否跳位、重疊，以及原兩節行李勤務能否交付。據此決定沿用幾何模型或暫緩延伸。

        </details>

    - <a id="t-fe608f63edca565a5676"></a>**WTFC E24｜輪流、同地與區域多人** · 待前置 · P4 · 等待 [`t-1ed0b6c315ce0e032e66`](#t-1ed0b6c315ce0e032e66) · `t-fe608f63edca565a5676`
      - <a id="t-1ed0b6c315ce0e032e66"></a>**WTFC E24｜兩人輪流用同一台 iPad 比圈速** · 可領 · P3 · `t-1ed0b6c315ce0e032e66`

        <details><summary>設計與驗收</summary>

        兩人共用同一台 iPad，選定同車同圖的單人純競速條件，A 完圈後交機，B 從相同起點跑一圈。兩筆用時只屬於本輪。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/driving_hud.gd`、`tests/game_smoke.gd`。

        對應藍圖 E24.1。

        **驗收**

        - 以正常駕駛依序完成 A、B 兩圈。交機時車與時鐘暫停，兩人都完賽才顯示各自時間、勝者或並列。
        - 漏門不能提交，重試只重跑當前玩家。A 按住的油門在交機時清除，B 要重新按下才起步。
        - 再戰會重設兩筆時間。完成兩輪後離開並重開，原有單人紀錄逐筆可讀。

        </details>

    - <a id="t-e27ffebbd414224fed2c"></a>**WTFC E25｜網路競賽與合作** · 待前置 · P4 · 等待 [`t-1a723660587b9e8f249c`](#t-1a723660587b9e8f249c) · `t-e27ffebbd414224fed2c`
      - <a id="t-1a723660587b9e8f249c"></a>**WTFC E25 原型｜用兩個本機遊戲測試私人房間與完賽同步** · 可領 · P4 · `t-1a723660587b9e8f249c`

        <details><summary>設計與驗收</summary>

        以桌面兩個本機程序試跑兩席私人房。固定一車型、一圖、無道具，主持端判定兩車、過門與結果，另一端送駕駛輸入並顯示位置。雙方準備後開始一圈，會話資料只留在原型。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/driving_hud.gd`、`scripts/arcade_car.gd`、`tests/game_smoke.gd`。

        對應藍圖 E25.1、E25.3。

        **驗收**

        - 用本機回環位址實際加入、準備、發車、完賽與再賽三次。兩端看到相同過門順序、圈時和名次。
        - 房滿或版本不符時顯示原因。一端中途退出後，另一端五秒內看到本場中止且可離開，正式圈速檔保持原值。
        - 在零附加延遲及 100 ms 模擬延遲下量位置誤差和跳距。以三場皆完成、排序相同及零延遲時 p95 位置差小於一公尺，決定是否值得試區網。

        </details>

    - <a id="t-fefef75f456c1b685973"></a>**WTFC E26｜重播、攝影、觀戰與分享** · 待前置 · P3 · 等待 [`t-0e4f407df60e7edf85f7`](#t-0e4f407df60e7edf85f7)、[`t-bed194914f016c357874`](#t-bed194914f016c357874) · `t-fefef75f456c1b685973`
      - <a id="t-0e4f407df60e7edf85f7"></a>**WTFC E26｜暫停自由駕駛構圖後接著開** · 可領 · P3 · `t-0e4f407df60e7edf85f7`

        <details><summary>設計與驗收</summary>

        從 Port Alder 的暫停選單進入攝影，用單指拖曳繞車、雙指縮放，桌面可用滑鼠。可隱藏駕駛 HUD、保留返回鍵，離開攝影後從原暫停狀態繼續。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/driving_hud.gd`、`tests/free_drive_maps_smoke.gd`、`tools/capture_preview.gd`。

        對應藍圖 E26.2。

        **驗收**

        - 車移動時暫停，構圖兩秒。車身、保存的速度、里程與路物位置都維持不動，視野跟隨地球方向。
        - 攝影中操作油門、煞車或拖動不能驅車。放開手指或離開會結束構圖操作。
        - 從兩個駕駛視角各進出兩次。比較前中後畫面與速度，繼續時回到原視角及行駛方向。

        </details>

      - <a id="t-bed194914f016c357874"></a>**WTFC E26｜從結果回看最佳圈並拖曳時間軸** · 待前置 · P3 · 等待 [`t-e82f69c1e0041a29396a`](#t-e82f69c1e0041a29396a) · `t-bed194914f016c357874`

        <details><summary>設計與驗收</summary>

        單人原廠計時的結果頁可回看相同車圖與規則的個人最佳圈。沿用 E10 已存的時間與姿態，用第三人稱播放，可暫停、拖時間軸再回原結果。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/driving_hud.gd`、`tests/game_smoke.gd`、`tools/capture_preview.gd`。

        對應藍圖 E26.1。

        **驗收**

        - 先存快圈，再跑慢圈。從慢圈結果點回看，0%、50%、100% 的時間與姿態要對得上快圈。
        - 沒有相符軌跡、檔案損毀或版本不同時顯示無法回看，仍可重試或離開。拖過終點停在最後一幀。
        - 連續回看並返回兩次，比對原結果、分段、最佳時間及存檔內容。Retry 仍能從正式起點出發。

        </details>

    - <a id="t-2b123280730dea4f98c7"></a>**WTFC E27｜賽道與挑戰編輯器** · 待前置 · P4 · 等待 [`t-866632443e8d809afa0a`](#t-866632443e8d809afa0a) · `t-2b123280730dea4f98c7`
      - <a id="t-866632443e8d809afa0a"></a>**WTFC E27 原型｜編排三座郵戳門並試跑** · 可領 · P4 · `t-866632443e8d809afa0a`

        <details><summary>設計與驗收</summary>

        在開發用的 Breakwater Bay 俯視圖放三座郵戳門，調整道路進度與車道。儲存一份有版本的本機草稿，直接試跑一圈並回到原草稿繼續編輯。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/driving_hud.gd`、`scripts/stamp_gates.gd`、`tests/game_smoke.gd`。

        對應藍圖 E27.4、E27.5。

        **驗收**

        - 配置、重開原型並讀回三座門。試跑收齊 3/3 後返回，三組位置與車道相同。
        - 少於三門、重疊、離起終點或相鄰門不足 25 公尺，均顯示有問題的門並停留在編輯畫面。
        - 各以滑鼠及觸控走通編輯、試跑、返回、再改。保留正式三門及原紀錄，依兩種輸入能否完成決定是否擴充編輯器。

        </details>

    - <a id="t-81398132ce023ebc0be2"></a>**WTFC E28｜模組、內容包與玩家匯入** · 待前置 · P4 · 等待 [`t-4a82d509c5efdf6a00e0`](#t-4a82d509c5efdf6a00e0) · `t-81398132ce023ebc0be2`
      - <a id="t-4a82d509c5efdf6a00e0"></a>**WTFC E28 原型｜預覽並套用一個本機純資料車色包** · 可領 · P4 · `t-4a82d509c5efdf6a00e0`

        <details><summary>設計與驗收</summary>

        在開發版車庫選本機 JSON 車色包，預覽作者、來源、授權與皮卡外觀，啟用後可實際試跑。停用會還原原車色，這次啟用限本次遊戲。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/driving_hud.gd`、`scripts/arcade_car.gd`、`tests/game_smoke.gd`。

        對應藍圖 E28.2、E28.3、E28.4。

        **驗收**

        - 以一份有效套件讀入版本、套件 ID、作者、來源、授權、內建車型及六位色碼。預覽與出車顏色相符。
        - 錯版、欄位不全、重複 ID 或不支援的車型與色碼要指明錯誤，既有選色及原始檔保留。
        - 跑完啟用、試車、停用及重開。以測試包是否能完整走通決定保留格式或修訂，另記玩家在 iPad 取得套件仍需驗證的部分。

        </details>

    - <a id="t-8244c4af7d30d44477ec"></a>**WTFC E29｜種子、程序路線與事件組合** · 待前置 · P4 · 等待 [`t-6f31a73107c79c6e5787`](#t-6f31a73107c79c6e5787) · `t-8244c4af7d30d44477ec`
      - <a id="t-6f31a73107c79c6e5787"></a>**WTFC E29 原型｜輸入相同種子重建同一條集章挑戰** · 可領 · P4 · `t-6f31a73107c79c6e5787`

        <details><summary>設計與驗收</summary>

        在 Breakwater Bay 種子郵戳原型輸入 0–999999 的整數。從三段已知可行駛路面各選一組門位與車道，顯示種子及生成器版本，讓玩家試跑及用同一組重試。

        工作範圍涵蓋 `scripts/stamp_gates.gd`、`scripts/game.gd`、`scripts/driving_hud.gd`、`tests/game_smoke.gd`。

        對應藍圖 E29.2、E29.4。

        **驗收**

        - 同一種子和版本在兩次啟動產生相同三門。0、1、999999 中至少兩組有不同配置。
        - 無效輸入留在編輯頁。生成的三門須在路內且順序遞增，距起終點、相鄰門均至少 25 公尺。
        - 檢查固定 100 個種子，實際駕駛其中十組收齊郵戳。依通行率、可重現性與正式郵戳紀錄隔離結果決定是否擴大。

        </details>

    - <a id="t-d126c58d682f14d3428f"></a>**WTFC E30｜美術、音樂、幽默與主題** · 待前置 · P3 · 等待 [`t-ecb5d553c33b41af3324`](#t-ecb5d553c33b41af3324) · `t-d126c58d682f14d3428f`
      - <a id="t-19e4d7a5eabb65c4a283"></a>**WTFC E30.3｜車庫與行車主題曲、可選的動態配樂** · 已完成 · `t-19e4d7a5eabb65c4a283`
      - <a id="t-5d766be2c74ca5aa7e30"></a>**WTFC E30.3｜可辨識的引擎家族與三張自由駕駛地圖的環境聲** · 已完成 · `t-5d766be2c74ca5aa7e30`
      - <a id="t-ecb5d553c33b41af3324"></a>**WTFC E30｜路過市集聽見一段帶字的地方電台插曲** · 可領 · P3 · `t-ecb5d553c33b41af3324`

        <details><summary>設計與驗收</summary>

        在 Port Alder 駛入市集指示牌 25 公尺內，播放一次原創短台呼，並顯示一則八秒的地方失物招領字幕。靜音時仍可讀字幕，玩家可繼續駕駛。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/driving_hud.gd`、`scripts/race_audio.gd`、`tests/free_drive_maps_smoke.gd`。

        對應藍圖 E30.5。

        **驗收**

        - 從圈外駛入會播放台呼及顯示兩行字幕，逐一確認道路、地圖與踏板仍清楚可見。
        - 同局離開再進不重播。暫停時凍結音訊位置及字幕秒數，繼續後接原處。
        - 換圖或回車庫立即清除事件，Restart 後能重新觸發。比對開聲與靜音，並於原車庫及道路確認配樂可播放。

        </details>

    - <a id="t-a774a4eb51613093763d"></a>**WTFC E31｜無障礙、舒適度與介面** · 待前置 · P3 · 等待 [`t-4efec11f6d4fefdacb51`](#t-4efec11f6d4fefdacb51) · `t-a774a4eb51613093763d`
      - <a id="t-4efec11f6d4fefdacb51"></a>**WTFC E31｜用大字儀表讀取車速、圈時與分段** · 可領 · P2 · `t-4efec11f6d4fefdacb51`

        <details><summary>設計與驗收</summary>

        在 Settings 的 Comfort 頁選標準或大字儀表。大字以 125% 顯示賽車的車速、分段及圈時，優先排開儀表、小地圖和雙踏板。Apply 才儲存。

        工作範圍涵蓋 `scripts/driving_preferences.gd`、`scripts/driving_hud.gd`、`scripts/game.gd`、`tests/game_smoke.gd`。

        對應藍圖 E31.2。

        **驗收**

        - 在 1024 × 768 與 1180 × 820 橫向視窗，用三位數車速、最長分段差值檢查兩種字級。完整數字可讀，按鍵與地圖各自可用。
        - 編輯後取消會回到原大小。行駛中翻到另一長邊，兩指仍可獨立踩放，持續按住的踏板遵從既有翻面規則。
        - Apply 並重啟會保留字級，Defaults 還原標準。保存兩種尺寸在賽道兩視角的對照畫面，原圈時分類維持一致。

        </details>

    - <a id="t-9c9463001e6758f8a080"></a>**WTFC E32｜本機檔案、設定與生命週期** · 待前置 · P3 · 等待 [`t-c48e5c482fb18c5a56fb`](#t-c48e5c482fb18c5a56fb) · `t-9c9463001e6758f8a080`
      - <a id="t-c48e5c482fb18c5a56fb"></a>**WTFC E32｜切回遊戲後從暫停的圈繼續** · 可領 · P2 · `t-c48e5c482fb18c5a56fb`

        <details><summary>設計與驗收</summary>

        在計時賽與自由駕駛中切到其他 App，回來時停在既有暫停畫面。時鐘、物理與持續音效凍結，回前景後由玩家按 Resume，用新觸控繼續。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/driving_hud.gd`、`scripts/race_audio.gd`、`tests/game_smoke.gd`。

        對應藍圖 E32.3。

        **驗收**

        - 賽車中按住油門切背景再回來，圈時、檢查點、車輛位置及保存的速度與離開時相同。Resume 後才繼續。
        - 原本已暫停、正在車庫、或連續收到失焦與背景通知時，不能自動恢復、重啟倒數或寫一次額外成績。
        - 在 iPad Simulator 從系統切走與切回各兩次，覆蓋單圈及自由駕駛。驗證放手後油門為零、配樂不疊播、完圈及重開能讀回正式成績。

        </details>

    - <a id="t-0848e920b6c15313ec6b"></a>**WTFC E33／W09｜實機 iPad 內容與效能預算** · 已完成（含豁免） · `t-0848e920b6c15313ec6b`
    - <a id="t-2ccf4d92c9e3d0f91299"></a>**WTFC E34｜其他平台、控制器與配件** · 待前置 · P4 · 等待 [`t-eed4d5795f12e2563d64`](#t-eed4d5795f12e2563d64) · `t-2ccf4d92c9e3d0f91299`
      - <a id="t-eed4d5795f12e2563d64"></a>**WTFC E34 原型｜用桌面手把完成一趟自由駕駛** · 可領 · P4 · `t-eed4d5795f12e2563d64`

        <details><summary>設計與驗收</summary>

        在桌面標準手把原型以左搖桿轉向、右扳機加速、左扳機煞車。沿用既有動作與 Port Alder 自由駕駛，兩扳機同按以煞車優先。

        工作範圍涵蓋 `scripts/game.gd`、`scripts/motion_controls.gd`、`scripts/driving_hud.gd`、`tests/motion_smoke.gd`。

        對應藍圖 E34.3。

        **驗收**

        - 從車庫進入 Port Alder，模擬標準手把軸的中立、半程與滿程。左右轉向方向正確，扳機放開歸零，車能駛出、轉彎與煞停。
        - 在已按油門時拔除手把或讓視窗失焦，舊輸入會釋放。更換輸入後鍵盤能接手，iPad 重力對齊與踏板仍按既有規則工作。
        - 留存事件軸值與車輛反應。若能接到實體手把，另記型號及扳機實測；否則結論僅涵蓋事件映射。據兩者的證據決定是否列入硬體支援。

        </details>

    - <a id="t-daadb5ecc55bf834ac4b"></a>**WTFC E35／W01｜驗證可再散布的車輛與地圖素材** · 已完成 · `t-daadb5ecc55bf834ac4b`
    - <a id="t-47b9cfbc76159a98c5dd"></a>**WTFC E36｜驗證工具、平衡與除錯場景** · 待前置 · P3 · 等待 [`t-7b839049bbfadf7ba142`](#t-7b839049bbfadf7ba142) · `t-47b9cfbc76159a98c5dd`
      - <a id="t-27401edc0370d92e3d0e"></a>**WTFC diagnostics — Scope accelerated-headless audio shutdown warnings** · 已完成 · `t-27401edc0370d92e3d0e`
      - <a id="t-7b839049bbfadf7ba142"></a>**WTFC E36｜錄下並回放一次翻面與校準** · 可領 · P3 · `t-7b839049bbfadf7ba142`

        <details><summary>設計與驗收</summary>

        除錯時將一小段依時間排列的重力向量、取樣座標系與校準動作存為本機資料。從現有 motion smoke 入口回放，逐樣本比較場景角、轉向值與目前底邊。

        工作範圍涵蓋 `scripts/motion_controls.gd`、`tests/motion_smoke.gd`。

        對應藍圖 E36.2。

        **驗收**

        - 固定一段經過 120°、121°、回到 60° 以下與平放的軌跡。兩次回放得到相同翻面樣本與校準後轉向，角度誤差在既有測試容差內。
        - 平放保持上一有效場景角，校準只改轉向。錯誤格式或倒序時間標明樣本位置並使測試退出失敗。
        - 修改一筆預期底邊，回放可定位第一個不符樣本並以非零退出。回放結束後檢查一般遊戲沒有寫入玩家紀錄或自動匯出感測資料。

        </details>

  - <a id="t-4bfde58017f45bc8d9ec"></a>**WTFC 0.1 — Integrate and accept the first playable** · 已完成 · `t-4bfde58017f45bc8d9ec`
    - <a id="t-253642ea0dd807d0428d"></a>**WTFC 0.1 — Validate physical iPad gravity, grip and driving feel** · 已完成（含豁免） · `t-253642ea0dd807d0428d`
    - <a id="t-6866eeb8c6814bc597df"></a>**WTFC 0.1 — Add a reproducible iPad Simulator build** · 已完成 · `t-6866eeb8c6814bc597df`
    - <a id="t-6941ce1ab7239d9b764a"></a>**WTFC 0.1 — Validate native iPad Simulator launch and interaction** · 已完成 · `t-6941ce1ab7239d9b764a`
    - <a id="t-7a09df20962774a2b6c2"></a>**WTFC 0.1 — Record the implemented desktop baseline** · 已完成 · `t-7a09df20962774a2b6c2`
    - <a id="t-074b23d289a083e22415"></a>**WTFC 0.1 — Enable verified native Simulator interaction** · 已完成 · `t-074b23d289a083e22415`
  - <a id="t-70c95fe14a45b7947738"></a>**WTFC expansion — Integrate vehicle,map,AI and item-race regression** · 已完成 · `t-70c95fe14a45b7947738`
  - <a id="t-9ed819360580bf3e2949"></a>**Postcard Rally — coastal and mesa race edition with playable stamp routes** · 已完成 · `t-9ed819360580bf3e2949`
  - <a id="t-49317e265ae56a1531f9"></a>**WTFC — Alder Vale Railway · drive a scenic train and work the points** · 已完成 · `t-49317e265ae56a1531f9`
  - <a id="t-7024e2368c490d2e3a2f"></a>**What the Fun Car 飛機模式：體感飛越 Port Alder** · 已完成 · `t-7024e2368c490d2e3a2f`
    - <a id="t-6f0707173f178d405028"></a>**WTFC 飛行｜可操控的海鷗、鴿子與老鷹，支援拍翅和滑翔** · 已完成 · `t-6f0707173f178d405028`
    - <a id="t-7ba371ed309100537f4d"></a>**WTFC 飛行｜新增雙翼機、雙發渦槳客機與噴射客機** · 已完成 · `t-7ba371ed309100537f4d`
    - <a id="t-d5b54840261a1f623184"></a>**WTFC 飛行｜修正 Port Alder 遠處草地與跑道閃爍** · 已完成 · `t-d5b54840261a1f623184`
    - <a id="t-59fcd70af4e0d677aee1"></a>**WTFC 飛行實機｜實機握持驗證載具與飛鳥的俯仰、轉向和置中** · 待前置 · P3 · 等待玩家與可執行該版遊戲的實體 iPad 安排握持試玩場次。 · `t-59fcd70af4e0d677aee1`

      <details><summary>設計與驗收</summary>

      在安排好的實機握持場次，從 Garage → Fly 各選一架飛機和一種鳥。以持平、仰俯及左右傾斜操控，重新置中，檢查碰地重生後是否仍以同一握姿平飛。

      工作範圍涵蓋 `scripts/airplane_flight.gd`、`scripts/motion_controls.gd`、`docs/verification.md`。

      對應產品規格「Flying over Port Alder」。原始飛行票與地表顯示修正已分別保存注入姿態和實機畫面的證據。

      **驗收**

      - 記錄 iPad 型號、版本、起始握姿與連續輸入畫面。分別觀察抬頭、俯衝、雙向轉彎及鳥從拍翅轉滑翔。
      - 近乎平放後重新置中，檢查是否突然反轉或持續偏航。若異常，記錄發生的姿勢、所選載具與恢復方式。
      - 暫停、繼續、碰地重生後回車庫開車。實機手持觀察與既有注入姿態／原生啟動證據分別列出。

      </details>


<details><summary>所有前置依賴，含已滿足項目</summary>

箭頭左側的工作需要右側工單先完成。

- [`t-be1daa7beb9de7c98b65`](#t-be1daa7beb9de7c98b65) ← [`t-70c95fe14a45b7947738`](#t-70c95fe14a45b7947738)
- [`t-1b89257d6ba1b514d27c`](#t-1b89257d6ba1b514d27c) ← [`t-4bfde58017f45bc8d9ec`](#t-4bfde58017f45bc8d9ec)
- [`t-2e88f495abab7bb4db04`](#t-2e88f495abab7bb4db04) ← [`t-508c93ebac4f730628be`](#t-508c93ebac4f730628be)
- [`t-6a8c1f1f5210aaf43940`](#t-6a8c1f1f5210aaf43940) ← [`t-4bfde58017f45bc8d9ec`](#t-4bfde58017f45bc8d9ec)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-53fe358c3d49781b5610`](#t-53fe358c3d49781b5610) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)、[`t-e9fbc04105dd8e1c6687`](#t-e9fbc04105dd8e1c6687)
- [`t-02ccd0b080bf3ebe3dea`](#t-02ccd0b080bf3ebe3dea) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)、[`t-e9fbc04105dd8e1c6687`](#t-e9fbc04105dd8e1c6687)
- [`t-e18dacfe484e735607fc`](#t-e18dacfe484e735607fc) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)、[`t-e9fbc04105dd8e1c6687`](#t-e9fbc04105dd8e1c6687)
- [`t-c0b2ce959c1f2e214408`](#t-c0b2ce959c1f2e214408) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-2890fdda35c90a45abaa`](#t-2890fdda35c90a45abaa) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-c98c971e3671773247e1`](#t-c98c971e3671773247e1) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-4dcf068f76314a01d601`](#t-4dcf068f76314a01d601) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-cefa0b747fcdbb6b55b8`](#t-cefa0b747fcdbb6b55b8) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-2e94a24c57fb2f74dbda`](#t-2e94a24c57fb2f74dbda) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-0cec203c399de06c208c`](#t-0cec203c399de06c208c) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-f8ded60c7e0d61e76fdb`](#t-f8ded60c7e0d61e76fdb) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-d95202132ea58f4e2577`](#t-d95202132ea58f4e2577) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-779cda79f0f6661db12e`](#t-779cda79f0f6661db12e) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-5fd81abaae0e10693629`](#t-5fd81abaae0e10693629) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-52c33af7eb00149fc833`](#t-52c33af7eb00149fc833) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-490de27f153e3e907f79`](#t-490de27f153e3e907f79) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-942ab0e1cb50ea03d027`](#t-942ab0e1cb50ea03d027) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-e66994c5598926ef3a64`](#t-e66994c5598926ef3a64) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-cad036ba0c1da1ae191d`](#t-cad036ba0c1da1ae191d) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-c6a02be980c57d9faa60`](#t-c6a02be980c57d9faa60) ← [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-3b077f99e7f1a3bd25ba`](#t-3b077f99e7f1a3bd25ba) ← [`t-d3a1d7dd7c084af04907`](#t-d3a1d7dd7c084af04907)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-a66311ddd17a89934fcb`](#t-a66311ddd17a89934fcb) ← [`t-d3a1d7dd7c084af04907`](#t-d3a1d7dd7c084af04907)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-1f2bb5dc47fbe2fc5ddd`](#t-1f2bb5dc47fbe2fc5ddd) ← [`t-d3a1d7dd7c084af04907`](#t-d3a1d7dd7c084af04907)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-ebb26af7f036ddab24cd`](#t-ebb26af7f036ddab24cd) ← [`t-d3a1d7dd7c084af04907`](#t-d3a1d7dd7c084af04907)、[`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b)
- [`t-071aa631c8623f18cff8`](#t-071aa631c8623f18cff8) ← [`t-02ccd0b080bf3ebe3dea`](#t-02ccd0b080bf3ebe3dea)、[`t-0cec203c399de06c208c`](#t-0cec203c399de06c208c)、[`t-1f2bb5dc47fbe2fc5ddd`](#t-1f2bb5dc47fbe2fc5ddd)、[`t-2890fdda35c90a45abaa`](#t-2890fdda35c90a45abaa)、[`t-2e94a24c57fb2f74dbda`](#t-2e94a24c57fb2f74dbda)、[`t-3b077f99e7f1a3bd25ba`](#t-3b077f99e7f1a3bd25ba)、[`t-490de27f153e3e907f79`](#t-490de27f153e3e907f79)、[`t-4dcf068f76314a01d601`](#t-4dcf068f76314a01d601)、[`t-52c33af7eb00149fc833`](#t-52c33af7eb00149fc833)、[`t-53fe358c3d49781b5610`](#t-53fe358c3d49781b5610)、[`t-5fd81abaae0e10693629`](#t-5fd81abaae0e10693629)、[`t-779cda79f0f6661db12e`](#t-779cda79f0f6661db12e)、[`t-942ab0e1cb50ea03d027`](#t-942ab0e1cb50ea03d027)、[`t-a66311ddd17a89934fcb`](#t-a66311ddd17a89934fcb)、[`t-c0b2ce959c1f2e214408`](#t-c0b2ce959c1f2e214408)、[`t-c6a02be980c57d9faa60`](#t-c6a02be980c57d9faa60)、[`t-c98c971e3671773247e1`](#t-c98c971e3671773247e1)、[`t-cad036ba0c1da1ae191d`](#t-cad036ba0c1da1ae191d)、[`t-cefa0b747fcdbb6b55b8`](#t-cefa0b747fcdbb6b55b8)、[`t-d95202132ea58f4e2577`](#t-d95202132ea58f4e2577)、[`t-e18dacfe484e735607fc`](#t-e18dacfe484e735607fc)、[`t-e66994c5598926ef3a64`](#t-e66994c5598926ef3a64)、[`t-ebb26af7f036ddab24cd`](#t-ebb26af7f036ddab24cd)、[`t-f8ded60c7e0d61e76fdb`](#t-f8ded60c7e0d61e76fdb)
- [`t-61b5832ec54195b58aea`](#t-61b5832ec54195b58aea) ← [`t-d3a1d7dd7c084af04907`](#t-d3a1d7dd7c084af04907)
- [`t-ff556f399ea2f9edf244`](#t-ff556f399ea2f9edf244) ← [`t-0bb2306daa981cd68193`](#t-0bb2306daa981cd68193)
- [`t-ab0029e55970448e3b62`](#t-ab0029e55970448e3b62) ← [`t-8cf0403cc6594fcbe54e`](#t-8cf0403cc6594fcbe54e)
- [`t-d3a1d7dd7c084af04907`](#t-d3a1d7dd7c084af04907) ← [`t-4bfde58017f45bc8d9ec`](#t-4bfde58017f45bc8d9ec)
- [`t-8850113f82b1ecdfab17`](#t-8850113f82b1ecdfab17) ← [`t-4bfde58017f45bc8d9ec`](#t-4bfde58017f45bc8d9ec)
- [`t-1d59440eb754c6d9942f`](#t-1d59440eb754c6d9942f) ← [`t-4bfde58017f45bc8d9ec`](#t-4bfde58017f45bc8d9ec)
- [`t-813ab96599c4f65cd4e8`](#t-813ab96599c4f65cd4e8) ← [`t-1d59440eb754c6d9942f`](#t-1d59440eb754c6d9942f)、[`t-70bc795f1769bb9881c0`](#t-70bc795f1769bb9881c0)
- [`t-70bc795f1769bb9881c0`](#t-70bc795f1769bb9881c0) ← [`t-4bfde58017f45bc8d9ec`](#t-4bfde58017f45bc8d9ec)
- [`t-5cbc89f2b2243b212129`](#t-5cbc89f2b2243b212129) ← [`t-1b89257d6ba1b514d27c`](#t-1b89257d6ba1b514d27c)
- [`t-1528b9c8d4d68091f45b`](#t-1528b9c8d4d68091f45b) ← [`t-f14695e8facca9528fd9`](#t-f14695e8facca9528fd9)
- [`t-621263b1f1c9ef62f1be`](#t-621263b1f1c9ef62f1be) ← [`t-f14695e8facca9528fd9`](#t-f14695e8facca9528fd9)
- [`t-1aa8c6bf1e5580067496`](#t-1aa8c6bf1e5580067496) ← [`t-e82f69c1e0041a29396a`](#t-e82f69c1e0041a29396a)
- [`t-e82f69c1e0041a29396a`](#t-e82f69c1e0041a29396a) ← [`t-425460e50271a8df34c2`](#t-425460e50271a8df34c2)
- [`t-e66ed429a671933fe02e`](#t-e66ed429a671933fe02e) ← [`t-436df76495d23d240f3c`](#t-436df76495d23d240f3c)
- [`t-016e22b114aa0b7ed0a9`](#t-016e22b114aa0b7ed0a9) ← [`t-8f852efc95adeffb81f5`](#t-8f852efc95adeffb81f5)
- [`t-f9044442221a05de6754`](#t-f9044442221a05de6754) ← [`t-055dde065d8f107ff329`](#t-055dde065d8f107ff329)
- [`t-9bd130a48076c68acb55`](#t-9bd130a48076c68acb55) ← [`t-fc7de356b63a978e9461`](#t-fc7de356b63a978e9461)
- [`t-74879746924baa26bdf6`](#t-74879746924baa26bdf6) ← [`t-28b98d87df06b2f315ec`](#t-28b98d87df06b2f315ec)
- [`t-0522a673baa4d50a88a7`](#t-0522a673baa4d50a88a7) ← [`t-42cf430ebdefc09dc97e`](#t-42cf430ebdefc09dc97e)
- [`t-4fd6ba5ca8fb771fd2be`](#t-4fd6ba5ca8fb771fd2be) ← [`t-42cf430ebdefc09dc97e`](#t-42cf430ebdefc09dc97e)
- [`t-23b5880b11cd08c8e49c`](#t-23b5880b11cd08c8e49c) ← [`t-daebfa5e07a4bbd98a42`](#t-daebfa5e07a4bbd98a42)
- [`t-4e674704b73251da4f19`](#t-4e674704b73251da4f19) ← [`t-c1727a5239621fa5621e`](#t-c1727a5239621fa5621e)
- [`t-a0ec3e032cebc3d8ce2d`](#t-a0ec3e032cebc3d8ce2d) ← [`t-e10259124a7fc6a7f74e`](#t-e10259124a7fc6a7f74e)
- [`t-f4531626adc9187897ee`](#t-f4531626adc9187897ee) ← [`t-e10259124a7fc6a7f74e`](#t-e10259124a7fc6a7f74e)
- [`t-89a9ed1498445ae3890e`](#t-89a9ed1498445ae3890e) ← [`t-0aa68f506d10746d0e0e`](#t-0aa68f506d10746d0e0e)
- [`t-60d84951f6918d7a1d69`](#t-60d84951f6918d7a1d69) ← [`t-f74b7979f1823f4d6adc`](#t-f74b7979f1823f4d6adc)
- [`t-071315f9e4d344f2fcb1`](#t-071315f9e4d344f2fcb1) ← [`t-df23dcf05493d8809d33`](#t-df23dcf05493d8809d33)
- [`t-8da270274e2f3db17886`](#t-8da270274e2f3db17886) ← [`t-d78aac46500d3c2ec452`](#t-d78aac46500d3c2ec452)
- [`t-09840f55d16d192dc8f3`](#t-09840f55d16d192dc8f3) ← [`t-841d4d905a2702abdf4f`](#t-841d4d905a2702abdf4f)
- [`t-77009dc4fc05025da01e`](#t-77009dc4fc05025da01e) ← [`t-42cf430ebdefc09dc97e`](#t-42cf430ebdefc09dc97e)
- [`t-e5343758de8e5775d0ee`](#t-e5343758de8e5775d0ee) ← [`t-77009dc4fc05025da01e`](#t-77009dc4fc05025da01e)
- [`t-737b2467970a1e3f009b`](#t-737b2467970a1e3f009b) ← [`t-c4a383f4a0ee9792f761`](#t-c4a383f4a0ee9792f761)
- [`t-fe608f63edca565a5676`](#t-fe608f63edca565a5676) ← [`t-1ed0b6c315ce0e032e66`](#t-1ed0b6c315ce0e032e66)
- [`t-e27ffebbd414224fed2c`](#t-e27ffebbd414224fed2c) ← [`t-1a723660587b9e8f249c`](#t-1a723660587b9e8f249c)
- [`t-fefef75f456c1b685973`](#t-fefef75f456c1b685973) ← [`t-0e4f407df60e7edf85f7`](#t-0e4f407df60e7edf85f7)、[`t-bed194914f016c357874`](#t-bed194914f016c357874)
- [`t-bed194914f016c357874`](#t-bed194914f016c357874) ← [`t-e82f69c1e0041a29396a`](#t-e82f69c1e0041a29396a)
- [`t-2b123280730dea4f98c7`](#t-2b123280730dea4f98c7) ← [`t-866632443e8d809afa0a`](#t-866632443e8d809afa0a)
- [`t-81398132ce023ebc0be2`](#t-81398132ce023ebc0be2) ← [`t-4a82d509c5efdf6a00e0`](#t-4a82d509c5efdf6a00e0)
- [`t-8244c4af7d30d44477ec`](#t-8244c4af7d30d44477ec) ← [`t-6f31a73107c79c6e5787`](#t-6f31a73107c79c6e5787)
- [`t-d126c58d682f14d3428f`](#t-d126c58d682f14d3428f) ← [`t-ecb5d553c33b41af3324`](#t-ecb5d553c33b41af3324)
- [`t-a774a4eb51613093763d`](#t-a774a4eb51613093763d) ← [`t-4efec11f6d4fefdacb51`](#t-4efec11f6d4fefdacb51)
- [`t-9c9463001e6758f8a080`](#t-9c9463001e6758f8a080) ← [`t-c48e5c482fb18c5a56fb`](#t-c48e5c482fb18c5a56fb)
- [`t-0848e920b6c15313ec6b`](#t-0848e920b6c15313ec6b) ← [`t-253642ea0dd807d0428d`](#t-253642ea0dd807d0428d)
- [`t-2ccf4d92c9e3d0f91299`](#t-2ccf4d92c9e3d0f91299) ← [`t-eed4d5795f12e2563d64`](#t-eed4d5795f12e2563d64)
- [`t-daadb5ecc55bf834ac4b`](#t-daadb5ecc55bf834ac4b) ← [`t-7a09df20962774a2b6c2`](#t-7a09df20962774a2b6c2)
- [`t-47b9cfbc76159a98c5dd`](#t-47b9cfbc76159a98c5dd) ← [`t-7b839049bbfadf7ba142`](#t-7b839049bbfadf7ba142)
- [`t-27401edc0370d92e3d0e`](#t-27401edc0370d92e3d0e) ← [`t-7a09df20962774a2b6c2`](#t-7a09df20962774a2b6c2)
- [`t-4bfde58017f45bc8d9ec`](#t-4bfde58017f45bc8d9ec) ← [`t-253642ea0dd807d0428d`](#t-253642ea0dd807d0428d)
- [`t-253642ea0dd807d0428d`](#t-253642ea0dd807d0428d) ← [`t-6941ce1ab7239d9b764a`](#t-6941ce1ab7239d9b764a)
- [`t-6866eeb8c6814bc597df`](#t-6866eeb8c6814bc597df) ← [`t-7a09df20962774a2b6c2`](#t-7a09df20962774a2b6c2)
- [`t-6941ce1ab7239d9b764a`](#t-6941ce1ab7239d9b764a) ← [`t-074b23d289a083e22415`](#t-074b23d289a083e22415)、[`t-6866eeb8c6814bc597df`](#t-6866eeb8c6814bc597df)
- [`t-70c95fe14a45b7947738`](#t-70c95fe14a45b7947738) ← [`t-6a8c1f1f5210aaf43940`](#t-6a8c1f1f5210aaf43940)、[`t-813ab96599c4f65cd4e8`](#t-813ab96599c4f65cd4e8)、[`t-8850113f82b1ecdfab17`](#t-8850113f82b1ecdfab17)、[`t-d3a1d7dd7c084af04907`](#t-d3a1d7dd7c084af04907)

</details>
