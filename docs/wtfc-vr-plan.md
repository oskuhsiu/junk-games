# WTFC Cardboard VR 與雙機搖桿發展計畫

記錄日期 2026-12-10。目標為在 What the Fun Car（Godot 4.7）建立給小孩體驗的 Cardboard VR 高空飛行，並支援以另一台 iPhone／Android 手機或 Switch Joy-Con 作為無線控制器，後續延伸至鐵路與車輛駕駛。

## 現況基準

- 專案採用 `GL Compatibility` 渲染器，已開啟 `sensors/enable_gyroscope` 與 `sensors/enable_gravity`。[project.godot](../what-the-fun-car/project.godot#L29-L40)
- Port Alder 飛行模式已有海島、雲層、浮空信標、4 款飛機與 3 種鳥類；目前僅第三人稱追尾視角，且包含鏡頭滾轉、震動回饋與碰撞墜機。[airplane_flight.gd](../what-the-fun-car/scripts/airplane_flight.gd#L712-L784)
- 操控層已有重力傾斜轉向與基礎手把輸入。[motion_controls.gd](../what-the-fun-car/scripts/motion_controls.gd)
- 現有匯出設定僅針對 iPad 的 iOS 專案，尚未開啟 iPhone 通用支援、區網權限描述與 Android 匯出設定。[export_presets.example.cfg](../what-the-fun-car/export_presets.example.cfg)

## 技術架構與平台規格

- **立體分割渲染**：以雙 `SubViewport` 輸出左右分割（Side-by-Side）畫面，搭配可調透鏡畸變 Shader 與瞳距（IPD）參數，在現有 `GL Compatibility` 下於 Mac 桌面、iOS 與 Android 一致執行。
- **3DoF 頭部追蹤**：整合 VR 機的 `Input.get_gyroscope()` 與 `Input.get_gravity()` 驅動視角，開局提供 3 秒倒數自動置中，並支援外部控制器一鍵置中。
- **統一輸入介面**：VR 機頭控、另一台手機無線搖桿與 Switch Joy-Con 匯入同一控制輸入層，供飛行、鐵路與開車共用。

```text
[VR 機頭控（看哪飛哪）]                  ──┐
[另一支 iPhone／Android（UDP 或 BLE）]   ──┼──► 統一 VR 控制輸入 ──► 飛行 / 鐵路 / 開車
[Switch Joy-Con（藍牙）]                 ──┘
```

- **硬體與平台條件**：
  - Cardboard 盒需支援瞳距（IPD）與焦距調整，對應兒童較窄瞳距（約 50–58mm），程式端同步提供 IPD 微調。
  - iOS 匯出需啟用 iPhone＋iPad 裝置支援，並在 `application/additional_plist_content` 加入 `NSLocalNetworkUsageDescription` 以允許區網 Unicast UDP 連線。
  - Android 裝置需新增 Android 匯出設定（APK）以執行 VR 機或無線搖桿模式。
  - Godot 4.7 外接手把動態感測器 API（`Input.has_joy_motion_sensors()`、`get_joy_gravity()`、`get_joy_gyroscope()`）支援 iOS、macOS、Windows 與 Linux，不支援 Android；Joy-Con 體感操縱以 iOS 為主，Android 以頭控、雙機無線搖桿或一般藍牙搖桿為主。

## 雙機手機感測器搖桿可行性評估（A↔iOS 四組合）

四種組合（`搖桿機 → VR 機`）皆技術可行，區網延遲約 5–15ms。落地前需滿足以下平台條件：

- **傳輸協定（改採點對點 Unicast UDP）**：
  - iOS 不開放 App 模擬藍牙 HID 手把，跨平台採用 Wi-Fi／熱點區網 UDP，零原生插件即可互通。
  - iOS 14+ 實機未申請並獲批 `com.apple.developer.networking.multicast` 權限時，會封鎖 UDP Broadcast（`255.255.255.255`）與 Multicast；因此跨 iOS 組合不採 UDP 廣播探索，統一改用點對點 Unicast UDP（iOS 僅需 `NSLocalNetworkUsageDescription` 與首次區網授權）。
  - 家用 Wi-Fi 由 VR 機大字顯示區網 IP 末碼與完整 IP，搖桿機輸入末碼連線並記住上次 IP 供一鍵重連；外出無路由器時由其中一台開個人熱點（iOS 熱點隔離多客端，須由 VR 機或搖桿機本身開熱點，iPhone 主機 IP 固定為 `172.20.10.1`，Android 熱點為閘道 IP）。
- **感測器換算與硬體前提**：
  - 重力／陀螺儀換算留在搖桿機本機完成，網路只以 60Hz 傳輸標準化控制值（`steer`、`pitch`、`throttle`、`brake`、`buttons`，每包小於 32 bytes），使 VR 機與對端作業系統解耦。Android 的 `Input.get_gravity()` 座標軸與符號須在實機完成一次對齊校準。
  - 搖桿機只要有加速度／重力計即可傾斜操作（含無陀螺儀的舊 Android 機）；VR 機則必須具備硬體陀螺儀（全系列 iPhone 皆具備，平價 Android 機需先確認規格）。
- **省電、斷線與安裝成本**：
  - 搖桿機需開啟螢幕常亮（`DisplayServer.screen_set_keep_screen_on(true)`）避免鎖屏中斷感測器與 UDP，並僅繪製輕量 2D 介面降耗電；VR 機設 0.3 秒心跳逾時，斷線即歸零輸入並退回自動平飛或煞車。
  - Android APK 側載永久有效；iOS 以免費個人 Apple ID 側載需每 7 天重簽，付費開發者帳號則無此限制。

| 組合（搖桿 → VR 機） | 可行性 | 優勢 | 實作／維運條件與風險 | 適用情境 |
| :--- | :--- | :--- | :--- | :--- |
| **A → iOS** | 高 | iPhone 陀螺儀穩定且沿用既有 iOS 管線；Android 搖桿裝 APK 永久有效，無陀螺儀舊機也能傾斜操控。 | 需補 Android APK 匯出，並實機對齊 Android `get_gravity()` 軸向與正負號。 | iPhone 放 Cardboard 盒＋備用 Android 手機當搖桿。 |
| **iOS → iOS** | 高 | 僅維護現有 iOS 單一建置管線，[motion_controls.gd](../what-the-fun-car/scripts/motion_controls.gd) 的 iOS 座標軸已驗證。 | 採 Unicast UDP；無付費開發者帳號時兩台裝置每 7 天須重簽。 | iPhone 放盒子＋舊 iPhone 或既有 iPad 當搖桿／家長遙控台。 |
| **A → A** | 高 | 兩端皆裝 APK 永久有效，免蘋果簽章流程。 | 須確認當 VR 機的 Android 具硬體陀螺儀，並實測 `GL Compatibility` 效能與螢幕比例。 | 兩台皆為 Android 且 VR 機有陀螺儀。 |
| **iOS → A** | 中高 | 可直接用既有 iPad 當大方向盤／家長遙控台搭配大螢幕 Android VR 機。 | 需同時維護 iOS＋Android 建置，並確認 Android VR 機具硬體陀螺儀與穩定幀率。 | iPad 當方向盤＋大螢幕 Android 手機放 VR 盒。 |

## Android 純感測器藍牙搖桿評估（不播畫面）

評估情境：Android 手機不渲染 3D 遊戲畫面、僅讀取 IMU 感測器並透過藍牙回傳給 VR 機（iOS 或 Android），供無 Wi-Fi／免開熱點環境使用。

### 藍牙協定可行性與規格證據

| 藍牙路線 | Android → iOS | Android → Android | 規格與官方文件證據 |
| :--- | :---: | :---: | :--- |
| **1. BLE GATT 自訂服務（推薦）** | **可行** | **可行** | • Apple `CoreBluetooth`（BLE）免 MFi 認證即可傳輸自訂服務資料。<br>• **必須角色反轉**：Apple `CBCentralManager`（iOS 當 Central）無公開 API 修改連線間隔（預設約 30 ms），Android `BluetoothGattServer`（Android 當 Peripheral）亦無公開 API 主動發起縮短間隔。改由 **Android 感測器端當 BLE Central**（`BluetoothGatt`）以 `WRITE_TYPE_NO_RESPONSE` 寫入 12–20 bytes 封包，並呼叫 `requestConnectionPriority(CONNECTION_PRIORITY_HIGH)`；依 AOSP `GattService.java` 原始碼，其底層參數為 `min = 9 × 1.25 ms = 11.25 ms`、`max = 12 × 1.25 ms = 15 ms`、`slave latency = 0`。<br>• **VR 機當 BLE Peripheral**：iOS 端 `CBPeripheralManager` 提供 `setDesiredConnectionLatency(.low, for:)`，符合 Apple《Accessory Design Guidelines for Apple Devices》允許的一般 BLE 最低 **15 ms**（15 ms 倍數；HID 例外至 11.25 ms）。 |
| **2. Bluetooth Classic HID（`BluetoothHidDevice`）** | **不可行** | **可行（Android 9+）** | • Android API 28+ 提供 `android.bluetooth.BluetoothHidDevice`，可模擬標準藍牙手把（傾斜映射至搖桿軸），Android 接收端免寫插件。<br>• Apple `GameController.framework` 僅原生接收 MFi 或白名單主機手把（PS / Xbox / Switch），一般非 MFi 的 Bluetooth Classic HID 遊戲手把無法進入 `GCController`。 |
| **3. Bluetooth Classic SPP（`BluetoothSocket`）** | **不可行（須 MFi）** | **可行（易抖動）** | • Apple `ExternalAccessory.framework` 規範透過 Bluetooth Classic 自訂協定（SPP）須具備 Apple MFi 授權與認證硬體。<br>• 僅 `Android → Android` 可通，但 RFCOMM 串流重傳在實務上延遲多為 30–70 ms 且干擾時易卡頓。 |

- **引擎端條件**：Godot 4 核心無內建跨平台 Bluetooth／BLE API。走 BLE 時，Android 發送端適合作為輕量原生 Kotlin App（不載入 Godot），Godot VR 接收端則需整合原生 BLE 插件（iOS 用 Swift `CoreBluetooth`，Android 用 Kotlin `BluetoothGattServer` 插件）。

### Android 不播畫面的感測器與電源條件

- **取樣率**：依 Android `SensorManager` 規格，預設取樣上限為 **200 Hz**（`SENSOR_DELAY_GAME` 約 50 Hz / 20 ms；設定 `10000 µs` 即 100 Hz）；僅 Android 12+（API 31+）超過 200 Hz 才需宣告 `HIGH_SAMPLING_RATE_SENSORS`。100 Hz 已足以對齊 60–90 fps 遊戲迴圈。
- **關螢幕／背景限制**：Android 9+ 限制背景感測器存取；依 Android 官方電源管理文件，僅啟動 Foreground Service 無法防止關螢幕後 CPU 進入休眠，須同時持有 `PARTIAL_WAKE_LOCK` 並將 App 與系統藍牙設為電池「無限制」。部分廠商客製 ROM 在螢幕徹底熄滅時仍可能節流非喚醒型 IMU，最穩作法為維持**純黑極簡 2D 頁面＋最低亮度＋螢幕常亮**（不跑 3D 渲染）。

### 端對端延遲拆解與橫向對照（推估）

以下拆解 **Android 原生 Sensor App（BLE Central, `CONNECTION_PRIORITY_HIGH`, `WRITE_TYPE_NO_RESPONSE`, 16 bytes）→ VR 機（BLE Peripheral, 60 fps）**：

| 環節 | 預估耗時 | 依據說明 |
| :--- | :---: | :--- |
| 1. Android IMU 取樣＋濾波 | 5–10 ms | 100 Hz 取樣週期 10 ms（平均半週期 ~5 ms）加輕量低通濾波。 |
| 2. Android App → 藍牙協定棧 IPC | 2–6 ms | Binder IPC 與藍牙排程（啟用無障礙服務或電池最佳化時可額外增加 30–60 ms）。 |
| 3. BLE 空中傳輸等待 | 6–15 ms（平均 ~7.5 ms） | 角色反轉協商 11.25–15 ms、`slave latency = 0`（未反轉卡 30 ms 時此段為 15–30 ms）。 |
| 4. VR 機接收 → Godot 畫面生效 | 4–16 ms | 對齊 60 fps 遊戲迴圈（單幀 16.6 ms，平均 ~8 ms）。 |
| **總端對端延遲（推估）** | **約 17–38 ms（典型 ~25 ms）** | 依規格加總推估；須固定 60–66 Hz 只推最新一筆樣本避免 HCI 緩衝堆積。 |

| 傳輸方案 | 典型端對端延遲（推估） | 跨 A→iOS 與 A→A | 需 Wi-Fi／熱點 | 需 Godot 原生插件 |
| :--- | :---: | :---: | :---: | :---: |
| **BLE GATT（角色反轉）** | ~20–35 ms | 皆可 | 否 | 是（iOS / Android BLE） |
| **BLE GATT（未反轉）** | ~35–60 ms | 皆可 | 否 | 是 |
| **Android `BluetoothHidDevice`** | ~20–45 ms（高載 80 ms+） | 僅 A→A | 否 | 否 |
| **Wi-Fi／熱點 Unicast UDP** | ~12–28 ms | 皆可 | 是 | 否（Godot 原生 UDP） |

- **待實機量測項目**：① 目標 Android 機型藍牙晶片與 iOS `CBPeripheralManager` 實測協商間隔是否穩定落在 15 ms（而非退回 30 ms），以及 2.4 GHz Wi-Fi 共存時之封包抖動；② 目標 Android ROM 在純黑常亮與關螢幕＋`PARTIAL_WAKE_LOCK` 下的實際 IMU 取樣頻率。

## 分階段計畫

### 階段 1：Cardboard VR 高空飛行原型（免手把可玩）

- **獨立入口與視角**：保留既有平板模式，新增 VR 高空飛行入口。提供鳥背視角（老鷹／海鷗／鴿子，視野兩側可見拍翼）與飛機開放座艙視角（可見機鼻、旋轉螺旋槳與機翼）。
- **頭控與觀光模式**：支援「自動高空觀光巡航」與「頭控飛行（看哪飛哪）」；頭控在正前方保留平飛死區，視線偏離死區時平滑轉彎、抬頭爬升、低頭緩降。
- **兒童防暈與安全保護**：鏡頭維持地平線水平不隨機身大幅滾轉，關閉碰撞／武器震動與動態 FOV；放慢巡航速度，接近地面或海面時自動柔和拉升不墜機。實玩採坐姿、每趟 3–5 分鐘。
- **設定與桌面開發支援**：提供 IPD 滑桿、透鏡畸變檔位（無／輕／標準），以及桌面滑鼠／鍵盤模擬轉頭與雙眼預覽。
- **平台匯出**：開啟 iOS 的 iPhone 裝置支援。

### 階段 2：另一台 iPhone／Android 無線搖桿與家長遙控台

- **雙機角色**：同一個 App 內建「VR 頭顯（Host）」與「無線搖桿（Controller）」模式，支援 iPhone、Android 與 iPad 跨平台互通。
- **連線協定**：兩台裝置連同一個 Wi-Fi 或由其中一台開個人熱點，採點對點 Unicast UDP（免 iOS Multicast 特權）。VR 機顯示 IP 末碼與完整 IP，控制機輸入末碼或一鍵重連上次 IP／熱點閘道 IP，以 60Hz 傳輸標準化控制值與設定狀態；VR 機設 0.3 秒心跳逾時保護。
- **搖桿／體感操縱版面**：控制機維持螢幕常亮並僅繪製輕量 2D 介面，複用 [motion_controls.gd](../what-the-fun-car/scripts/motion_controls.gd)（Android 端補齊實機軸向校準）在本機換算重力傾斜為飛行操縱桿／方向盤，並提供虛擬搖桿與大按鍵（鳴笛、互動特效、一鍵置中）。
- **家長副駕駛／遙控版面**：小孩戴著 Cardboard 盒時，家長可在控制機即時調整 IPD、畸變強度、一鍵重新置中、切換鳥／飛機載具、切換觀光／頭控／搖桿模式與暫停。
- **平台匯出**：iOS 匯出加入 `NSLocalNetworkUsageDescription`；依實測手機補上 Android 匯出設定。

### 階段 3：Switch Joy-Con 支援

- 支援單支橫拿或雙支 Joy-Con 藍牙配對：搖桿控制轉向與爬升／俯衝（頭部自由環顧），按鍵對應一鍵置中、切換載具、切換操控模式與鳴笛。
- 於 iOS 實機接入 `Input.get_joy_gravity()` 驗證體感操縱桿與方向盤操作。

### 階段 4：擴展至鐵路與車輛駕駛

- 將 VR 雙眼模組、雙機無線體感方向盤與 Joy-Con 輸入套用至 Alder Vale 鐵路、Sunlit Room 與 Port Alder 自由駕駛。
- 補齊第一人稱簡易 3D 駕駛艙框（車頭、A 柱、方向盤或火車駕駛台），並將關鍵 2D `CanvasLayer` 儀表改以 3D `SubViewport` 面板呈現在車內空間。

## 各階段驗收重點

1. **階段 1**：桌面與 iPhone 實機可顯示左右分割與畸變調整；3DoF 轉頭與 3 秒自動置中正常；頭控可平滑轉向爬升、地平線鎖定不隨機身翻滾；低空接近海面與建物自動拉升不墜機；既有平板飛行模式不受影響。
2. **階段 2**：兩台裝置於同 Wi-Fi 或其中一台熱點下可透過 Unicast UDP（IP 末碼／記憶重連／熱點閘道）連線；控制機傾斜（含 Android 實機軸向校準）與大按鍵能低延遲操控 VR 機飛行；家長版面調整 IPD、置中與換載具即時生效；逾時斷線時 VR 機自動歸零輸入並退回自動平飛或暫停。
3. **階段 3**：Joy-Con 搖桿與按鍵在目標手機可操控飛行；iOS 實機可讀到 `has_joy_motion_sensors()` 並完成體感轉向。
4. **階段 4**：鐵路與指定駕駛地圖於 VR 雙眼模式可清楚讀取 3D 車內儀表並以雙機手機方向盤或 Joy-Con 完成行駛。
