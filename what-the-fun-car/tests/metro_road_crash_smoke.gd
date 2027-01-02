extends "res://tests/dispatch_shift_smoke.gd"

const Crash = preload("res://scripts/metro_road_crash.gd")
const Wallet = preload("res://scripts/metro_wallet.gd")

var storage := DirAccess.create_temp("metro-road-crashes")
var contacts := PackedFloat32Array()


func _run() -> void:
	root.size = Vector2i(1280, 800)
	for id: String in ["family_sedan", "box_truck", "city_bus"]:
		var path := storage.get_current_dir().path_join(id + ".cfg")
		var preferences := ConfigFile.new()
		preferences.set_value("driving", "language", AppLocale.LanguageMode.ZH_TW if id == "box_truck" else AppLocale.LanguageMode.EN)
		preferences.set_value("driving", "metro_rules", 1)
		preferences.save(path)
		Wallet.new(path).earn(1, "duty", 8)
		game = preload("res://scenes/main.tscn").instantiate()
		game.record_path = path
		root.add_child(game)
		await _frames(3)
		game._shift_random.seed = 51923
		if await _start_metro_drive(id):
			if id == "family_sedan":
				await _contact_cases(game.track as City)
				_station_recovery(game.track as City)
			await _drive_into_car(id)
		game.queue_free()
		await _frames(2)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro road crashes: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _contact_cases(city: City) -> void:
	game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(65.5, 0.76, -118.0)))
	city.actors.refresh_traffic(game.car.global_position)
	var traffic: PhysicsBody3D
	for frame in 60:
		await physics_frame
		for driver in city.actors.traffic_cars:
			if driver.kind == 0 and driver.speed > 0.0 and driver.pos.distance_to(game.car.global_position) <= 160.0:
				traffic = driver.body
				break
		if traffic != null:
			break
	if not _check(traffic != null and not traffic.damage.collider.disabled, "A moving sedan enters the near circle on Financial Boulevard for the fault cases"):
		return
	var wallet := Wallet.new(storage.get_current_dir().path_join("cases.cfg"))
	wallet.earn(1, "duty", 20)
	var crash := Crash.new()
	var parked := city.actors.parked_bodies[0]
	var car := city.actors.parked_bodies[1]
	var point := parked.position
	crash.contact(parked, Vector3.FORWARD * 2.9, Vector3.ZERO, Vector3.BACK, point)
	crash.contact(parked, Vector3.RIGHT * 20.0, Vector3.ZERO, Vector3.BACK, point)
	crash.contact(city.actors.signal_root.get_child(0), Vector3.FORWARD * 10, Vector3.ZERO, Vector3.BACK, point)
	_check(not crash.active, "Glancing impacts, a 2.9 m/s tap and hitting a street fixture do not open a case")
	crash.contact(traffic, Vector3.ZERO, Vector3.FORWARD * 8, Vector3.FORWARD, point)
	_check(crash.active and not crash.advance(0.5, wallet), "Rear-end contact calls for help and leaves the chain open")
	crash.contact(parked, Vector3.FORWARD * 7, Vector3.ZERO, Vector3.BACK, point)
	_check(crash.advance(0.5, wallet), "The chain closes one second after first contact")
	crash.settle(wallet)
	_check(wallet.balance == 20 and wallet.points == 0 and wallet.history[-1].involved == 2
			and wallet.history[-1].responsible == 0, "Being pushed into a third vehicle costs nothing")
	crash.contact(traffic, Vector3.FORWARD * 2, Vector3.BACK * 2, Vector3.BACK, point)
	crash.advance(1.0, wallet)
	crash.settle(wallet)
	_check(wallet.balance == 17 and wallet.points == 1, "The exact half-share and 2 m/s threshold assigns fault")
	crash.contact(parked, Vector3.BACK * 3, Vector3.ZERO, Vector3.FORWARD, point)
	crash.advance(0.1, wallet)
	crash.contact(parked, Vector3.BACK * 4, Vector3.ZERO, Vector3.FORWARD, point)
	crash.contact(car, Vector3.BACK * 3, Vector3.ZERO, Vector3.FORWARD, point)
	crash.contact(traffic, Vector3.FORWARD * 4, Vector3.ZERO, Vector3.BACK, point)
	crash.advance(0.9, wallet)
	var station := crash.settle(wallet)
	var bill := wallet.history[-2]
	_check(bill.kind == "crash" and bill.involved == 3 and bill.responsible == 2 and bill.balance == 14
			and bill.prior_points == 1, "Reversing at 3 m/s into two vehicles, pressing and rebounding charges one crash fee and two points")
	_check(station.kind == "station" and station.id == bill.id and station.debited == 3 and station.crash_debited == 3
			and wallet.points == 0 and wallet.balance == 11 and wallet.history.size() == 5, "The third point adds one same-case station fee and clears the count")
	var chain := Wallet.new(storage.get_current_dir().path_join("chain.cfg"))
	crash.contact(parked, Vector3.FORWARD * 6, Vector3.ZERO, Vector3.BACK, point)
	crash.advance(0.2, chain)
	crash.contact(traffic, Vector3.ZERO, Vector3.FORWARD * 8, Vector3.FORWARD, point)
	crash.advance(0.2, chain)
	crash.contact(car, Vector3.FORWARD * 4, Vector3.ZERO, Vector3.BACK, point)
	crash.advance(0.6, chain)
	crash.settle(chain)
	_check(chain.history.size() == 1 and chain.history[0].involved == 3 and chain.history[0].responsible == 1
			and chain.points == 1 and chain.due == 3, "A later rear-end push into a third car cannot add fault to the initial collision")
	crash.contact(traffic, Vector3.ZERO, Vector3.FORWARD * 8, Vector3.FORWARD, point)
	crash.contact(parked, Vector3.FORWARD * 6, Vector3.ZERO, Vector3.BACK, point)
	crash.contact(car, Vector3.FORWARD * 6, Vector3.ZERO, Vector3.BACK, point)
	crash.advance(1.0, chain)
	crash.settle(chain)
	_check(chain.history[-1].involved == 3 and chain.history[-1].responsible == 2,
			"Independent simultaneous contacts use their own pre-impact speeds regardless of callback order")
	_check(chain.due == 4 and chain.history[-1].crash_waived == 2 and chain.history[-1].waived == 3,
			"Each fee reports its own waiver when only one more dollar can be owed")
	parked.apply_cannon_hit(Vector3.FORWARD, point)
	parked.apply_cannon_hit(Vector3.FORWARD, point)
	await process_frame
	crash.contact(parked, Vector3.FORWARD * 9, Vector3.ZERO, Vector3.BACK, point)
	_check(parked.damage.wrecked and parked.damage.collider.disabled and not crash.active, "An already wrecked vehicle is excluded")
	car.apply_cannon_hit(Vector3.FORWARD, car.position)
	car.apply_cannon_hit(Vector3.FORWARD, car.position)
	city.reset_road_props()
	await process_frame
	_check(not parked.damage.wrecked and not parked.damage.collider.disabled, "Reset restores the parked car for physical impacts")
	_check(not car.damage.wrecked and not car.damage.collider.disabled, "Reset on the impact frame restores a parked collider after pending physics changes")


func _station_recovery(city: City) -> void:
	for prior in 3:
		var path := storage.get_current_dir().path_join("interrupted-%d.cfg" % prior)
		var account := Wallet.new(path)
		var crash := Crash.new()
		account.earn(1, "duty", 8)
		account.settle(account.open_case("camera", -2))
		for earlier in prior:
			var target := city.actors.parked_bodies[earlier]
			crash.contact(target, Vector3.FORWARD * 6, Vector3.ZERO, Vector3.BACK, target.position)
			crash.advance(1.0, account)
			crash.settle(account)
		for i in range(prior, 3):
			var target := city.actors.parked_bodies[i]
			crash.contact(target, Vector3.FORWARD * 6, Vector3.ZERO, Vector3.BACK, target.position)
			crash.advance(0.1, account)
		var case_id: int = account.pending[0].id
		var resumed := Wallet.new(path)
		_check(resumed.pending.is_empty() and resumed.points == 0 and resumed.history.size() == prior + 4
				and resumed.history[-2].id == case_id and resumed.history[-2].kind == "crash"
				and resumed.history[-1].id == case_id and resumed.history[-1].kind == "station"
				and resumed.history[-1].prior_points == prior and resumed.history[-1].responsible == 3 - prior,
				"Reloading an interrupted chain from %d prior points completes both line items together" % prior)
		resumed.settle(case_id)
		var again := Wallet.new(path)
		_check(again.balance == 0 and again.due == mini(4, 3 * prior) and again.history.size() == prior + 4,
				"Replaying a completed crash cannot charge either fee again")


func _drive_into_car(id: String) -> void:
	var wallet := game.metro_wallet
	var parked := (game.track as City).actors.parked_bodies[0]
	var car := game.car
	var sample := func(target: PhysicsBody3D, velocity: Vector3, other: Vector3, normal: Vector3, _point: Vector3) -> void:
		if target == parked:
			contacts.append((other - velocity).dot(normal))
	car.road_contact.connect(sample)
	var half := (car._road_hull.shape as BoxShape3D).size.z * 0.5 - car._road_hull.position.z
	var pose := parked.global_transform.translated_local(Vector3(0.0, 0.76, half + parked.damage.hull.z * 0.5 + 0.3))
	for speed: float in [2.9, 3.1]:
		contacts.clear()
		car.reset_to(pose)
		await _frames(20)
		car.linear_velocity = -car.global_basis.z * speed
		await _frames(25)
		if not _check(not contacts.is_empty() and absf(contacts[0] - speed) < 0.1, id + " physically contacts the parked car at the requested speed"):
			return
		print("%s normal speed %.3f m/s" % [id, contacts[0]])
		if speed < 3.0:
			_check(wallet.pending.is_empty() and wallet.balance == 8 and wallet.points == 0, id + " keeps the original light impact response")
			_key(KEY_R)
			await _frames(15)
	_check(parked.damage.wrecked == (id == "city_bus"), "A newly wrecked parked car counts and box truck damage rules stay unchanged")
	if not _check(wallet.pending.size() == 1 and wallet.points == 1 and car.braking, id + " brakes immediately and opens a single crash report"):
		return
	_key(KEY_P)
	await _frames(70)
	_check(wallet.pending.size() == 1 and wallet.balance == 8, "Pausing does not finish the crash")
	_key(KEY_P)
	for frame in 720:
		if wallet.pending.is_empty():
			break
		await process_frame
	_check(wallet.history.size() == 2 and wallet.history[-1].kind == "crash" and wallet.history[-1].amount == -3
			and wallet.balance == 5 and wallet.points == 1, id + " incurs exactly one $3 fee and one point")
	var notice := game.hud._message.text
	_check(notice.contains("$3") and notice.contains("涉事 1 輛 · 有責 1 輛" if id == "box_truck" else "1 involved · 1 at fault"),
			"The driver sees the vehicle counts and fee in the selected language")
	_key(KEY_R)
	await _frames(25)
	_check(wallet.history.size() == 2 and wallet.pending.is_empty() and wallet.points == 1, "Restart preserves the charge without creating a new incident")
