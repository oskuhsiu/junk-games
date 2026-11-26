# 05 — 完成四款飛機與全車隊的起降調校

**What to build** 為 Garage → Fly 內可選載具逐車定案接地條件與起飛方式。依照尺寸、可達地速與起飛距離配置滑跑或短時噴射，讓健康載具落地後有可實際達成的起飛路徑。

**Blocked by** [04 — Excavator 與 Forklift 可短時噴射起飛](04-boost-takeoff.md)

**Status** `ready-for-agent`

**aye** `t-a550d2cf68873ce2260e`

[起降規格](../wtfc-flight-landing-takeoff-spec.md)

- [ ] 逐車用實際地面操控量測地速和起飛距離，記錄可用表面、接地速度、下沉率、姿態限制、起飛方式與門檻。優先量測 Street Sweeper、Baggage Tug、Farm Tractor、Mobile Crane 是否需噴射輔助。保留原有道路檔位及限速。
- [ ] Airplane、Biplane、Twin Turboprop、Jet Airliner 各自從 Alder Airfield 跑道入口進場、接地、煞停後再起飛。跑道留有離地餘裕，大型機的支撐面套用自己的尺寸和姿態條件。
- [ ] 既有飛車選項逐車確認正常落地後能駕駛，且可在對應地面達成所設定的起飛方式。另驗證 Rally Pickup 由平地開上道路，以及噴射代表車由巡航減速接地再離地。
- [ ] 以受損代表車重跑地面加速與起飛可用判定，確認仍反映實際動力與速度。既有巡航操控和其他模式的道路性能維持原有行為。
