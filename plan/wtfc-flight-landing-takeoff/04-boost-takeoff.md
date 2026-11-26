# 04 — Excavator 與 Forklift 可短時噴射起飛

**What to build** 低速工作車降落後能照常開動，並以自己可達的低速和 `BOOST TAKE OFF` 再次離地。短時向前及向上推力沿用 Fly 的起飛控制、碰撞與重生流程。

**Blocked by** [03 — Airplane 與 Rally Pickup 達速後滑跑起飛](03-rolling-takeoff.md)

**Status** `ready-for-agent`

**aye** `t-ebda07ab2867670ec58b`

[起降規格](../wtfc-flight-landing-takeoff-spec.md)

- [ ] Excavator 與 Forklift 可從巡航進場、落地、正常開動，並在達到可重現的低速前進門檻後用桌面 `F` 或 iPad `BOOST TAKE OFF` 離地。
- [ ] 噴射從當下速度爬升，推力在中止、完成離地交接或逾時時結束。倒車、懸空、長按及起飛中的再次輸入不能續噴。重新穩定接地、放開操作並再次達速後可以再用。
- [ ] 離地前煞車可中止，失去穩定爬升時保留動量並按實際接觸處理。噴射途中撞障及撞地遵循既有的車損與爆炸規則。暫停凍結噴射時間，Restart 和爆炸重生清除推力與起飛狀態。
- [ ] 從 Garage → Fly 實際測試兩款車的完整循環、一次中止重試、一次空中重按及一次噴射撞障。驗證所選門檻不需要調高原有道路限速。
