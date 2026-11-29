extends SceneTree

const Network := preload("res://scripts/alder_rail_network.gd")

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
	await _verify_live_ui_and_persistence()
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
		"松鼠森林", "貝殼海灣", "紅磚煙囪", "蝴蝶花谷", "青蛙蘆葦塘", "積木石頭谷"
	]
	for index in network.stations.size():
		_check(AppLocale.t(network.stations[index].label) == expected_zh[index], "Whimsical station translates to Traditional Chinese", {"id": network.stations[index].id, "got": AppLocale.t(network.stations[index].label)})
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	AppLocale.system_locale_override = ""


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
	_check(game.hud._railway_button.text == "阿爾德谷鐵路", "Railway button translates in Traditional Chinese", {"railway": game.hud._railway_button.text})
	_check_bundled_glyphs(game.hud._railway_button.get_theme_font("font"), game.hud._railway_button.text)
	_check(game.hud._rail_train_buttons[1].text == "普悠瑪號" and game.hud._rail_train_buttons[2].text == "太魯閣號" and game.hud._rail_train_buttons[3].text == "騰雲號 EMU3000", "Taiwan trains display localized names in Garage RailSelection")
	game.hud.railway_requested.emit()
	await _frames(3)
	_check(game.railway != null, "Railway launches under Traditional Chinese")
	var rail_hud = game.railway.hud
	_check(rail_hud._door.text == "開門" and rail_hud._points.text == "道岔  ⇄", "Railway HUD buttons translate to Traditional Chinese", {"door": rail_hud._door.text, "points": rail_hud._points.text})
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
	_check(game.hud._drive_button.text == "DRIVE  ››" and game.hud._railway_button.text == "ALDER VALE RAILWAY", "Applying English immediately updates live Garage UI")
	game.queue_free()
	await _frames(2)

	var reloaded: Node = load("res://scenes/main.tscn").instantiate()
	reloaded.record_path = record_path
	root.add_child(reloaded)
	await _frames(3)
	_check(reloaded._driving_preferences.values[&"language"] == AppLocale.LanguageMode.EN and reloaded.hud._drive_button.text == "DRIVE  ››", "Saved language preference persists across app restarts")
	reloaded.hud.open_preferences(reloaded._driving_preferences)
	reloaded.hud._adjust_preference(&"language", -1)
	reloaded.hud._apply_preferences()
	await _frames(2)
	_check(reloaded.hud._drive_button.text == "出發  ››", "Switching back to Traditional Chinese in Settings updates live UI")
	reloaded.queue_free()
	await _frames(2)
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)


func _check_bundled_glyphs(font: Font, text: String) -> void:
	var bundled_rids: Array[RID] = []
	for fallback in font.fallbacks:
		if fallback is FontVariation and fallback.base_font is FontFile and fallback.base_font.resource_path.begins_with("res://"):
			bundled_rids.append_array(fallback.get_rids())
	var line := TextLine.new()
	line.add_string(text, font, 24, "zh_TW")
	var glyphs := TextServerManager.get_primary_interface().shaped_text_get_glyphs(line.get_rid())
	var uses_bundled_font := glyphs.size() == text.length()
	for glyph in glyphs:
		uses_bundled_font = uses_bundled_font and glyph["index"] != 0 and bundled_rids.has(glyph["font_rid"])
	_check(uses_bundled_font, "Traditional Chinese shapes with a bundled font", {"text": text})


func _frames(count: int) -> void:
	for index in count:
		await physics_frame
