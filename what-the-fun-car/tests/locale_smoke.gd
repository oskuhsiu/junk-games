extends SceneTree

const Network := preload("res://scripts/alder_rail_network.gd")
const City := preload("res://scripts/metro_city.gd")
const Roads := preload("res://scripts/metro_city_roads.gd")
const Transit := preload("res://scripts/metro_city_transit.gd")
const Stock := preload("res://scripts/alder_rail_stock.gd")
const METRO_NAMES_ZH := {
	"Midtown Strip": "中城商業區",
	"Financial Core": "金融核心區",
	"Civic Circle": "凱旋圓環區",
	"Uptown Park": "上城公園區",
	"Old Town Alleys": "舊城巷弄區",
	"Transit Quarter": "轉運站區",
	"Arts District": "東城藝文區",
	"Harborfront": "海濱港灣區",
	"West End": "西城區",
	"East Shore": "東岸區",
	"Northgate": "北門區",
	"Southbank": "南岸區",
	"North Heights": "北城高地",
	"Foundry Row": "鑄造街",
	"Quayside": "碼頭區",
	"South Gardens": "南城花園",
	"Midtown Plaza": "中城廣場",
	"Central Terminal": "中央轉運站",
	"Arts Museum": "美術館廣場",
	"Harbor Pier": "海濱碼頭",
	"Old Town Market": "舊城市場",
	"M1 City Loop": "M1 都會環線",
	"M2 Diagonal Express": "M2 對角快線",
	"M3 Harbor Ring": "M3 海濱環城線",
	"M4 West Loop": "M4 西城環線",
	"M5 North Loop": "M5 北城環線",
	"M6 East Loop": "M6 東岸環線",
	"M7 South Loop": "M7 南城環線",
	"Metro Plaza": "大都會廣場",
	"Apex Plaza": "頂峰廣場",
	"Midtown Cinema": "中城戲院",
	"Grand Hotel": "大飯店",
	"Civic Gallery": "市民藝廊",
	"Liberty Cafe": "自由咖啡館",
	"Botanical Gate": "植物園入口",
	"Pond Walk": "池畔步道",
	"Market Hall": "市場大廳",
	"Lantern Lane": "燈籠巷",
	"Terminal West": "轉運站西口",
	"Railway Hotel": "鐵道旅館",
	"Sculpture Court": "雕塑廣場",
	"Arts Bookshop": "藝文書店",
	"Beacon Walk": "燈塔步道",
	"Harbor Cafe": "港灣咖啡館",
	"Cedar Square": "雪松廣場",
	"Cedar Library": "雪松圖書館",
	"Shore Market": "東岸市場",
	"East Promenade": "東岸步道",
	"Northgate Mall": "北門購物中心",
	"North Depot": "北城車庫",
	"Southbank Market": "南岸市場",
	"River Steps": "河畔階梯",
	"Summit Lodge": "山頂旅館",
	"Heights Lookout": "高地觀景台",
	"Brickworks": "磚廠",
	"Foundry Gate": "鑄造廠大門",
	"Quay Wharf": "貨運碼頭",
	"Crane Yard": "起重機場",
	"Garden Terrace": "花園露臺",
	"Rose Gate": "玫瑰園入口",
}
const METRO_STOPS_ZH := {
	"Financial Core": "金融中心",
	"Civic Circle": "凱旋圓環",
	"Uptown Park": "上城公園",
	"West End": "西城",
	"East Shore": "東岸",
	"Northgate": "北門",
	"Southbank": "南岸",
	"Quayside": "貨櫃碼頭",
}
const METRO_SIGN_CODES := {
	"Midtown Plaza": "M1", "Financial Core": "M1 · M2", "Civic Circle": "M1 · M2 · M4",
	"Uptown Park": "M1 · M3", "Central Terminal": "M1 · M3 · M5", "Arts Museum": "M2 · M3 · M6",
	"Harbor Pier": "M1 · M2 · M3 · M7", "Old Town Market": "M2 · M3",
	"West End": "M4", "Foundry Row": "M4", "Northgate": "M5", "North Heights": "M5",
	"East Shore": "M6", "Quayside": "M6", "Southbank": "M7", "South Gardens": "M7",
}
const METRO_UI_ZH := {
	"Delivery Scooter": "外送速克達",
	"Meal Pickup": "外送取餐",
	"ROASTERY": "咖啡烘焙坊",
	"Park in the pickup bay": "停在取餐格內",
	"Loading the meal": "取餐裝箱中",
	"COLLECT": "取餐",
	"Meal Delivery": "餐點外送",
	"Lantern Festival": "燈會散場",
	"Main · Short & busy": "正門 · 近路車多",
	"Side · Long & quiet": "側門 · 繞路車少",
	"Harbor Soup": "港邊送湯",
	"Regatta vendor": "帆船賽攤主",
	"Soup spilled": "湯灑了",
	"Customer": "收件人",
	"Park in the delivery bay": "停在送餐格內",
	"Handing over the meal": "交餐中",
	"DELIVER": "送餐",
	"TURN LEFT": "左轉", "TURN RIGHT": "右轉", "ROUNDABOUT": "進入圓環",
	"STRAIGHT": "直行", "ARRIVING": "即將抵達",
	"GPS ON": "GPS 開", "GPS OFF": "GPS 關", "DEST": "地標", "FARE": "找乘客",
	"GPS ON  /  N": "GPS 開  /  N", "GPS OFF  /  N": "GPS 關  /  N",
	"DEST  /  L": "地標  /  L", "FARE  /  L": "找乘客  /  L",
	"BUS STOP": "公車停靠區", "ALIGHTING": "乘客下車中", "BOARDING": "乘客上車中",
	"BUS FULL": "公車已滿", "ALL ABOARD": "全員上車", "PERFECT STOP": "完美停靠",
	"PERFECT STOP · ALL ABOARD": "完美停靠 · 全員上車",
	"RUSH HOUR · CENTRAL TERMINAL": "尖峰人潮 · 中央轉運站",
	"HOLD ON!  ·  ROUGH BUMP": "抓緊了！  ·  猛烈碰撞",
	"MID ×2 · FIN ×1 · CIVIC ×1 · UPT ×1": "中城 ×2 · 金融 ×1 · 圓環 ×1 · 公園 ×1",
	"CENT ×1 · ARTS ×1 · PIER ×1 · OLD ×1": "轉運 ×1 · 藝文 ×1 · 碼頭 ×1 · 舊城 ×1",
	"TAXI": "計程車", "VACANT": "空車", "LATE": "已超時",
	"SHORT $3": "短程 $3", "CROSS $5": "跨區 $5", "VIP $8": "特快 $8",
	"PICKING UP": "接客中", "DROPPING OFF": "乘客下車中",
	"PASSENGER ABOARD  ·  LIBERTY CAFE": "乘客已上車  ·  自由咖啡館",
	"CAREFUL!  ·  ROUGH RIDE": "小心駕駛！  ·  行車顛簸",
	"ARRIVED  ·  HARBOR PIER": "已抵達  ·  海濱碼頭",
	"TAXI!  ·  MIDTOWN CINEMA": "計程車！  ·  中城戲院",
	"DROP · SCULPTURE COURT": "下車 · 雕塑廣場",
	"5 HAILERS · MIDTOWN CINEMA": "5 位乘客招手 · 中城戲院",
	"105 s": "105 秒", "%d s": "%d 秒",
	"+$12  ·  $8 + $2 FAST + $1 SMOOTH + $1 STREAK": "+$12  ·  $8 + $2 快速 + $1 平穩 + $1 連勝",
	"+$5  ·  $3 + $1 TIMELY + $1 SMOOTH": "+$5  ·  $3 + $1 準時 + $1 平穩",
	"+$2  ·  LATE FARE": "+$2  ·  超時車資",
	"Roundabout, diagonals, waterfront promenade.\nBus stops, taxi fares and GPS route assist.":
		"圓環、對角大道與海濱步道。\n公車站、計程車載客與 GPS 路線輔助。",
}

var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String, data: Dictionary = {}) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("%s %s" % [label, JSON.stringify(data)])


func _run() -> void:
	_verify_os_detection()
	_verify_metro_translations()
	await _verify_live_ui_and_persistence()
	OS.delay_msec(120)
	await process_frame
	AppLocale.system_locale_override = ""
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("%s Locale & Whimsical Stations: %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _verify_os_detection() -> void:
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	for zh_locale in ["zh", "zh_TW", "zh_HK", "zh_MO", "zh_Hant", "zh-Hant-TW", "zh_CN", "zh_SG"]:
		AppLocale.system_locale_override = zh_locale
		_check(AppLocale.is_zh(), "Chinese OS locale activates Traditional Chinese", {"locale": zh_locale})
	for other_locale in ["en", "en_US", "en_GB", "ja_JP", "fr_FR", "de_DE", "ko_KR"]:
		AppLocale.system_locale_override = other_locale
		_check(not AppLocale.is_zh(), "Non-Chinese OS locale activates English", {"locale": other_locale})
	AppLocale.system_locale_override = "en_US"
	AppLocale.set_mode(AppLocale.LanguageMode.ZH_TW)
	_check(AppLocale.is_zh(), "Manual Traditional Chinese overrides English OS")
	AppLocale.system_locale_override = "zh_TW"
	AppLocale.set_mode(AppLocale.LanguageMode.EN)
	_check(not AppLocale.is_zh(), "Manual English overrides Chinese OS")
	var network := Network.new()
	AppLocale.set_mode(AppLocale.LanguageMode.ZH_TW)
	var expected_zh := [
		"橡果小鎮", "蘋果風車", "泡泡溪小鎮", "綿羊牧場", "海鷗燈塔", "螃蟹碼頭",
		"松鼠森林", "貝殼海灣", "紅磚煙囪", "蝴蝶花谷", "青蛙蘆葦塘", "積木石頭谷",
		"西側拱廊站", "圖書館廣場站", "中央市場站", "燈籠步道站", "花園廣場站", "東側拱廊站"
	]
	_check(network.stations.size() == expected_zh.size(), "All eighteen railway stations have expected translations")
	for index in network.stations.size():
		var station := network.stations[index]
		var translated := AppLocale.t(station.label)
		_check(translated == expected_zh[index], "Whimsical station translates to Traditional Chinese", {"id": station.id, "got": translated})
		if station.kind == "metro_underground":
			_check(AppLocale.EXACT_ZH.get(station.label.to_upper()) == translated, "Underground station uses its exact Traditional Chinese name", {"id": station.id})
			_check_bundled_glyphs(AppLocale.title_font(), translated)
			_check_bundled_glyphs(AppLocale.body_font(), translated)
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	AppLocale.system_locale_override = ""


func _verify_metro_translations() -> void:
	var names: Array[String] = []
	_check(Roads.bus_stop_anchors().size() == 16 and Roads.taxi_poi_anchors().size() == 32, "All sixteen stops and thirty-two taxi locations participate in localization")
	for stop in Roads.bus_stop_anchors():
		names.append(stop.name)
		names.append(stop.district)
	var taxi_names := {}
	for poi in Roads.taxi_poi_anchors():
		names.append(poi.name)
		taxi_names[poi.name] = true
	_check(taxi_names.size() == 32, "Taxi riders can distinguish all thirty-two locations by name")
	_check(Transit.BusService.ROUTES.keys() == ["M1", "M2", "M3", "M4", "M5", "M6", "M7"], "Bus routes use the seven published codes in order")
	for code: String in Transit.BusService.ROUTES:
		var route: Dictionary = Transit.BusService.ROUTES[code]
		_check(route.code == code and route.name.begins_with(code + " "), "Line name shows the matching code", {"route": route.name})
		names.append(route.name)
		names.append(route.code)
	for turn: Array in DrivingHud.METRO_TURNS.values():
		_check(METRO_UI_ZH.has(turn[0]), "Locale smoke covers the GPS turn " + turn[0])
	AppLocale.set_mode(AppLocale.LanguageMode.ZH_TW)
	for source in names:
		if Transit.BusService.ROUTES.has(source):
			_check(AppLocale.t(source) == source, "Route codes are unchanged in Traditional Chinese", {"code": source})
			continue
		var expected: String = METRO_NAMES_ZH.get(source, "")
		var translated := AppLocale.t(source)
		_check(not expected.is_empty() and translated == expected and AppLocale.t(source.to_upper()) == expected, "Metro name translates in title case and uppercase", {"source": source, "text": translated})
		_check_bundled_glyphs(AppLocale.body_font(), translated)
		_check_bundled_glyphs(AppLocale.title_font(), translated)
	for stop in Roads.bus_stop_anchors():
		var source: String = stop.name
		var expected: String = METRO_STOPS_ZH.get(source, METRO_NAMES_ZH[source])
		var translated := AppLocale.t(source, true)
		_check(translated == expected and AppLocale.t(source.to_upper(), true) == expected, "Bus stops use their own name in both cases", {"stop": source, "text": translated})
		_check_bundled_glyphs(AppLocale.title_font(), translated)
	_check(AppLocale.t("RUSH HOUR · FINANCIAL CORE", true) == "尖峰人潮 · 金融中心" and AppLocale.t("ARRIVED  ·  CIVIC CIRCLE", true) == "已抵達  ·  凱旋圓環", "Rush and arrival toasts use stop names")
	for source: String in METRO_UI_ZH:
		var translated := AppLocale.t(source)
		_check(translated == METRO_UI_ZH[source], "Metro control or service text translates", {"source": source, "text": translated})
		_check_bundled_glyphs(AppLocale.body_font(), translated)
		_check_bundled_glyphs(AppLocale.title_font(), translated)
	AppLocale.set_mode(AppLocale.LanguageMode.EN)
	names.append_array(METRO_UI_ZH.keys())
	for source in names:
		_check(AppLocale.t(source) == source and AppLocale.t(source.to_upper(), true) == source.to_upper(), "English preserves Metro text", {"source": source})


func _verify_live_ui_and_persistence() -> void:
	var record_path := OS.get_temp_dir().path_join("wtfc-locale-%d.cfg" % OS.get_process_id())
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)
	AppLocale.system_locale_override = "zh_TW"
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	var game: Node = load("res://scenes/main.tscn").instantiate()
	game.record_path = record_path
	root.add_child(game)
	await _frames(3)
	_check(game.hud._drive_button.text == "出發  ››", "Chinese OS boots Garage into Traditional Chinese", {"drive": game.hud._drive_button.text})
	_check(game.hud._railway_button.text == "鐵路模式", "Railway button translates in Traditional Chinese", {"railway": game.hud._railway_button.text})
	_check_bundled_glyphs(game.hud._railway_button.get_theme_font("font"), game.hud._railway_button.text)
	game.hud._railway_button.pressed.emit()
	_check(game.hud._rail_route_button.text == "自由行駛" and game.hud._rail_start_button.text.contains("橡果小鎮"), "Unified railway settings localize service and starting station")
	for id in Stock.train_count():
		_check(game.hud._rail_train_button.text == AppLocale.t(String(Stock.train_spec(id).name).to_upper()), "Every train option displays its localized name", {"id": id})
		game.hud._rail_train_button.pressed.emit()
	game.hud.close_railway_selection()
	game.hud.railway_requested.emit()
	await _frames(3)
	_check(game.railway != null, "Railway launches under Traditional Chinese")
	var rail_hud = game.railway.hud
	_check(rail_hud._door.text.is_empty() and rail_hud._door.accessibility_name == "開門", "Railway door icon has a Traditional Chinese action name", {"door": rail_hud._door.accessibility_name})
	_check(rail_hud._points.text == "道岔  ⇄", "Railway points button translates to Traditional Chinese", {"points": rail_hud._points.text})
	_check(rail_hud._station.text.begins_with("橡果小鎮"), "Railway HUD shows whimsical station name at spawn", {"station": rail_hud._station.text})
	var found_zh_sign := false
	for child in game.railway.landscape.get_children():
		if child is Label3D and child.text == "橡果小鎮":
			found_zh_sign = true
			_check_bundled_glyphs(child.font, child.text)
			break
	_check(found_zh_sign, "3D platform signboard renders whimsical Traditional Chinese station name")
	rail_hud.garage_requested.emit()
	await _frames(3)

	game.hud.open_preferences(game._driving_preferences)
	game.hud._select_preferences_tab(&"Comfort")
	_check(game.hud._preference_values[&"language"].text == "系統", "Settings shows Auto language in Chinese")
	game.hud._adjust_preference(&"language", 1)
	var language_label: Label = game.hud._preference_values[&"language"]
	_check(language_label.text == "繁體中文", "Settings steps to Traditional Chinese")
	_check_bundled_glyphs(language_label.get_theme_font("font"), language_label.text)
	game.hud._adjust_preference(&"language", 1)
	_check(game.hud._preference_values[&"language"].text == "English", "Settings steps to English")
	game.hud._apply_preferences()
	await _frames(2)
	_check(game.hud._drive_button.text == "DRIVE  ››" and game.hud._railway_button.text == "RAILWAY", "Applying English immediately updates live Garage UI")
	game.hud._railway_button.pressed.emit()
	_check(game.hud._rail_route_button.text == "FREE RUN" and game.hud._rail_start_button.text.contains("ACORN TOWN"), "Applying English also updates unified railway settings")
	game.hud.close_railway_selection()
	game.queue_free()
	await _frames(2)

	var reloaded: RacingGame = load("res://scenes/main.tscn").instantiate()
	reloaded.record_path = record_path
	root.add_child(reloaded)
	await _frames(3)
	_check(reloaded._driving_preferences.values[&"language"] == AppLocale.LanguageMode.EN and reloaded.hud._drive_button.text == "DRIVE  ››", "Saved language preference persists across app restarts")
	reloaded.hud.open_preferences(reloaded._driving_preferences)
	reloaded.hud._adjust_preference(&"language", -1)
	reloaded.hud._apply_preferences()
	await _frames(2)
	_check(reloaded.hud._drive_button.text == "出發  ››", "Switching back to Traditional Chinese in Settings updates live UI")
	if await _verify_metro_ui(reloaded) != true:
		_check(false, "Metro locale and layout scenarios did not complete")
	reloaded.queue_free()
	await _frames(2)
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)


func _verify_metro_ui(game: RacingGame) -> bool:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var hud := game.hud
	var modes := {"rally_pickup_v1": "free", "patrol_car": "free", "metro_bus": "bus", "city_bus": "bus", "metro_taxi": "taxi"}
	for vehicle: String in modes:
		game._cycle_vehicle(RacingGame.VEHICLE_IDS.find(vehicle) - game.vehicle_index)
		if game.track is City:
			hud._drive_button.pressed.emit()
		else:
			hud._free_drive_button.pressed.emit()
			hud._destination_buttons[DrivingHud.Destination.METRO_CITY].pressed.emit()
		await _frames(2)
		var city := game.track as City
		if city == null or city.active_service_mode != modes[vehicle] or not game.running or RacingGame.VEHICLE_IDS[game.car.vehicle_index] != vehicle:
			_check(false, "Metro City starts with the selected vehicle", {"vehicle": vehicle})
			return false
		if city.active_service_mode == "bus":
			_board_destinations(city.bus_service, vehicle)
			city.bus_service.fare_total = 12
			game._update_metro_service(city, 0.0)
			game._update_metro_navigation(city, 0.0)
		elif city.active_service_mode == "free" and not hud._metro_duty:
			hud._metro_mode_button.pressed.emit()
		for viewport_size in [Vector2i(1280, 800), Vector2i(1024, 768)]:
			root.size = viewport_size
			await process_frame
			if city.active_service_mode == "taxi" and viewport_size.x == 1024:
				var service := city.taxi_service
				var pickup := service.hailers[2]
				service.step(0.0, pickup.pickup.pos, 0.0, true)
				service.step(Transit.TaxiService.TRANSFER_SECONDS, pickup.pickup.pos, 0.0, true)
				game._update_metro_service(city, 0.0)
				game._update_metro_navigation(city, 0.0)
			for language in [AppLocale.LanguageMode.EN, AppLocale.LanguageMode.ZH_TW]:
				var zh: bool = language == AppLocale.LanguageMode.ZH_TW
				var context := "%s %s %s" % [vehicle, viewport_size, "zh_TW" if zh else "en"]
				hud.pause_requested.emit()
				hud._pages["pause"].get_node("PauseSettings").pressed.emit()
				hud._select_preferences_tab(&"Comfort")
				hud._adjust_preference(&"language", -1 if zh else 1)
				hud._apply_preferences()
				_check(AppLocale.mode == language and game.track == city and not game.running, "Settings applies language during the same paused drive", {"case": context})
				_check_metro_live_text(hud, city, zh, context)
				if vehicle == "rally_pickup_v1":
					_check_metro_map_details(hud, zh, context)
				hud._resume_button.pressed.emit()
				await process_frame
				_check(hud.size == Vector2(viewport_size) and hud._metro_nav_panel.is_visible_in_tree() and hud._metro_status_panel.is_visible_in_tree() == (city.active_service_mode != "free"), "Metro HUD uses the requested size and mode panels", {"case": context})
				if vehicle == "rally_pickup_v1":
					_check_stop_signs(city, zh)
				if city.active_service_mode != "free" and DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--pictures"):
					await RenderingServer.frame_post_draw
					var path := "/tmp/wtfc04-locale-%s-%d-%s.png" % [vehicle, viewport_size.x, AppLocale.active_locale()]
					_check(root.get_texture().get_image().save_png(path) == OK, "Saved localized Metro HUD", {"path": path})
				hud.set_work_action("PANORAMA")
				hud.set_free_drive_damage(0.25)
				_check(hud._horn_button.visible and hud._work_button.visible and hud._siren_button.visible == (vehicle == "patrol_car"), "Metro layout includes each vehicle's utility controls", {"case": context})
				for flipped in [false, true]:
					hud.set_opposite_bottom(flipped)
					var layout_context := "%s flipped=%s" % [context, flipped]
					var gps_center := _bounds(hud._metro_gps_button).get_center()
					_check((gps_center.y > hud.size.y * 0.5) == flipped, "GPS follows the HUD orientation", {"case": layout_context})
					_check_metro_geometry(hud, game._driving_preferences, layout_context)
					_check_metro_text_fit(hud, layout_context)
				hud.set_opposite_bottom(false)
				hud._metro_gps_button.pressed.emit()
				var off := METRO_UI_ZH["GPS OFF"] if zh else "GPS OFF"
				_check(hud._metro_gps_button.text == _shortcut(off, "N") and not hud._metro_nav_panel.visible, "GPS off updates in the active language", {"case": context})
				hud._metro_gps_button.pressed.emit()
				if city.active_service_mode == "bus" and viewport_size.x == 1024:
					_check_bus_route_names(hud, city.bus_service, zh)
				if city.taxi_service.is_occupied():
					game._show_taxi_payout({"earned_delta": 12, "base_fare": 8, "speed_tip": 2, "smooth_tip": 1, "streak_bonus": 1, "overtime": false})
					var payout := "+$12  ·  $8 + $2 FAST + $1 SMOOTH + $1 STREAK"
					_check(hud._message.text == (METRO_UI_ZH[payout] if zh else payout), "Taxi payout renders in the active language", {"case": context})
		hud.pause_requested.emit()
		hud._pause_garage.pressed.emit()
	return true


func _board_destinations(service: Transit.BusService, vehicle: String) -> void:
	var pickups := {
		"metro_bus": {"M1": "harbor_pier", "M2": "arts_museum", "M3": "uptown_park", "M4": "civic_circle"},
		"city_bus": {"M1": "financial_core", "M5": "central_terminal", "M6": "arts_museum", "M7": "harbor_pier"},
	}
	var count := 0
	for code: String in Transit.BusService.ROUTES:
		if code != "M1":
			service.cycle_route()
		if not pickups[vehicle].has(code):
			continue
		var stop := service.stop_state(pickups[vehicle][code]).anchor
		service.step(0.0, stop.pos, stop.dir, 0.0, true)
		for slot in Transit.BusService.INITIAL_QUEUE:
			var event := service.step(Transit.BusService.PERFECT_TRANSFER_SECONDS, stop.pos, stop.dir, 0.0, true)
			count += 1
			_check(event.boarded_delta == 1 and service.onboard.size() == count and count <= Transit.BusService.CAPACITY, "Bus boards one passenger within capacity", {"vehicle": vehicle, "route": code, "stop": stop.name})
		service.step(0.0, stop.pos, stop.dir, 10.0, true)
		if count == Transit.BusService.CAPACITY:
			break


func _check_bus_route_names(hud: DrivingHud, service: Transit.BusService, zh: bool) -> void:
	var visited := {}
	for change in 7:
		hud._metro_mode_button.pressed.emit()
		var route := service.active_route()
		visited[route.code] = true
		var expected: String = METRO_NAMES_ZH[route.name] if zh else route.name.to_upper()
		_check(hud._message.text == expected and hud._metro_service_badge.text == route.code and hud._metro_mode_button.text == _shortcut(route.code, "L"), "Bus line change shows the localized route and matching codes", {"route": route.name, "message": hud._message.text})
	_check(visited.size() == 7, "Every line was displayed in the current language")


func _check_metro_live_text(hud: DrivingHud, city: City, zh: bool, context: String) -> void:
	var gps: String = METRO_UI_ZH["GPS ON"] if zh else "GPS ON"
	var mode: String = city.nav_mode_button_label
	var target := city.nav_target_name
	if zh:
		var name: String = METRO_NAMES_ZH[target]
		target = METRO_STOPS_ZH.get(target, name) if hud._metro_navigation.stop_names else name
	var turn: String = DrivingHud.METRO_TURNS[hud._metro_navigation.next_turn][0]
	_check(hud._lap.text == ("中城商業區" if zh else "MIDTOWN STRIP"), "District refreshes on Apply", {"case": context, "text": hud._lap.text})
	var mode_matches: bool = hud._metro_navigation.mode_button_label.is_empty() if hud._metro_duty else hud._metro_mode_button.text == _shortcut(METRO_UI_ZH.get(mode, mode) if zh else mode, "L")
	_check(hud._metro_gps_button.text == _shortcut(gps, "N") and mode_matches, "GPS and mode captions refresh on Apply", {"case": context})
	if hud._metro_duty:
		var objective := "前往現場" if zh else "Respond to the call"
		_check(hud._duty_objective.text == objective, "The current patrol objective refreshes on Apply", {"case": context})
	_check(hud._metro_target_label.text.get_slice("  ·  ", 0) == target and hud._metro_turn_text.text.begins_with((METRO_UI_ZH[turn] if zh else turn) + "  "), "GPS target and turn refresh on Apply", {"case": context})
	if city.active_service_mode == "bus":
		var details := {
			"M4": ["WEST ×2 · FDR ×1 · MID ×2 · FIN ×1 · PIER ×2 · OLD ×1 · CENT ×2 · ARTS ×1", "西城 ×2 · 鑄造 ×1 · 中城 ×2 · 金融 ×1 · 碼頭 ×2 · 舊城 ×1 · 轉運 ×2 · 藝文 ×1"],
			"M7": ["SBK ×2 · GDN ×1 · CIVIC ×2 · UPT ×1 · NGT ×2 · HTS ×1 · EAST ×2 · QUAY ×1", "南岸 ×2 · 花園 ×1 · 圓環 ×2 · 公園 ×1 · 北門 ×2 · 高地 ×1 · 東岸 ×2 · 貨櫃 ×1"],
		}
		_check(hud._metro_service_detail.text.replace("\n", " · ") == target.to_upper() + " · " + details[mode][int(zh)] and hud._metro_service_occupancy.text == "12 / 12" and hud._metro_service_badge.text == mode, "Full bus shows the stop and all eight destination counts in this batch on Apply", {"case": context, "text": hud._metro_service_detail.text})
	elif city.active_service_mode == "taxi":
		if city.taxi_service.is_occupied():
			var detail := ("下車 · " + target) if zh else ("DROP · " + target.to_upper())
			_check(hud._metro_service_detail.text == detail and hud._metro_service_badge.text == ("特快 $8" if zh else "VIP $8") and hud._metro_service_occupancy.text.ends_with(" 秒" if zh else " s"), "Occupied taxi card refreshes its destination, fare tier and countdown on Apply", {"case": context, "text": hud._metro_service_detail.text})
		else:
			_check(hud._metro_service_detail.text == ("5 位乘客招手 · 中城戲院" if zh else "5 HAILERS · MIDTOWN CINEMA") and hud._metro_service_badge.text == ("計程車" if zh else "TAXI") and hud._metro_service_occupancy.text == ("空車" if zh else "VACANT"), "Vacant taxi card refreshes on Apply", {"case": context, "text": hud._metro_service_detail.text})


func _check_stop_signs(city: City, zh: bool) -> void:
	for stop in Roads.bus_stop_anchors():
		var shelter := city.get_node("StreetFurniture/BusShelter_" + String(stop.id))
		var sign := shelter.get_node("IlluminatedBusStopSign/StopName") as Label3D
		var codes := shelter.get_node("IlluminatedBusStopSign/RouteCodes") as Label3D
		var marking := shelter.get_node("BusGroundMarking") as Label3D
		var expected: String = METRO_STOPS_ZH.get(stop.name, METRO_NAMES_ZH[stop.name]) if zh else stop.name.to_upper()
		_check(sign.text == expected and codes.text == METRO_SIGN_CODES[stop.name] and marking.text == ("公車停靠區" if zh else "BUS STOP"), "Street sign, route codes and bay marking match the live locale", {"stop": stop.name, "text": sign.text, "codes": codes.text})
		var sign_size := _sign_size(sign)
		var code_size := _sign_size(codes)
		var sign_fits := maxf(sign_size.x, code_size.x) < 3.43 and sign.position.y + sign_size.y * 0.5 <= 4.81 and codes.position.y - code_size.y * 0.5 >= 3.69
		_check(sign_fits and (sign_size.y + code_size.y) * 0.5 < sign.position.y - codes.position.y, "Stop name and route codes fit separately within the illuminated sign", {"stop": stop.name})
		var offset := Vector2(marking.position.x, marking.position.z) - Vector2(stop.pos)
		var across := offset.dot(Roads.right_of(stop.dir))
		var half := _sign_size(marking) * 0.5
		_check(across - half.x >= -Transit.BAY_SIZE.x * 0.5 + 0.18 and across + half.x < 1.24 and absf(offset.dot(stop.dir)) + half.y < Transit.BAY_SIZE.y * 0.5 - 0.18, "Marking stays inside the bay and clear of hatching", {"stop": stop.name, "offset": str(offset), "half": str(half)})
		if zh:
			_check_bundled_glyphs(sign.font, sign.text)
	var terminal := city.find_child("TerminalName", true, false) as Label3D
	_check(terminal.text == ("中央轉運站" if zh else "CENTRAL TERMINAL"), "Central Terminal sign matches the live locale")


func _sign_size(sign: Label3D) -> Vector2:
	return sign.font.get_string_size(sign.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sign.font_size) * sign.pixel_size


func _check_metro_map_details(hud: DrivingHud, zh: bool, context: String) -> void:
	var source: String = DrivingHud.FREE_DRIVE_MAP_DETAILS[DrivingHud.Destination.METRO_CITY]
	var expected: String = METRO_UI_ZH[source] if zh else source
	hud._pause_maps.pressed.emit()
	var picker := hud._pages["free_drive_select"] as Control
	var details := picker.get_node("MetroCityDetails") as Label
	var choice := hud._destination_buttons[DrivingHud.Destination.METRO_CITY]
	_check(details.text == expected and choice.accessibility_description == expected and details.get_visible_line_count() == 2 and not details.get_rect().intersects(hud._map_picker_back.get_rect()), "Localized Metro map description fits the picker", {"case": context})
	hud._map_picker_back.pressed.emit()
	_check(hud._map_detail.text == expected and hud._map_detail.get_visible_line_count() == 2 and not hud._map_detail.get_rect().intersects(hud._menu_best.get_rect()), "Localized Metro map description fits the Garage", {"case": context})


func _check_metro_geometry(hud: DrivingHud, active_preferences: DrivingPreferences, context: String) -> void:
	var preferences := DrivingPreferences.new()
	preferences.values.assign(active_preferences.values)
	for height in range(52, 69, 2):
		preferences.values[&"pedal_height"] = height
		for pedal_size in range(75, 126, 5):
			preferences.values[&"pedal_size"] = pedal_size
			for hud_size in range(2):
				preferences.values[&"hud_size"] = hud_size
				hud.set_preferences(preferences)
				var collision := _metro_layout_collision(hud)
				if not collision.is_empty():
					_check(false, "Metro HUD overlap or out-of-bounds control", {"case": context, "height": height, "pedal_size": pedal_size, "hud_size": hud_size, "collision": collision})
					hud.set_preferences(active_preferences)
					return
				if height == 52 and pedal_size == 125 and hud_size == 1:
					_check_metro_text_fit(hud, context + " large HUD, 52 height, 125 size")
	hud.set_preferences(active_preferences)
	_check(true, "Metro HUD fits for every pedal height, size and HUD scale", {"case": context})


func _metro_layout_collision(hud: DrivingHud) -> String:
	var obstacles: Dictionary[StringName, Rect2]
	for control: Control in [hud._timing, hud._duty_panel, hud._map, hud._top_actions, hud._horn_button, hud._siren_button, hud._work_button, hud._speed_group]:
		obstacles[control.name] = _bounds(control)
	for pedal: TouchScreenButton in [hud._brake, hud._accelerator]:
		var hit_size := (pedal.shape as RectangleShape2D).size
		var hitbox := Rect2((DrivingHud.PEDAL_TEXTURE_SIZE - hit_size) * 0.5, hit_size)
		obstacles[pedal.name] = pedal.get_global_transform_with_canvas() * hitbox
	var viewport := root.get_visible_rect().grow(0.01)
	for control: Control in [hud._metro_status_panel, hud._metro_nav_panel, hud._metro_gps_button, hud._metro_mode_button]:
		if not control.is_visible_in_tree():
			continue
		var rect := _bounds(control)
		if not viewport.encloses(rect):
			return String(control.name)
		for name: StringName in obstacles:
			if rect.intersects(obstacles[name]):
				return "%s / %s" % [control.name, name]
		obstacles[control.name] = rect
	var brake := obstacles[hud._brake.name]
	var horn := _bounds(hud._horn_button)
	if horn.intersects(brake):
		return "Horn / Brake"
	if hud._siren_button.visible and (_bounds(hud._siren_button).intersects(horn) or _bounds(hud._siren_button).intersects(brake)):
		return "Siren / Horn or Brake"
	return ""


func _check_metro_text_fit(hud: DrivingHud, context: String) -> void:
	for button: Button in [hud._metro_gps_button, hud._metro_mode_button]:
		var minimum := button.get_minimum_size()
		_check(not button.clip_text and minimum.x <= button.size.x and minimum.y <= button.size.y, "Metro button fits its caption", {"case": context, "text": button.text})
	var panels := {
		hud._metro_nav_panel: [hud._metro_turn_text, hud._metro_target_label],
		hud._metro_status_panel: [hud._metro_service_badge, hud._metro_service_fare, hud._metro_service_occupancy, hud._metro_service_streak, hud._metro_service_detail, hud._metro_fare_pop],
	}
	for panel: Panel in panels:
		var occupied: Array[Rect2] = []
		for label: Label in panels[panel]:
			if not label.is_visible_in_tree():
				continue
			var bounds := _bounds(label)
			var minimum := label.get_minimum_size()
			var fits := _bounds(panel).grow(0.01).encloses(bounds) and minimum.x <= label.size.x and minimum.y <= label.size.y
			var all_lines := label.get_visible_line_count() == label.get_line_count() and label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING
			if label == hud._metro_service_detail and " ×" in label.text:
				_check(label.get_line_count() == label.text.count("\n") + 1, "Destination names and passenger counts stay together on each line", {"case": context, "text": label.text})
			_check(fits and all_lines and not occupied.any(func(other: Rect2) -> bool: return other.intersects(bounds.grow(-0.01))), "Metro panel fits the complete label", {"case": context, "text": label.text, "bounds": str(bounds), "minimum": str(minimum)})
			occupied.append(bounds)


func _bounds(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


func _shortcut(caption: String, key: String) -> String:
	return caption if OS.has_feature("mobile") else caption + "  /  " + key


func _check_bundled_glyphs(font: Font, text: String) -> void:
	var bundled_rids: Array[RID] = []
	for fallback in font.fallbacks:
		if fallback is FontVariation and fallback.base_font is FontFile and fallback.base_font.resource_path.begins_with("res://"):
			bundled_rids.append_array(fallback.get_rids())
	var has_han := false
	var uses_bundled_font := true
	for raw_line in text.split("\n", false):
		var line := TextLine.new()
		line.add_string(raw_line, font, 24, "zh_TW")
		var glyphs := TextServerManager.get_primary_interface().shaped_text_get_glyphs(line.get_rid())
		for glyph in glyphs:
			var code := raw_line.unicode_at(glyph["start"])
			var han := code >= 0x3400 and code <= 0x9FFF
			has_han = has_han or han
			uses_bundled_font = uses_bundled_font and glyph["index"] != 0 and (not han or bundled_rids.has(glyph["font_rid"]))
	_check(has_han and uses_bundled_font, "Traditional Chinese shapes with a bundled font", {"text": text})


func _frames(count: int) -> void:
	for index in count:
		await physics_frame
