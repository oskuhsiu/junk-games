extends RefCounted

signal trial_requested

const Gates := preload("res://scripts/stamp_gates.gd")
const LANES := [-3.2, 0.0, 3.2]
const LANE_NAMES := ["LEFT", "CENTRE", "RIGHT"]
const EMPTY := Vector2(-1.0, 0.0)
const DRAFT_VERSION := 1
const GENERATOR_VERSION := 1
const SEED_SECTIONS := [Vector2i(200, 240), Vector2i(553, 593), Vector2i(829, 869)]

class DraftMap extends DrivingHud.CourseMap:
	signal placed(metres: float)
	var track: RacingTrack
	var placements := PackedVector2Array()
	var selected := 0

	func _draw() -> void:
		if track == null:
			return
		draw_rect(Rect2(Vector2.ZERO, size), DrivingHud.INK)
		draw_polyline(route_line, DrivingHud.TEAL, 6, true)
		draw_rect(Rect2(route_line[0] - Vector2(4, 4), Vector2(8, 8)), DrivingHud.CREAM)
		for index in placements.size():
			var gate := placements[index]
			if gate.x < 0.0:
				continue
			var frame := track.sample_transform(gate.x)
			var point := frame.origin + frame.basis.x * gate.y
			var pixel := _map_point(Vector2(point.x, point.z))
			draw_circle(pixel, 12, DrivingHud.GOLD if index == selected else DrivingHud.CREAM, true, -1, true)
			draw_string(DrivingHud.TITLE_FONT, pixel + Vector2(-10, 6), str(index + 1), HORIZONTAL_ALIGNMENT_CENTER, 20, 18, DrivingHud.INK)

	func _gui_input(input: InputEvent) -> void:
		var point: Vector2
		if input is InputEventMouseButton and input.button_index == MOUSE_BUTTON_LEFT and input.pressed:
			point = input.position
		elif input is InputEventScreenTouch and input.device != InputEvent.DEVICE_ID_EMULATION and input.pressed:
			point = input.position
		else:
			return
		var best := INF
		var along := 0.0
		for i in range(1, route_line.size()):
			var a := route_line[i - 1]
			var b := route_line[i]
			var nearest := Geometry2D.get_closest_point_to_segment(point, a, b)
			var distance := point.distance_squared_to(nearest)
			if distance < best:
				best = distance
				along = i - 1 + a.distance_to(nearest) / a.distance_to(b)
		placed.emit(roundf(along * track.track_length / (route_line.size() - 1)))
		accept_event()

var placements := PackedVector2Array([EMPTY, EMPTY, EMPTY])
var map := DraftMap.new()
var seed_map := DraftMap.new()
var seed_input := LineEdit.new()
var _seed_status: Label
var _seed_run: Button
var selected := 0
var _hud: DrivingHud
var _page: Control
var _gate_buttons: Array[Button] = []
var _lane: Button
var _status: Label
var _path: String
var _loaded := false

func setup(hud: DrivingHud, path: String) -> void:
	_hud = hud
	_path = path
	_page = hud._page("postcard")
	_page.hide()
	hud._label(_page, "BREAKWATER BAY", Rect2(35, 143, 402, 29), 23, hud.INK, true)
	hud._label(_page, "POSTCARD EDITOR", Rect2(31, 171, 410, 68), 53, hud.INK, true)
	map.position = Vector2(35, 248)
	map.size = Vector2(402, 210)
	_page.add_child(map)
	map.placed.connect(func(metres: float) -> void:
		placements[selected].x = metres
		_refresh()
	)
	for i in 3:
		_gate_buttons.append(hud._button(_page, "", Rect2(35 + 136 * i, 471, 129, 45), hud.TEAL, hud.INK, 20, _select_gate.bind(i)))
	_lane = hud._button(_page, "", Rect2(35, 526, 258, 45), hud.GOLD, hud.INK, 23, _cycle_lane)
	hud._button(_page, "CLEAR", Rect2(303, 526, 134, 45), hud.CREAM, hud.INK, 23, func() -> void:
		placements[selected] = EMPTY
		_refresh()
	)
	_status = hud._label(_page, "", Rect2(35, 578, 402, 48), 18, hud.INK)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud._button(_page, "SAVE DRAFT", Rect2(35, 632, 196, 48), hud.TEAL, hud.INK, 26, _submit.bind(false))
	hud._button(_page, "TEST LAP  ›", Rect2(241, 632, 196, 48), hud.CORAL, hud.CREAM, 28, _submit.bind(true))
	hud._button(_page, "GARAGE", Rect2(35, 693, 402, 44), hud.INK, hud.CREAM, 24, hud.show_overlay.bind("start"))

	var seed_page := hud._page("postcard_seed")
	seed_page.hide()
	hud._label(seed_page, "BREAKWATER BAY", Rect2(35, 143, 402, 29), 23, hud.INK, true)
	hud._label(seed_page, "SEEDED POSTCARD", Rect2(31, 171, 410, 68), 53, hud.INK, true)
	seed_map.position = map.position
	seed_map.size = map.size
	seed_map.selected = -1
	seed_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seed_page.add_child(seed_map)
	hud._label(seed_page, "SEED   /   0–999999", Rect2(35, 470, 402, 29), 22, hud.INK, true)
	seed_input.text = "0"
	seed_input.accessibility_name = "Postcard seed, zero to 999999"
	seed_input.select_all_on_focus = true
	seed_input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	seed_input.position = Vector2(35, 508)
	seed_input.size = Vector2(402, 50)
	seed_input.add_theme_font_override("font", AppLocale.body_font())
	seed_input.add_theme_font_size_override("font_size", 26)
	seed_page.add_child(seed_input)
	seed_input.gui_input.connect(func(input: InputEvent) -> void:
		if input is InputEventScreenTouch and input.pressed and input.device != InputEvent.DEVICE_ID_EMULATION:
			seed_input.grab_focus()
			seed_input.edit()
			seed_input.accept_event()
	)
	_seed_status = hud._label(seed_page, "", Rect2(35, 577, 402, 48), 20, hud.INK)
	_seed_run = hud._button(seed_page, "TEST LAP  ›", Rect2(35, 632, 402, 48), hud.CORAL, hud.CREAM, 28, trial_requested.emit)
	hud._button(seed_page, "GARAGE", Rect2(35, 693, 402, 44), hud.INK, hud.CREAM, 24, hud.show_overlay.bind("start"))
	seed_input.text_changed.connect(_preview_seed)

func open(track: RacingTrack, seeded: bool) -> void:
	if seeded:
		seed_map.track = track
		seed_map.set_course(track.curve)
		_preview_seed(seed_input.text)
		_hud.show_overlay("postcard_seed")
		return
	map.track = track
	map.set_course(track.curve)
	var message := ""
	if not _loaded:
		_loaded = true
		var config := ConfigFile.new()
		var error := config.load(_path)
		if error == OK:
			var saved: Variant = config.get_value("postcard", "gates", [])
			if config.get_value("postcard", "version", 0) == DRAFT_VERSION and saved is PackedVector2Array and saved.size() == 3:
				message = problem(saved, track)
				if message.is_empty():
					placements = saved
			else:
				message = "Could not read this draft version."
		elif error != ERR_FILE_NOT_FOUND:
			message = "Could not load draft: " + error_string(error)
	_hud.show_overlay("postcard")
	_refresh(message)

static func problem(gates: PackedVector2Array, track: RacingTrack) -> String:
	var previous := 0.0
	for i in 3:
		if i >= gates.size() or gates[i].x < 0.0:
			return "Gate %d is missing." % (i + 1)
		var gate := gates[i]
		if not gate.is_finite() or absf(gate.y) + Gates.HALF_WIDTH > track.road_width * 0.5:
			return "Gate %d must fit on the road." % (i + 1)
		if gate.x < 25.0 or track.track_length - gate.x < 25.0:
			return "Gate %d needs 25 m from the start and finish." % (i + 1)
		if gate.x - previous < 25.0:
			return "Place gate %d at least 25 m after gate %d." % [i + 1, i]
		previous = gate.x
	return ""

func _select_gate(index: int) -> void:
	selected = index
	_refresh()

func _cycle_lane() -> void:
	var current := _lane_index()
	placements[selected].y = LANES[(current + 1) % LANES.size()]
	_refresh()

func _lane_index() -> int:
	return int(signf(placements[selected].y)) + 1

func _refresh(message := "") -> void:
	map.placements = placements
	map.selected = selected
	map.queue_redraw()
	for i in 3:
		var distance := "%d m" % roundi(placements[i].x) if placements[i].x >= 0 else "—"
		_gate_buttons[i].text = "%d   /   %s" % [i + 1, distance]
		_gate_buttons[i].modulate = Color.WHITE if i == selected else Color("b3b9ac")
	_lane.text = "GATE %d   /   %s  ›" % [selected + 1, LANE_NAMES[_lane_index()]]
	_status.text = message if not message.is_empty() else "Tap the road to place gate %d." % (selected + 1)

func _submit(run: bool) -> void:
	var message := problem(placements, map.track)
	if not message.is_empty():
		_refresh(message)
		return
	var config := ConfigFile.new()
	config.set_value("postcard", "version", DRAFT_VERSION)
	config.set_value("postcard", "gates", placements)
	var error := config.save(_path)
	if error != OK:
		_refresh("Could not save draft: " + error_string(error))
		return
	_refresh("Draft saved.")
	if run:
		trial_requested.emit()


func _preview_seed(value: String) -> void:
	if value.length() > 6 or not value.is_valid_int() or value.begins_with("+") or value.begins_with("-"):
		seed_map.placements.clear()
		_seed_status.text = "Enter a whole number from 0 to 999999."
		_seed_run.disabled = true
	else:
		var number := value.to_int()
		seed_map.placements = generate(number)
		_seed_status.text = "SEED %d   /   GENERATOR V%d" % [number, GENERATOR_VERSION]
		_seed_run.disabled = false
	seed_map.queue_redraw()

static func generate(number: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	var state := number + 1
	for section: Vector2i in SEED_SECTIONS:
		state = (state * 48271) % 2147483647
		var metres := section.x + state % (section.y - section.x + 1)
		state = (state * 48271) % 2147483647
		result.append(Vector2(metres, LANES[state % LANES.size()]))
	return result
