# Open-Source Scouting Report · Gross Outpost《噁作劇前哨站》

> **選型建議**　Option D，獨立建立一款 iPad 體感定點防守 FPS。未來由 pick app 統一選遊戲。
>
> **首選參考**　《LastStand》看第一人稱迎敵與波次，《HordeSurvival 3D》看局內武器和技能選擇，《Critical Ops》看 iPad 體感瞄準。
>
> **目前階段**　玩法研究、尋找可用開源、示意圖與 pre-plan。若日後已有可部署的獨立 iPad 空專案，原估 3–5 個工作天只涵蓋單人以簡單幾何驗證基本防守循環。後續的戰鬥美術、Boss 關與天賦樹另見[玩法草案](draft-plan.md)。

## 1. Requirement Scope and Boundaries

玩家全程站在固定防守點。敵人持續走近，玩家轉動橫持的 iPad 改變第一人稱視線，用畫面中央略偏上的固定準星手動選擇目標。開局用口水彈，累積分數達門檻時，有機會在這一局取得鼻屎彈、大便炸彈或技能。塔防感來自敵人抵達前的時間壓力，以及多個目標同時逼近時的取捨。

這是一款獨立新遊戲，使用自己的資料夾，敵人、武器、技能和日後的延伸項目都歸在這裡。未來整合各款遊戲時，由另一個 pick app 提供選擇入口。授權比較以適合開源參考和日後局部取用為準，程式與素材分別核對。

建議名稱為 **Gross Outpost《噁作劇前哨站》**。Gross 對應三種惡作劇彈藥，Outpost 對應玩家得守住的據點。原提案的英文拼作 **Dirt Warfare**，讀起來比較像泥土大戰。已有名叫《GROSS》的第一人稱塔防遊戲，對外介紹本案時宜使用完整兩字名稱。[《GROSS》開發者商店頁](https://store.steampowered.com/app/1647420/GROSS/)

### 三張圖怎麼讀

**轉動 iPad。** 先看右側橘色敵人。原地把 iPad 朝右轉，遠處燈塔往螢幕左緣移，敵人來到準星下。準星留在螢幕上同一處。這個視角變化也適用於抬高或壓低 iPad。

![左右兩格示意同一位置轉動 iPad，燈塔左移，敵人進入固定準星](aim.png)

| 第一人稱交戰 | 達分選卡 |
| --- | --- |
| ![玩家從固定位置吐出口水彈，命中已進入準星的機器人](combat.png) | ![達分後，在鼻屎彈、大便炸彈、口水連發三張卡之間選一張](cards.png) |
| 80 / 100 分。最左邊的敵人已經靠近，玩家仍可用起始的口水彈手動瞄準中距離目標。 | 100 / 100 分。鼻屎彈黏住搶先逼近的敵人，大便炸彈能一次波及擠在一起的敵群，口水連發則強化已有攻擊。 |

固定守點、體感手瞄、準星略偏上、局內取得能力，以及口水彈、鼻屎彈、大便炸彈三種題材是玩法前提。早期圖用海岸機器人示範操作與卡片。現行草案讓敵人沿前方 120° 分散抵達圓弧形工事，鏡頭上下左右均有限位。工事配置、達分暫停與手指選卡後的復戰方式詳見[玩法草案](draft-plan.md)。

<details>
<summary>展開三張示意圖的 ImageGen 提示詞</summary>

三張示意圖使用內建 ImageGen。交戰圖與選卡圖沿用同一場景及版面的前一版構圖。

**持機轉向**

Use case: infographic-diagram. Landscape mechanics illustration, two equal sequential panels side by side on one warm off-white sheet. Near-orthographic, clean, polished industrial-design concept sketch showing two views of hands holding the SAME landscape iPad over the SAME table. Each tablet's screen is the distinct most legible feature. Landscape 4:3 iPad screen composition. Conceptual design study for a playable Godot-like game in bright stylised low-poly 3D, with painted colour blocks, strong silhouettes, gentle late-afternoon light. The same small wind-swept sand-coloured coastal relay courtyard, a tall white beacon with a teal top in the far middle distance and squat orange-and-teal wind-up robots with a single bright apricot circular eye approaching on foot. The player's chunky ivory and teal science-fiction pulse emitter tucked at bottom right is a toy-like fantasy device. Charming and legible, with a little tension. No vehicles, cockpit, stationary gun mount, building menu, on-screen joystick, human enemies, gore, logos, watermarks or extra text. In the LEFT panel the wrists hold the tablet looking forward, an approaching orange robot is to the RIGHT of a crisp small WHITE crosshair in the iPad screen. In the RIGHT panel the hands yaw the whole tablet gently to their RIGHT without changing location; change the perspective of the physical tablet just a bit, keep its display visible. Within that screen, the orange robot now aligns with the same stationary white crosshair, and the tall distant teal-topped white beacon shifts clearly toward the left edge as the camera pans right. Reticle exactly at (50%,44%) of EACH DISPLAY, not the entire artwork. One curved muted teal arrow between the two views illustrates the physical rightward turn. Keep images large. The right thumb rests over a circular fire button, neither hand swipes. No floating overlaid crosshair outside the devices, no arrows inside the displays, no words, no headings, no labels, no text. Clean explanatory drawing of the aiming gesture in two moments.

**口水彈交戰**

Use case: ui-mockup. Edit target: the supplied first-person fixed-position gameplay concept for Gross Outpost, a playful gross-out comedy defense game on landscape iPad. Keep the same view from one fixed standing spot, the coastal outpost, approaching wind-up robots at near, medium and far distances, beacon, low-poly game style, warm colour and lighting, and four-tick white reticle exactly centered horizontally and slightly above mid-height (about 44% down). Keep the 80 / 100 score, three shield pips, and right-thumb fire button. Change the attack from an energy beam to a clearly comical SPITBALL: the ivory-and-teal handheld fantasy bubble blaster has a cartoon open-mouth nozzle with two big toy teeth and a little clear bubble tank; a single plump, shiny pale-aqua spit glob with two tiny detached droplets is mid-flight toward the robot below the fixed reticle. Add a small comic splash on its faceplate so the impact is unmistakable. Silly arcade slapstick with glossy toy shapes; no realistic bodily substances or texture, realistic guns, chemical props, beams, added HUD, added text, vehicle or motion joystick. The image should read as a playable childlike joke, not a futuristic laser shooter. Match the target's clean framing, same 4:3 aspect.

**達分選卡**

Use case: ui-mockup. Edit target: the supplied landscape 4:3 paused three-card gameplay screenshot for the slapstick gross-out fixed-position defense game Gross Outpost. Keep its exact readable card layout, same coastal beacon and wind-up robot enemies dimly visible, score '100 / 100' and Traditional Chinese heading '選一張卡'. Keep the chunky teal-and-ivory toy launcher at lower right. Replace ALL THREE card illustrations, names and symbols with these incoming game rewards. LEFT: one bright lime-green lumpy STICKY BOOGER glob with a short tacky strand stuck to a little orange robot foot, stylized gloss, a simple small green splat icon, exact card label '鼻屎彈'. MIDDLE: a single bouncy brown cartoon poop swirl with a cheeky face landing with a broad comic starburst and dust puffs around a cluster of miniature robots, no fuse, no real weapon, simple brown swirl icon, exact card label '大便炸彈'. RIGHT: a silly bright set of cartoon lips spitting three pearly cyan saliva droplets in rapid succession, a small cyan triple-droplet icon, exact card label '口水連發'. Left and middle are ammunition unlocked during play, the right is a rapid-fire skill for the starting spit attack. Keep one clear colourful central illustration per card. Friendly, absurd cartoon mouth/booger/poop jokes, bold silhouettes, clean tactile toy-like rendering. All Chinese characters must match exactly and be easily legible. Only text is the score, heading and three names. No new labels, no trade price, no English, no rarity, old lasers, old guns, violet slow field or real weapons.

</details>

### 有哪些遊戲值得對照

| 作品 | 可以直接觀察什麼 | 與本案相對應的部分 |
| --- | --- | --- |
| Critical Ops | 官方將它列為可在 iPad 遊玩的第一人稱射擊，說明了怎麼開啟陀螺儀、移動裝置瞄準和調整靈敏度。 | 有已發行的 iPad 操作先例。作品本身是多人競技 FPS。[官方陀螺儀說明](https://critical-force.theymes.com/hc/en/critical-ops/articles/gyroscope-97) · [iPad 頁面](https://apps.apple.com/us/app/critical-ops-online-pvp-fps/id1017717218?platform=ipad) |
| Arena of Aegis | 開發者描述敵人衝向玩家、清波發一手升級牌、升級時四選一。首領會掉武器，結束一局才把分數轉成可消費點數。 | 最容易對照「逼近 → 手動射擊 → 局內改變打法」的完整節奏。它是可跑跳的桌面 FPS，發牌時機也和本案不同。[開發者遊戲頁](https://sebhook.itch.io/arena-of-aegis) |
| 20 Minutes Till Dawn | Steam 版有定向瞄準與主動開火。行動版說明寫明收集足夠經驗才升級，玩家可選攻擊或技能。另有 iPad 版。 | 看一個升級怎麼改變原有武器的用途。本案採計分門檻，固定站位也免去撿經驗的動線。[開發者 Steam 頁](https://store.steampowered.com/app/1966900/) · [行動版升級規則](https://play.google.com/store/apps/details?id=com.Flanne.MinutesTillDawn.roguelike.shooting.gp) · [iPad 版](https://apps.apple.com/us/app/20-minutes-till-dawn/id1635123906) |
| MOTHERGUNSHIP: FORGE | 玩家在 VR 裡親自指向敵人開火，過程中取得武器零件，可在回合間重組武器。開發者亦說明可坐著原地遊玩。 | 可看玩家身體留在原處時如何交戰、獲得新能力。它用 VR 手把指向，獎勵單位是零件。[開發者介紹](https://www.terribleposture.com/blog/announcing-mothergunship-forge/) |

## 2. Shortlisted Candidates

2026-11-19 直接查核 GitHub 倉庫、預設分支最新提交、發行紀錄和授權檔。日期採提交者 UTC 日期。搜尋涵蓋 Godot 第一人稱防守、survivor 升級卡、行動體感，以及 GitHub 的 arena-shooter 主題與 awesome-godot 索引。評分表示對這款遊戲的參考程度，4/5 有相連的攻防和升級流程，3/5 有可獨立研究的子系統，5/5 還須具備本案整套 iPad 操作與達分規則。

| 候選 | 倉庫 | Stars | 預設分支最後提交 | 技術 | 授權 | 採用風險 | 評分 |
| --- | --- | ---: | --- | --- | --- | --- | ---: |
| LastStand | [GitHub](https://github.com/Mr-Salticidae/last-stand) | 2 | [2026-08-16](https://github.com/Mr-Salticidae/last-stand/commit/1ecbaa11f46b59d5ba41ec2840735d63a38e792a) | Godot 4.7、GDScript | 程式 MIT，素材混合 | 中，鍵鼠和波間商店 | 4/5 |
| HordeSurvival 3D | [GitHub](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot) | 6 | [2026-11-10](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot/commit/5905acaeef842893e36674ea70f1276332ac6f61) | Godot 4.7、GDScript | 程式 MIT，清單所列素材 CC0 | 中，第三人稱自動攻擊 | 4/5 |
| Kenney Starter Kit FPS | [GitHub](https://github.com/KenneyNL/Starter-Kit-FPS) | 1,025 | [2026-03-12](https://github.com/KenneyNL/Starter-Kit-FPS/commit/185fd2326d74a5cf858cffc616f87cf9696f9cc0) | Godot 4.6、GDScript | 程式 MIT，模型、圖像與音效 CC0，字型 OFL | 低，適合研究武器範例 | 3/5 |
| Godot Mobile Sensors Demo | [官方範例](https://github.com/godotengine/godot-demo-projects/tree/6ad6167e0577fe3622c18546138f456b107ce93c/mobile/sensors) | 9,810¹ | [2026-10-08](https://github.com/godotengine/godot-demo-projects/commit/b761b4cd5718a7118f2c95eb55f181d0a5f004f1)¹ | Godot 4.7、GDScript | 程式 MIT | 低，感測器展示 | 3/5 |

¹ 星數與提交屬於整個官方範例庫。實際比對的是 [Godot 4.7 標籤](https://github.com/godotengine/godot-demo-projects/releases/tag/4.7-6ad6167)中的 `mobile/sensors`。

## 3. Five-Pillar Due Diligence

### LastStand · 最接近的完整攻防流程

- **維護與社群**　有 v1.0.0 發行版。GitHub 列出 1 個貢獻帳號、0 forks，公開 PR 查詢為空。作者提供 Windows 下載。[發行版](https://github.com/Mr-Salticidae/last-stand/releases/tag/v1.0.0) · [作者下載頁](https://mr-salticidae.itch.io/last-stand)
- **啟動與模組**　作者指示用 Godot 4.7 開啟專案後按 F5。設定使用 Forward+。敵人追向玩家，波次管理分別累計得分與貨幣，波末開啟商店，三張卡各有售價。它足以對照交戰到選卡的節奏。本案希望玩家可在一波中途憑分數直接領卡。[專案設定](https://github.com/Mr-Salticidae/last-stand/blob/1ecbaa11f46b59d5ba41ec2840735d63a38e792a/project.godot#L14-L18) · [追擊](https://github.com/Mr-Salticidae/last-stand/blob/1ecbaa11f46b59d5ba41ec2840735d63a38e792a/scripts/enemy.gd#L672-L712) · [計分到開店](https://github.com/Mr-Salticidae/last-stand/blob/1ecbaa11f46b59d5ba41ec2840735d63a38e792a/scripts/wave_manager.gd#L789-L870) · [抽卡與購買](https://github.com/Mr-Salticidae/last-stand/blob/1ecbaa11f46b59d5ba41ec2840735d63a38e792a/scripts/upgrade_manager.gd#L185-L323)
- **授權與取用範圍**　MIT 涵蓋程式。素材清單另列 CC0 模型、需署名的 CC BY 4.0 模型、OFL 字型和依各服務條款產生的圖像與音樂。後者只查到作者陳述的使用權，本案可直接參考程式流程。[程式授權](https://github.com/Mr-Salticidae/last-stand/blob/1ecbaa11f46b59d5ba41ec2840735d63a38e792a/LICENSE) · [素材清單](https://github.com/Mr-Salticidae/last-stand/blob/1ecbaa11f46b59d5ba41ec2840735d63a38e792a/CREDITS.md)

### HordeSurvival 3D · 局內三選一

- **維護與社群**　作者有 v2.0.1 發行版，近 30 筆提交使用同一作者名。查核時 0 forks，公開 PR 查詢為空。[發行紀錄](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot/releases) · [提交紀錄](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot/commits/main/)
- **啟動與模組**　作者提供網頁版並列出 Godot 4.7+ 匯入方式。原作第三人稱自動攻擊。經驗門檻發出升級事件，發牌器從新武器與被動能力池取最多三個不同選擇，選牌時凍結戰局，選完套用效果再繼續。直接值得讀的是這段狀態切換。[作者說明與遊玩入口](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot#readme) · [經驗門檻](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot/blob/5905acaeef842893e36674ea70f1276332ac6f61/scripts/player/experience_component.gd#L13-L20) · [抽選與套用](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot/blob/5905acaeef842893e36674ea70f1276332ac6f61/scripts/progression/progression_manager.gd#L54-L126) · [暫停與恢復](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot/blob/5905acaeef842893e36674ea70f1276332ac6f61/scripts/core/game_manager.gd#L86-L97)
- **授權與取用範圍**　GitHub API 的自動分類為 `NOASSERTION`。實讀 LICENSE 將程式列 MIT，具名的 Kenney、KayKit 素材包列 CC0。[程式授權](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot/blob/5905acaeef842893e36674ea70f1276332ac6f61/LICENSE) · [素材清單](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot/blob/5905acaeef842893e36674ea70f1276332ac6f61/docs/ASSET_CREDITS.md)

### Kenney Starter Kit FPS · 手動命中與武器差異

- **維護與社群**　最近一次提交把專案升到 4.6。GitHub 列出 150 forks、10 個貢獻帳號和 15 筆歷來 PR，沒有獨立發行版。[提交紀錄](https://github.com/KenneyNL/Starter-Kit-FPS/commits/main/) · [PR 紀錄](https://github.com/KenneyNL/Starter-Kit-FPS/pulls?q=is%3Apr)
- **啟動與模組**　以 Godot 4.6 開啟 `project.godot`，作者列有滑鼠開火與按鍵換武器。每把武器的射速、散射、發數等是獨立 Resource，玩家腳本處理命中。原範例敵人在原處浮動，武器由預設陣列切換。本案的逼近與解鎖另有參考來源。[作者說明](https://github.com/KenneyNL/Starter-Kit-FPS/blob/185fd2326d74a5cf858cffc616f87cf9696f9cc0/README.md) · [武器資源](https://github.com/KenneyNL/Starter-Kit-FPS/blob/185fd2326d74a5cf858cffc616f87cf9696f9cc0/scripts/weapon.gd#L10-L25) · [命中判定](https://github.com/KenneyNL/Starter-Kit-FPS/blob/185fd2326d74a5cf858cffc616f87cf9696f9cc0/objects/player.gd#L174-L205) · [敵人行為](https://github.com/KenneyNL/Starter-Kit-FPS/blob/185fd2326d74a5cf858cffc616f87cf9696f9cc0/objects/enemy.gd#L16-L26)
- **授權與取用範圍**　程式 MIT。README 將圖像、模型與音效列為 CC0，內附 Lilita 字型另有 SIL OFL 1.1。[程式授權](https://github.com/KenneyNL/Starter-Kit-FPS/blob/185fd2326d74a5cf858cffc616f87cf9696f9cc0/LICENSE.md) · [字型授權](https://github.com/KenneyNL/Starter-Kit-FPS/blob/185fd2326d74a5cf858cffc616f87cf9696f9cc0/fonts/license.txt)

### Godot Mobile Sensors Demo · 核對轉向與漂移

- **維護與社群**　官方範例庫有對應 4.7 的快照。全庫 2,305 forks、貢獻帳號超過 99 個，最近一筆 PR 活動於 11 月 9 日。感測器子目錄最近一次預設分支提交是 7 月 21 日更新素材庫網址。[4.7 發行頁](https://github.com/godotengine/godot-demo-projects/releases/tag/4.7-6ad6167) · [子目錄提交](https://github.com/godotengine/godot-demo-projects/commit/cae8dc567a56d3e7936f171bcb85f0ccb9634ad0) · [PR 紀錄](https://github.com/godotengine/godot-demo-projects/pull/1363)
- **啟動與模組**　可單獨匯入 `mobile/sensors/project.godot`，4.7 版用 GL Compatibility，感測器行為要在裝置上觀察。腳本用角速度和時間更新方向，用重力修正上方。重力方向本身無法分辨水平轉向，因此可用來研究校正與回正，瞄準的漂移和手感仍需實機量測。[範例設定](https://github.com/godotengine/godot-demo-projects/blob/6ad6167e0577fe3622c18546138f456b107ce93c/mobile/sensors/project.godot#L13-L32) · [官方範例原始碼](https://github.com/godotengine/godot-demo-projects/blob/6ad6167e0577fe3622c18546138f456b107ce93c/mobile/sensors/main.gd#L70-L103)
- **授權與取用範圍**　此處查的是 MIT 範例程式和感測數值顯示。這些資料適合對照持機座標與回正行為。[範例授權](https://github.com/godotengine/godot-demo-projects/blob/6ad6167e0577fe3622c18546138f456b107ce93c/LICENSE.md)

四個倉庫的 GitHub 公開安全公告 API 在查核時均回傳空清單。本次查核範圍是來源、授權與公開公告，未執行相依套件掃描、候選遊戲或 iPad 實機測試。Stars、forks 與貢獻帳號數是單日快照。

## 4. Architectural Decision Verdict

**Option D，自建獨立遊戲。** 四個來源分別能解答一段操作。兩個細節決定了玩家實際體驗。

1. **準星畫在哪裡，命中就落在哪裡。** 例圖準星約在畫面寬度的 50%、由上算高度的 44%。Godot 4.7 的 `Camera3D.project_ray_origin` 與 `project_ray_normal` 可從指定 viewport 座標計算命中方向。應採用實際準星中心，即使畫布隨 iPad 尺寸伸展也能對準同一物件。《LastStand》的原準星取畫面正中，僅移動圖示會讓畫面與判定錯位。[Godot 4.7 Camera3D](https://docs.godotengine.org/en/4.7/classes/class_camera3d.html#class-camera3d-method-project-ray-normal) · [LastStand 準星](https://github.com/Mr-Salticidae/last-stand/blob/1ecbaa11f46b59d5ba41ec2840735d63a38e792a/scripts/crosshair.gd#L92-L99)
2. **分數在交戰中跨過門檻，就給本局選擇。** 圖中用 80 分打到 100 分舉例，即使場上還有敵人也可拿卡。武器卡加入當局武器，技能卡改變防守能力。例圖假設選牌時敵人停下，點選後敵人從原位置繼續逼近。LastStand 的波間商店和 HordeSurvival 的 XP 升級，分別可供對照發牌時機與選擇流程。[LastStand 波次流程](https://github.com/Mr-Salticidae/last-stand/blob/1ecbaa11f46b59d5ba41ec2840735d63a38e792a/scripts/wave_manager.gd#L818-L869) · [HordeSurvival 選牌 UI](https://github.com/mohsen-niksirat/Horde_Survival_3D_Godot/blob/5905acaeef842893e36674ea70f1276332ac6f61/scenes/ui/level_up_overlay.gd#L19-L49)

Godot 4.7 的裝置陀螺儀提供每秒旋轉的弧度數。未來原型可把自然持機姿勢當作正前方，檢查水平轉向、上下仰俯、停手時的漂移與重新對正。入口、防守場景與本局狀態均由 Gross Outpost 自己持有。pick app 的整合留待各款遊戲都需要共同入口時規劃。[Godot 4.7 裝置陀螺儀](https://docs.godotengine.org/en/4.7/classes/class_input.html#class-input-method-get-gyroscope)

## 5. Minimalist MVP Plan (1-1-1-1 Rule)

供未來驗證用的最小範圍是一位橫持 iPad 的玩家、一個防守畫面、一份本局狀態、一個完整攻防循環。局內選卡疊在原畫面上。一次只驗證一個防守點、一種逼近敵人和一次有意義的武器／技能選擇。

| 項目 | 日後可觀察的結果 |
| --- | --- |
| 本局狀態 | 記住當前分數、下一次發牌門檻、防守點耐久與已取得的卡。選卡返回戰局後，效果持續到這一局結束。 |
| 第一階段，體感與命中 | 玩家坐著回正，向右轉 iPad 能把右方目標帶入準星，停手後可瞄住同一目標。水平轉向和上下仰俯皆可測，遠近目標的命中點與準星一致。 |
| 第二階段，完整防守循環 | 用口水彈開場。放任敵人靠近可觀察防守點受損，優先消除最近威脅能延後受損。達分領到鼻屎彈後，手動命中的領頭敵人短暫黏在原地，其他敵人仍持續逼近。 |

## 6. Next Actions

- 對照轉向圖與交戰圖，驗證在前方 120° 內來回瞄準時舒適的持機轉幅、拇指開火方式與準星高度。
- 草案採達分暫停、手指點卡。選完先看見凍結的戰場，握穩後用一次新的觸碰接回原視線，再繼續瞄準。[玩法草案](draft-plan.md)
