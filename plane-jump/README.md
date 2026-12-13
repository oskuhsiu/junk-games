# Plane Jump

以第一人稱跳過浮空平台。標題、暫停和完成畫面可切換兩條路線，各有 48 段及獨立的記錄點。

- **SKYWAY** 有 486 個落腳點。從停機坪跨過海灣，把郵件送到燈塔。失足時會穿過風流和雲層，再回到郵站。已完成舊版 12 段的存檔會從第 13 站繼續。
- **MAGMA** 有 985 個落腳點，每段包含 17–21 個記錄點之間的台階。穿過 Basalt Rim、Slag Foundry、Vent Fields、Shatter Spire、Crucible Gorge 和 Caldera Core，最後點亮黑曜石信標。

![從空中看向海灣上下一列跑酷落點](docs/airmail.webp)

## 開始遊戲

在 Mac 雙擊 `Play.command`，或在 Godot 4.7 開啟 `game/project.godot` 後按 F5 執行專案。從倉庫根目錄也可以啟動。

```sh
godot --headless --path plane-jump/game --import
godot --path plane-jump/game
```

| 操作 | iPad 橫持 | 鍵盤與滑鼠 |
| --- | --- | --- |
| 看向下一個落點 | 轉動或俯仰 iPad，也可拖曳畫面空白處 | 左右方向鍵或 A、D 轉向，拖曳滑鼠可上下左右觀看 |
| 前進／後退 | 右手按住 FWD／BACK，可直接上下滑換向 | W／S 或上下方向鍵 |
| 起跳 | 左手點 JUMP，可同時按住右側移動 | 空白鍵 |
| 朝下一個落點回正 | 點 CENTER | R |
| 暫停／繼續 | 點右上暫停鍵，再點 CONTINUE | Esc |

iPad 螢幕朝上、與水平面夾角在 20° 內持續 1 秒，遊戲會暫停並以黑底顯示「抬頭玩」。抬到 30° 或翻成螢幕朝下就會回到原畫面。原本手動暫停的遊戲會保持暫停。

按 PLAY 出發。抵達終點後，按 FLY AGAIN 或 RUN AGAIN 可從該路線起點重跑。從暫停畫面切換路線後，回到原路線時會從已記錄的站點繼續。

| 航段 | 途中會遇到什麼 |
| --- | --- |
| 01–12 | 從寬機翼練習起跳，接著走貨箱階梯、窄翼樑與橫移吊台。裂紋機翼踩上後會崩落，側風方向可看風向袋。 |
| 13–24 | 圓形浮筒要對準中心。黃箭頭彈簧板上按原來的跳鍵，就能越過高台。沿橢圓軌道移動的吊台可站著等下一個落點靠近。 |
| 25–36 | 輸送帶的箭頭標出帶動方向。定時板收起前會亮警示燈，可以先站在固定甲板觀察，再跟著交錯開合的順序起跳。 |
| 37–48 | 穿過 S 形窄樑和長缺口，接著要從逆向輸送帶或側風中起跳。終段的定時板、裂翼與小圓筒連在一起，最後跨到燈塔門前。 |

### Magma 平台

| 平台 | 過關方式 |
| --- | --- |
| 金環彈跳板、水藍箭頭發射台 | 踩上就起飛。彈跳板落地前按跳躍會彈得更高。發射台沿箭頭方向把你送過熔岩河。 |
| 地熱噴口 | 光環亮起後等待噴發，讓蒸氣把你送上高台。 |
| 浮石筏、翹板橋 | 浮石會慢慢下沉，趁早跳開。翹板會往腳下傾斜。 |
| 熔爐格柵、旋轉掃桿 | 在格柵燒白前離開。看到掃桿轉過來時跳越。 |
| 黑曜石滑台、橫向輸送帶 | 滑台上可加速起跳。橫向輸送帶會朝箭頭方向拉動。 |
| 軌道渡台 | 等渡台靠近再跳上去，搭到對岸再跳下。 |

## iPad 版

在 Godot 安裝 4.7 的 iOS 匯出範本，使用專案內的 iPad 預設匯出 Xcode 專案。從倉庫根目錄執行以下命令，或使用編輯器的匯出功能。

```sh
mkdir -p plane-jump/game/build/xcode
touch plane-jump/game/build/.gdignore
godot --headless --path plane-jump/game --export-release iPad build/xcode/PlaneJump.ipa
```

匯出結果是 `game/build/xcode/PlaneJump.xcodeproj`。在 Xcode 的 Signing & Capabilities 選擇自己的開發團隊和 Apple Development 憑證，選取已配對的 iPad 執行。也可以用以下命令產生簽署過的 Release App。DerivedData 放在匯出目錄之外。

```sh
xcodebuild -project plane-jump/game/build/xcode/PlaneJump.xcodeproj -scheme PlaneJump \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath plane-jump/game/build/Signed -allowProvisioningUpdates \
  DEVELOPMENT_TEAM=YOUR_TEAM_ID CODE_SIGN_STYLE=Automatic 'CODE_SIGN_IDENTITY=Apple Development' build
xcrun devicectl device install app --device YOUR_IPAD \
  plane-jump/game/build/Signed/Build/Products/Release-iphoneos/PlaneJump.app
```

## 驗證與素材

以下回放使用遊戲角色、實際碰撞與獨立暫存檔，從第一個郵站一路跳到終點。

```sh
HOME=/tmp godot --headless --audio-driver Dummy --fixed-fps 60 --path plane-jump/game --script res://tests/course_playthrough.gd
HOME=/tmp godot --headless --audio-driver Dummy --fixed-fps 60 --path plane-jump/game --script res://tests/magma_playthrough.gd
```

跳躍、落地、墜落及記錄音取自 Kenney 的 CC0 音效。字型採用 Barlow 和 Barlow Condensed。海灣天空使用生成插畫，關卡及飛機以 Godot 幾何模型繪製。[音效來源](game/art/sound/CREDITS.txt) · [Barlow 授權](game/art/type/Barlow-OFL.txt) · [Barlow Condensed 授權](game/art/type/BarlowCondensed-OFL.txt) · [Kenney、Roblox 與早期跑酷研究](docs/scouting-report.md)
