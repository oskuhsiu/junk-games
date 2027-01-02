extends "res://tests/dispatch_shift_smoke.gd"

const Wallet = preload("res://scripts/metro_wallet.gd")
const Shift = preload("res://tests/metro_shift_check.gd")


func _run() -> void:
	var storage := DirAccess.create_temp("metro-wallet")
	var path := storage.get_current_dir().path_join("record.cfg")
	root.size = Vector2i(1280, 800)
	var old := ConfigFile.new()
	old.set_value("driving", "language", AppLocale.LanguageMode.EN)
	old.save(path)
	await _launch(path)
	var hud := game.hud
	_tap(hud._garage_preferences)
	_check(hud._preference_values[&"metro_rules"].text == "Off", "Old preferences load with Metro rules off")
	var enable := hud._preference_groups[&"Controls"].get_node("metro_rules_increase") as Button
	_tap(enable)
	_key(KEY_ESCAPE)
	_tap(hud._garage_preferences)
	_check(hud._preference_values[&"metro_rules"].text == "Off", "Cancel leaves the option off")
	_tap(enable)
	_tap(hud._preference_apply)
	game.queue_free()
	await _frames(2)
	await _launch(path)
	hud = game.hud
	_select_vehicle("mail_van")
	_tap(hud._metro_duty_button)
	await _frames(24)
	if _check(game.metro_rules_active and hud._metro_balance.is_visible_in_tree(), "Applied option persists through launch into a Garage assignment"):
		await _mail()
		await _passengers()
		await _pause_setting()
	_check(Wallet.new(path).balance == 17, "The local account survives vehicle, preference and trip resets")
	_check_bookkeeping(storage.get_current_dir().path_join("separate.cfg"))
	game.queue_free()
	await _frames(2)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro wallet: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _launch(path: String) -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = path
	root.add_child(game)
	game._shift_random.seed = 2711
	await _frames(3)


func _park_at(point: Vector2, direction := Vector2.UP) -> void:
	var pose := Transform3D(Basis.looking_at(Vector3(direction.x, 0, direction.y)), Vector3(point.x, 0.76, point.y))
	game.car.reset_to(pose)
	await _frames(22)


func _mail() -> void:
	var hud := game.hud
	for i in 3:
		await _park_at(game.track.nav_target_pos)
		_tap(hud._work_button)
		_key(KEY_F)
		await _frames(45)
		_check(game.duty.work_done == i + 1 and game.metro_wallet.balance == (8 if i == 2 else 0), "Only the third delivery earns $8")
	_check(await Shift.next_order(game) and game.metro_wallet.balance == 8, "Redispatch does not pay twice")
	_key(KEY_P)
	_tap(hud._metro_wallet_button)
	_check(hud._overlay_kind == "metro_wallet" and hud._metro_wallet_rows[0].text.contains("$8"), "The pause statement shows the completed order")
	_tap(hud._metro_wallet_rows[0])
	_key(KEY_ESCAPE)
	_check(not game.running and hud._overlay_kind == "pause", "Statement back preserves the paused shift")
	_key(KEY_P)
	await _park_at(game.track.nav_target_pos)
	_key(KEY_F)
	await _frames(44)
	_key(KEY_R)
	await _frames(15)
	_check(game.duty.work_done == 0 and game.metro_wallet.balance == 8, "Abandoning incomplete mail gives no income")


func _passengers() -> void:
	await _start_metro_drive("city_bus")
	var bus := (game.track as City).bus_service
	for stop: String in ["midtown_plaza", "financial_core"]:
		var anchor := bus.stop_state(stop).anchor
		await _park_at(anchor.pos, anchor.dir)
		await _frames(104)
	_check(bus.fare_total == 2 and game.metro_wallet.balance == 10, "Two complete alightings add $2 to the wallet")
	_key(KEY_R)
	await _frames(10)
	_check(bus.fare_total == 0 and game.metro_wallet.balance == 10, "Bus gross restarts independently of net income")
	await _start_metro_drive("metro_taxi")
	var taxi := (game.track as City).taxi_service
	var hailer := taxi.hailers[1]
	await _park_at(hailer.pickup.pos, hailer.pickup.dir)
	await _frames(32)
	if not _check(taxi.active_fare == hailer and hailer.base_fare == 5, "Pick up a cross-city fare"):
		return
	taxi.trip_remaining = hailer.duration * 0.3
	await _park_at(hailer.destination.pos, hailer.destination.dir)
	await _frames(38)
	_check(taxi.fare_total == 7 and game.metro_wallet.balance == 17, "A $5 fare with $2 in tips pays exactly $7")
	_key(KEY_P)
	game.hud.open_preferences(game._driving_preferences)
	game.hud._adjust_preference(&"language", -1)
	game.hud._apply_preferences()
	_key(KEY_P)
	await _frames(8)
	_check(game.hud._metro_balance.text.contains("$17") and game.metro_wallet.history.size() == 4, "Language refresh never replays transit receipts")


func _pause_setting() -> void:
	var hud := game.hud
	_key(KEY_P)
	_tap(hud._pages["pause"].get_node("PauseSettings"))
	hud._reset_preferences()
	_tap(hud._preference_apply)
	_key(KEY_P)
	await _frames(4)
	_check(game.metro_rules_active and hud._metro_balance.is_visible_in_tree(), "Pause defaults apply on the next drive")
	_key(KEY_R)
	await _frames(8)
	_check(not game.metro_rules_active and not hud._metro_balance.is_visible_in_tree(), "Restart picks up the new option")
	_key(KEY_P)
	_check(not hud._metro_wallet_button.is_visible_in_tree(), "Disabled Metro hides the statement")


func _check_bookkeeping(path: String) -> void:
	var wallet := Wallet.new(path)
	var id := wallet.open_case("crash", -6)
	wallet.settle(id)
	_check(wallet.balance == 0 and wallet.due == 4 and wallet.history[-1].waived == 2, "A $6 bill without cash leaves $4 due and waives $2")
	wallet.earn(1, "bus", 1)
	_check(wallet.balance == 0 and wallet.due == 3, "The next passenger repays one dollar")
	wallet.earn(2, "duty", Wallet.DUTY_PAY)
	_check(wallet.balance == 5 and wallet.due == 0 and wallet.history[-1].repaid == 3, "A duty repays $3 and credits $5")
	wallet.earn(2, "duty", Wallet.DUTY_PAY)
	wallet = Wallet.new(path)
	wallet.earn(2, "duty", Wallet.DUTY_PAY)
	_check(wallet.balance == 5 and wallet.history.size() == 3 and wallet.history[-1].amount == 8,
		"Repeating a completed duty before and after reload keeps one $8 receipt")
	for i in range(3, 15):
		wallet.earn(i, "bus", 1)
	var camera := wallet.open_case("camera", -2, "Midtown")
	wallet = Wallet.new(path)
	_check(wallet.balance == 15 and wallet.pending.is_empty() and wallet.history.size() == 10, "Recovery settles a pending ticket and retains ten receipts")
	wallet.earn(1, "bus", 1)
	wallet.settle(id)
	wallet.settle(camera)
	wallet = Wallet.new(path)
	_check(wallet.balance == 15 and wallet.history.size() == 10, "Replaying old transactions cannot repeat payments or charges")
