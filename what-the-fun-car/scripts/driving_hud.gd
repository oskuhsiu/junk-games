class_name DrivingHud
extends Control

signal start_requested
signal pause_requested
signal restart_requested
signal view_requested
signal calibrate_requested
signal orbit_requested(photo: bool)
signal paint_requested
signal paint_pack_requested(path: String)
signal paint_pack_enabled
signal paint_pack_disabled
signal paint_pack_preview_closed
signal exterior_requested
signal preferences_requested
signal preferences_applied(preferences: DrivingPreferences)
signal metro_duty_requested(order: RacingGame.MetroOrder)
signal taxi_style_requested
signal vehicle_requested
signal selection_requested
signal destination_trial_requested
signal free_drive_requested
signal f1_requested
signal railway_requested
signal standard_vehicle_requested
signal flight_requested
signal bird_flight_requested(species: int)
signal flight_garage_requested
signal vr_start_requested
signal vr_garage_requested
signal vr_optics_changed
signal vr_scope_changed(active: bool)
signal remote_display_requested(single_view: bool)
signal vehicle_previous_requested
signal siren_requested
signal horn_requested
signal work_requested
signal flight_attack_changed(held: bool)
signal siren_volume_requested
signal siren_mute_requested
signal metro_gps_toggled
signal metro_route_cycle_requested
signal metro_repair_navigation_requested
signal metro_crane_requested

const RailStock := preload("res://scripts/alder_rail_stock.gd")
const RailNetwork := preload("res://scripts/alder_rail_network.gd")
const RAIL_SERVICES: Array[String] = ["", "underground", "cross_vale", "surface"]
const DrivePedalGesture := preload("res://scripts/drive_pedal_gesture.gd")
const MetroWallet := preload("res://scripts/metro_wallet.gd")
const MetroPhoto := preload("res://scripts/metro_rules_photo.gd")
const Ticket := preload("res://scripts/postcard_ticket.gd")
const BirdVisual := preload("res://assets/birds/bird_visual.gd")
const VrStereo := preload("res://scripts/vr_stereo.gd")
const VrBleProtocol := preload("res://scripts/vr_ble_protocol.gd")
const INK := Color("152d35")
const CREAM := Color("faedce")
const CORAL := Color("c74224")
const TEAL := Color("a6d7c4")
const GOLD := Color("ffd38a")
const TITLE_FONT := preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const BODY_FONT := preload("res://assets/type/Barlow-SemiBold.ttf")
const TICKET_SIZE := Vector2(472, 750)
const VR_PAUSE_SIZE := Vector2(472, 294)
const VR_OVERLAYS := ["vr_select", "vr_pause", "vr_flight"]
const VR_MODE_CAPTIONS := ["SIGHTSEEING", "HEAD STEERING", "REMOTE CONTROL"]
const START_TITLE_WIDTH := 407.0
enum Destination { PORT_ALDER, COPPER_BASIN, PINE_PASS, SUNLIT_ROOM, METRO_CITY, ALDER_VALE_RAILWAY, ZHUSHAN }
enum RoadResponse { NONE, WAITING, SKIPPABLE, TOW_OFFER }
const FLIGHT_MAPS: Array[Destination] = [Destination.PORT_ALDER, Destination.SUNLIT_ROOM, Destination.METRO_CITY]
const FREE_DRIVE_MAP_NAMES := ["Port Alder", "Copper Basin", "Pine Pass", "Sunlit Room", "Metro City", "Alder Vale Railway", "Zhushan Streets"]
const FREE_DRIVE_MAP_DETAILS := [
	"Island streets, orchard hills and coastal switchbacks.",
	"Quarry terraces, red rock and haul roads.",
	"Forested climbs, an alpine pass and a meadow trail.",
	"Giant sunlit room with blocks, books and ruler ramps.",
	"Roundabout, diagonals, waterfront promenade.\nBus stops, taxi fares and GPS route assist.",
	"Orchard Lane and Sunbrook Road level crossings.",
	"Lianxing Temple, market streets and Route 3.",
]
const PEDAL_TEXTURE_SIZE := Vector2(108, 96)
const PEDAL_HIT_SIZE := Vector2(204, 224)
const CONTEXT_BUTTON_SIZE := Vector2(220, 57)
const METRO_TURNS := {
	"left": ["TURN LEFT", "M21 24v-7a5 5 0 0 0-5-5H6m5-5-5 5 5 5"],
	"right": ["TURN RIGHT", "M7 24v-7a5 5 0 0 1 5-5h10m-5-5 5 5-5 5"],
	"roundabout": ["ROUNDABOUT", "M22 10a9 9 0 1 0 1 8M22 4v6h-6"],
	"straight": ["STRAIGHT", "M14 24V5m-6 6 6-6 6 6"],
	"arrive": ["ARRIVING", "M14 4l2.8 6.2 6.7.8-5 4.6 1.3 6.7L14 19l-5.8 3.3 1.3-6.7-5-4.6 6.7-.8Z"],
}
const METRO_FARE_POP_SECONDS := 0.55
const RULES_LIGHTS := ["Green", "Amber", "Red"]
const RULES_COLORS := [Color("72f5bd"), Color("ffd38a"), Color("ff8871")]
static var _rules_icons: Dictionary[bool, ImageTexture] = {}
const RECEIPT_TITLES := {
	"duty": "Duty complete", "bus": "Bus fare", "taxi": "Taxi fare",
	"camera": "Red light · Camera", "patrol": "Red light · Police",
	"crash": "Crash response", "station": "Police station fee",
}
const PREFERENCE_TABS := {
	&"Controls": {
		&"steering_sensitivity": ["Steering sensitivity", "%d%%"],
		&"steering_deadzone": ["Steering dead zone", "%d°"],
		&"pedal_height": ["Pedal height", "%d%%"],
		&"pedal_size": ["Pedal size", "%d%%"],
		&"pedal_opacity": ["Pedal opacity", "%d%%"],
		&"metro_rules": ["Metro City rules", "%s"],
		&"metro_traffic": ["Traffic", ["Low", "Medium", "High"]],
	},
	&"Comfort": {
		&"language": ["Language", "%s"],
		&"camera_motion": ["Camera motion", "%s"],
		&"field_of_view": ["Field of view offset", "%+d°"],
		&"hud_size": ["HUD size", "%s"],
		&"audio_volume": ["Audio volume", "%d%%"],
		&"music_volume": ["Music volume", "%d%%"],
		&"dynamic_music": ["Dynamic music", "%s"],
	},
	&"Graphics": {
		&"effects_enabled": ["Visual effects", "%s"],
		&"effect_intensity": ["Effect strength", "%d%%"],
		&"graphics_quality": ["Graphics quality", "%s"],
		&"frame_limit": ["Frame rate limit", "%s"],
	},
}

class CourseMap extends Control:
	var car_position := Vector2.ZERO
	var stamp_position := Vector2.ZERO
	var has_stamp := false
	var course_bounds := Rect2()
	var streets: Array = []
	var shore := PackedVector2Array()
	var street_lines: Array[PackedVector2Array] = []
	var straight_streets := PackedVector2Array()
	var _curved_streets: Array[PackedVector2Array] = []
	var island := PackedVector2Array()
	var ground_tint := Color("577e72")
	var heading := Vector2.UP
	var nav_path := PackedVector2Array()
	var nav_color := GOLD
	var poi_markers: Array[Dictionary] = []

	func _ready() -> void:
		resized.connect(_update_street_lines)

	func set_open_area(roads: Array, coastline: Array, bounds: Rect2) -> void:
		streets = roads
		shore = PackedVector2Array(coastline)
		course_bounds = bounds
		nav_path.clear()
		poi_markers.clear()
		_update_street_lines()

	func _update_street_lines() -> void:
		island.clear()
		street_lines.clear()
		straight_streets.clear()
		_curved_streets.clear()
		for point: Vector2 in shore:
			island.append(_map_point(point))
		for street: Array in streets:
			var line := PackedVector2Array()
			for point: Vector2 in street:
				line.append(_map_point(point))
			street_lines.append(line)
			if line.size() == 2:
				straight_streets.append_array(line)
			elif line.size() > 2:
				_curved_streets.append(line)
		queue_redraw()

	func _map_point(point: Vector2) -> Vector2:
		var available := size - Vector2(37, 29)
		var map_scale := minf(available.x / maxf(course_bounds.size.x, 1.0), available.y / maxf(course_bounds.size.y, 1.0))
		return size * 0.5 + (point - course_bounds.get_center()) * map_scale

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.055, 0.13, 0.16, 0.88))
		var wave_ink := Color(TEAL, 0.12)
		for row in range(5):
			var wy := 22.0 + float(row) * 23.0
			for col in range(4):
				var wx := 18.0 + float(col) * 40.0 + float(row % 2) * 14.0
				if wx + 18.0 < size.x - 10.0 and wy < size.y - 10.0:
					draw_polyline(PackedVector2Array([Vector2(wx, wy), Vector2(wx + 6.0, wy - 2.0), Vector2(wx + 12.0, wy), Vector2(wx + 18.0, wy - 2.0)]), wave_ink, 1.1, true)
		draw_line(Vector2(size.x * 0.5, 6.0), Vector2(size.x * 0.5, size.y - 6.0), Color(TEAL, 0.08), 1.0)
		draw_line(Vector2(6.0, size.y * 0.5), Vector2(size.x - 6.0, size.y * 0.5), Color(TEAL, 0.08), 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), TEAL, false, 1.4)
		draw_rect(Rect2(Vector2(4.0, 4.0), size - Vector2(8.0, 8.0)), Color(TEAL, 0.42), false, 1.0)
		var tick_color := Color(CREAM, 0.55)
		for corner: Vector2 in [Vector2(1.0, 1.0), Vector2(-1.0, 1.0), Vector2(1.0, -1.0), Vector2(-1.0, -1.0)]:
			var origin := Vector2(7.0 if corner.x > 0.0 else size.x - 7.0, 7.0 if corner.y > 0.0 else size.y - 7.0)
			draw_line(origin, origin + Vector2(corner.x * 7.0, 0.0), tick_color, 1.3)
			draw_line(origin, origin + Vector2(0.0, corner.y * 7.0), tick_color, 1.3)
		for step in range(1, 5):
			var tx := size.x * float(step) / 5.0
			draw_line(Vector2(tx, 1.0), Vector2(tx, 4.0), Color(TEAL, 0.5), 1.0)
			draw_line(Vector2(tx, size.y - 4.0), Vector2(tx, size.y - 1.0), Color(TEAL, 0.5), 1.0)
		var compass := Vector2(17.0, 21.0)
		draw_arc(compass, 5.8, 0.0, TAU, 20, Color(TEAL, 0.45), 1.0, true)
		draw_line(compass + Vector2(-7.0, 0.0), compass + Vector2(7.0, 0.0), Color(TEAL, 0.45), 1.0)
		draw_colored_polygon(PackedVector2Array([compass + Vector2(0.0, -7.5), compass + Vector2(2.6, 0.0), compass + Vector2(-2.6, 0.0)]), GOLD)
		draw_colored_polygon(PackedVector2Array([compass + Vector2(0.0, 7.0), compass + Vector2(2.3, 0.0), compass + Vector2(-2.3, 0.0)]), Color(TEAL, 0.42))
		draw_polyline(PackedVector2Array([compass + Vector2(-2.2, -9.2), compass + Vector2(-2.2, -13.2), compass + Vector2(2.2, -9.2), compass + Vector2(2.2, -13.2)]), CREAM, 1.2, true)
		if island.size() > 2:
			draw_polyline(island, Color(TEAL, 0.35), 3.0, true)
		draw_colored_polygon(island, ground_tint)
		if not straight_streets.is_empty():
			draw_multiline(straight_streets, CREAM, 1.7, true)
		for line: PackedVector2Array in _curved_streets:
			draw_polyline(line, CREAM, 1.7, true)
		_draw_navigation()
		if has_stamp:
			var stamp := _map_point(stamp_position)
			draw_colored_polygon(PackedVector2Array([stamp + Vector2(0, -6), stamp + Vector2(6, 0), stamp + Vector2(0, 6), stamp + Vector2(-6, 0)]), Color("ff805e"))
		var marker := _map_point(car_position)
		var side := heading.orthogonal()
		draw_circle(marker, 6.4, INK, true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([marker + heading * 8, marker - heading * 4 + side * 4, marker - heading * 2, marker - heading * 4 - side * 4]), Color("ff875c"))
		if has_stamp:
			draw_arc(_map_point(stamp_position), 7.0, 0, TAU, 24, GOLD, 2.0, true)

	func _draw_navigation() -> void:
		if nav_path.size() > 1:
			var line := PackedVector2Array()
			for point in nav_path:
				line.append(_map_point(point))
			draw_polyline(line, Color(INK, 0.9), 5.0, true)
			draw_polyline(line, nav_color, 2.6, true)
		for marker in poi_markers:
			var point := _map_point(marker.pos)
			var color: Color = marker.color
			match marker.kind:
				"destination":
					draw_circle(point, 6.0, INK, true, -1.0, true)
					draw_arc(point, 4.4, 0.0, TAU, 20, color, 1.8, true)
					draw_circle(point, 1.6, color, true, -1.0, true)
				"bus_stop":
					draw_rect(Rect2(point - Vector2(3.5, 3.5), Vector2(7, 7)), INK)
					draw_rect(Rect2(point - Vector2(2, 2), Vector2(4, 4)), color)
				"bus_next":
					draw_circle(point, 6.5, INK, true, -1.0, true)
					draw_arc(point, 4.7, 0.0, TAU, 24, color, 2.0, true)
					draw_circle(point, 1.9, color, true, -1.0, true)
					if marker.rush:
						draw_arc(point, 8.0, 0.0, TAU, 24, GOLD, 1.4, true)
				"bus_dropoff":
					draw_circle(point, 5.8, INK, true, -1.0, true)
					draw_colored_polygon(PackedVector2Array([point + Vector2.UP * 4.5, point + Vector2.RIGHT * 4.5, point + Vector2.DOWN * 4.5, point + Vector2.LEFT * 4.5]), color)
				"bus_rush":
					draw_circle(point, 6.5, INK, true, -1.0, true)
					draw_arc(point, 6.0, 0.0, TAU, 24, color, 1.6, true)
					draw_circle(point, 3.0, color, true, -1.0, true)
				"taxi_hail_short", "taxi_hail_cross", "taxi_hail_vip":
					draw_circle(point, 5.0, INK, true, -1.0, true)
					draw_colored_polygon(PackedVector2Array([point + Vector2.UP * 4, point + Vector2.RIGHT * 4, point + Vector2.DOWN * 4, point + Vector2.LEFT * 4]), color)
				"taxi_dropoff":
					draw_circle(point, 7.0, INK, true, -1.0, true)
					draw_arc(point, 6.3, 0.0, TAU, 24, color, 1.5, true)
					for tile in 4:
						var corner := point + Vector2(-3.0 if tile < 2 else 0.0, -3.0 if tile % 2 == 0 else 0.0)
						draw_rect(Rect2(corner, Vector2(3, 3)), GOLD if tile in [0, 3] else TEAL)
				_:
					draw_circle(point, 3.4, INK, true, -1.0, true)
					draw_circle(point, 2.0, color, true, -1.0, true)
			if marker.kind in ["bus_next", "bus_rush"] and marker.dropoffs > 0:
				var accent := point + Vector2(5.0, -4.5)
				draw_circle(accent, 3.0, INK, true, -1.0, true)
				draw_circle(accent, 1.9, Color("ff9967"), true, -1.0, true)

var _timing: Panel
var _duty_panel: Panel
var _duty_objective: Label
var _duty_detail: Label
var _duty_progress: Label
var _duty_clock: Label
var _clean_streak: Label
var _selector_mouse_press: Button
var _start_line_one: Label
var _start_line_two: Label
var _result_title: Label
var _pause_title: Label
var _siren_button: Button
var _work_button: Button
var _wreck_reset_button: Button
var _siren_volume_button: Button
var _siren_mute_button: Button
var _responder_available := false
var _wreck_reset_available := false
var _duty := false
var _metro_duty := false
var _free_drive := false
var _touch_actions: Dictionary[Button, Callable]
var _touch_contacts: Dictionary[int, Button]

var _speed_group: Panel
var _speed: Label
var _lap: Label
var _time: Label
var _best: Label
var _drift: Label
var _message: Label
var _pause_message: Label
var _market_caption: Panel
var _grid_controls: Label
var _garage_version: Label
var _message_remaining := 0.0
var _map: CourseMap
var _metro_nav_panel: Panel
var _metro_turn_icon: TextureRect
var _metro_turn_icons: Dictionary[String, ImageTexture] = {}
var _metro_turn_text: Label
var _metro_target_label: Label
var _metro_gps_button: Button
var _metro_mode_button: Button
var _metro_repair_button: Button
var _metro_crane_button: Button
var _metro_crane_available := false
var _metro_crane_stage := ""
var _metro_navigation: Dictionary
var _metro_status_panel: Panel
var _metro_service_badge: Label
var _metro_service_badge_style: StyleBoxFlat
var _metro_service_fare: Label
var _metro_fare_pop: Label
var _metro_service_occupancy: Label
var _metro_service_streak: Label
var _metro_service_detail: Label
var _metro_service_status: Dictionary
var _metro_fare_pop_remaining := 0.0
var _metro_wallet: MetroWallet
var _metro_wallet_bar: HBoxContainer
var _metro_balance: Label
var _metro_delta: Label
var _metro_delta_remaining := 0.0
var _last_receipt_id := 0
var _metro_mail_icon: TextureRect
var _metro_pending: Label
var _metro_points: Label
var _metro_points_warning: Label
var _metro_wallet_button: Button
var _metro_wallet_back: Button
var _metro_wallet_return := "pause"
var _station_case: Label
var _station_points: Label
var _station_summary: Label
var _station_interrupted: Label
var _station_statement: Button
var _station_restart: Button
var _station_garage: Button
var _metro_wallet_rows: Array[Button] = []
var _metro_wallet_page := 0
var _metro_wallet_selection := 0
var _metro_wallet_summary: Label
var _metro_wallet_distance: Label
var _metro_wallet_detail: Label
var _metro_wallet_previous: Button
var _metro_wallet_next: Button
var _next_drive: Label
var _rules_signal: Panel
var _rules_signal_icon: TextureRect
var _rules_signal_text: Label
var _response_mode := RoadResponse.NONE
var _responding: bool:
	get:
		return _response_mode != RoadResponse.NONE
var _response_banner: Panel
var _response_text: Label
var _camera_notice: Panel
var _camera_photo: TextureRect
var _camera_icon: TextureRect
var _camera_title: Label
var _camera_detail: Label
var _camera_photos: Dictionary[int, MetroPhoto] = {}
var _camera_remaining := 0.0
var _camera_notices: Array[Dictionary] = []
var _camera_flash: ColorRect
var _impact_edges: Array[TextureRect]
var _telemetry: Control
var _top_actions: HBoxContainer
var _view_button: Button
var _flight_deck: Control
var _flight_readout: Label
var _flight_status: Label
var _flight_damage: Label
var _flight_action: Button
var _flight_attack: Button
var _attack_held := false
var _attack_mouse_held := false
var _flight_action_at_pedal := false
var _flight_hint: Label
var _flight_resume: Button
var _flight_subject: Label
var _fly_button: Button
var _vehicle_flight_button: Button
var _flight_map_buttons: Array[Button] = []
var _vr_button: Button
var _vr_launch: Button
var _vr_resume: Button
var _vr_pause_button: Button
var _vr_flyer := 0
var _vr_drive_tab: Button
var _vr_flight_tab: Button
var _vr_destination: Label
var _vr_vehicle: Label
var _vr_display_choices: Control
var _vr_single_button: Button
var _vr_stereo_button: Button
var _remote_garage: Button
var _vr_optics: Array[Node]
var single_view := false
var _vr_mode := VrBleProtocol.FlightMode.SIGHTSEEING
var _vr_mode_chosen := false
var _vr_pause_mode: Label
var _vr_subject_buttons: Array[Button] = []
var _vr_mode_buttons: Array[Button] = []
var _vr_distortion_buttons: Array[Button] = []
var _vr_ble_codes: Array[Label] = []
var _vr_ble_statuses: Array[Label] = []
var _vr_ipd: HSlider
var vr_distortion := VrStereo.LensDistortion.NONE
var selected_flight_map := Destination.PORT_ALDER
var _overlay: Control
var _ticket: Control
var orbit := preload("res://scripts/vehicle_orbit.gd").new()
var _orbit_entry: Button
var _orbit_tools: HBoxContainer
var _orbit_back: Button
var _orbit_hud_toggle: Button
var _paint_pack_available := false
var _paint_pack_entry: Button
var _paint_pack_panel: PanelContainer
var _paint_pack_dialog: FileDialog
var _paint_pack_metadata: Label
var _paint_pack_error: Label
var _paint_pack_enable: Button
var _paint_pack_disable: Button
var _garage_finish: HBoxContainer
var _garage_preferences: Button
var _garage_paint: Button
var _garage_kit: Button
var _pause_paint: Button
var _pause_restart: Button
var _pause_calibrate: Button
var _pause_kit: Button
var _pages: Dictionary[String, Control]
var _art: Dictionary[String, Control]
var selected_train_id: int = 0
var _railway_button: Button
var rail_start_id := "alder"
var rail_shuttle_id := ""
var rail_start_reverse := false
var rail_network: RefCounted
var _rail_train_button: Button
var _rail_route_button: Button
var _rail_start_button: Button
var _rail_direction_button: Button
var _rail_launch_button: Button
var _rail_entry_button: Button
var _rail_underground_button: Button
var _rail_train_detail: Label
var _rail_region: Label
var _rail_station_buttons: Array[Button] = []
var _rail_station_back: Button
var _drive_button: Button
var _free_drive_button: Button
var selected_free_drive_map := Destination.PORT_ALDER
var _destination_buttons: Array[Button] = []
var _map_picker_return := "start"
var _map_picker_back: Button
var _pause_garage: Button
var _pause_maps: Button
var _metro_duty_button: Button
var _crane_tow_button: Button
var _crash_rescue_button: Button
var _taxi_style_button: Button
var _resume_button: Button
var _retry_button: Button
var _vehicle: Button
var _vehicle_caption: Label
var _vehicle_duty_label: Label
var _slider_finger := -1
var _map_detail: Label
var _menu_best: Label
var _result_heading: Label
var _result_time: Label
var _result_best: Label
var _result_penalty: Label
var _result_splits: Array[Label]
var _accelerator: TouchScreenButton
var _gesture := DrivePedalGesture.new()
var _accelerator_caption: Label
var _brake: TouchScreenButton
var _horn_button: Button
var _flight_horn_available := false
var _driving_enabled := false
var _overlay_kind := "start"
var _opposite_bottom := false
var _preferences := DrivingPreferences.new()
var _draft_preferences := DrivingPreferences.new()
var _preferences_return := "start"
var _delivery_preferences := false
var _traffic_choices: Array[Button]
var _preference_values: Dictionary[StringName, Label]
var _preference_groups: Dictionary[StringName, Control]
var _preference_tabs: Dictionary[StringName, Button]
var _effect_adjusters: Array[Button]
var _preference_apply: Button
var _steering_track: ColorRect
var _steering_marker: ColorRect
var _l10n_nodes: Array[Control] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_impact_feedback()
	_build_telemetry()
	_build_metro_navigation()
	_build_metro_service_status()
	_build_metro_wallet_bar()
	_build_rules_alerts()
	_build_controls()
	_build_flight_controls()
	_build_overlay()
	resized.connect(_layout)
	_timing.resized.connect(_layout_pedals)
	_siren_button.resized.connect(_layout_pedals)
	_layout()
	show_overlay("start")

func _build_impact_feedback() -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([CORAL, Color(CORAL, 0.0)])
	for side in 2:
		var edge := TextureRect.new()
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill_from = Vector2(float(side), 0.0)
		texture.fill_to = Vector2(float(1 - side), 0.0)
		edge.texture = texture
		edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(edge)
		edge.anchor_left = 0.0 if side == 0 else 0.87
		edge.anchor_right = 0.13 if side == 0 else 1.0
		edge.anchor_bottom = 1.0
		edge.hide()
		_impact_edges.append(edge)

func set_impact_feedback(strength: float, side: float) -> void:
	for index in _impact_edges.size():
		var edge := _impact_edges[index]
		var bias := side * (-1.0 if index == 0 else 1.0)
		edge.modulate.a = strength * (0.19 + bias * 0.13)
		edge.visible = edge.modulate.a > 0.001

func _build_telemetry() -> void:
	_telemetry = Control.new()
	_telemetry.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_telemetry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_telemetry)
	_timing = Panel.new()
	_timing.position = Vector2(25, 24)
	_timing.size = Vector2(216, 123)
	_timing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timing.add_theme_stylebox_override("panel", _style(CREAM))
	_telemetry.add_child(_timing)
	_lap = _label(_timing, "SECTOR 1 / 3", Rect2(13, 8, 192, 22), 18, INK, true)
	_time = _label(_timing, "0:00.00", Rect2(13, 29, 192, 52), 48, INK, true)
	_best = _label(_timing, "BEST   —", Rect2(15, 83, 192, 29), 17, INK)

	_duty_panel = Panel.new()
	_duty_panel.position = Vector2(25, 24)
	_duty_panel.size = Vector2(326, 179)
	_duty_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_duty_panel.add_theme_stylebox_override("panel", _style(CREAM))
	_telemetry.add_child(_duty_panel)
	_duty_objective = _label(_duty_panel, "", Rect2(14, 6, 297, 45), 23, INK, true)
	_duty_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_duty_detail = _label(_duty_panel, "", Rect2(14, 52, 297, 53), 18, INK)
	_duty_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_duty_progress = _label(_duty_panel, "", Rect2(14, 109, 297, 30), 16, INK)
	_duty_progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rule(_duty_panel, 141, INK, 14, 297, 1)
	_duty_clock = _label(_duty_panel, "ELAPSED  0:00.00", Rect2(14, 146, 165, 25), 18, INK, true)
	_clean_streak = _label(_duty_panel, "", Rect2(181, 146, 130, 25), 18, Color("226358"), true)
	_clean_streak.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


	_map = CourseMap.new()
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_map.offset_left = -211
	_map.offset_top = 24
	_map.offset_right = -25
	_map.offset_bottom = 160
	_telemetry.add_child(_map)

	_speed_group = Panel.new()
	_speed_group.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_speed_group.offset_left = -97
	_speed_group.offset_right = 97
	_speed_group.offset_top = -109
	_speed_group.offset_bottom = -23
	_speed_group.pivot_offset = Vector2(97, 86)
	_speed_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_group.add_theme_stylebox_override("panel", _style(Color(0.055, 0.13, 0.16, 0.87)))
	_telemetry.add_child(_speed_group)
	_speed = _label(_speed_group, "0", Rect2(8, -3, 113, 85), 65, CREAM, true)
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label(_speed_group, "KM/H", Rect2(132, 42, 55, 26), 17, CREAM)
	_drift = _label(_speed_group, "DRIFT", Rect2(0, -37, 194, 33), 27, GOLD, true)
	_drift.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drift.add_theme_color_override("font_shadow_color", INK)
	_drift.add_theme_constant_override("shadow_offset_y", 2)

	_message = _label(_telemetry, "", Rect2(), 25, CREAM, true)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_message.offset_left = -260
	_message.offset_right = 260
	_message.offset_top = 77
	_message.offset_bottom = 118
	_message.pivot_offset = Vector2(260, 0)
	_message.add_theme_color_override("font_shadow_color", INK)
	_message.add_theme_constant_override("shadow_offset_y", 2)

	_market_caption = Panel.new()
	_market_caption.name = "MarketRadioCaption"
	_market_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_market_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_market_caption.offset_left = -198
	_market_caption.offset_right = 198
	_market_caption.offset_top = 122
	_market_caption.offset_bottom = 182
	_market_caption.add_theme_stylebox_override("panel", _style(Color(INK, 0.94)))
	_market_caption.hide()
	_telemetry.add_child(_market_caption)
	var caption := _label(_market_caption, "ALDER MARKET RADIO\nFound one boot. Claim at the fish stall.", Rect2(10, 2, 376, 56), 21, CREAM)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _build_metro_navigation() -> void:
	_metro_nav_panel = Panel.new()
	_metro_nav_panel.name = "MetroNavigation"
	_metro_nav_panel.size.y = 62.0
	_metro_nav_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_style := _style(Color(INK, 0.94))
	panel_style.set_corner_radius_all(9)
	panel_style.set_border_width_all(1)
	panel_style.border_color = Color(TEAL, 0.48)
	_metro_nav_panel.add_theme_stylebox_override("panel", panel_style)
	_telemetry.add_child(_metro_nav_panel)
	var icon_svg := '<svg xmlns="http://www.w3.org/2000/svg" width="56" height="56" viewBox="0 0 28 28"><path fill="%s" stroke="white" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" d="%s"/></svg>'
	for turn: String in METRO_TURNS:
		_metro_turn_icons[turn] = _svg_texture(icon_svg % ["white" if turn == "arrive" else "none", METRO_TURNS[turn][1]])
	_metro_turn_icon = TextureRect.new()
	_metro_turn_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_metro_turn_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_metro_turn_icon.position = Vector2(13, 17)
	_metro_turn_icon.size = Vector2(28, 28)
	_metro_nav_panel.add_child(_metro_turn_icon)
	_metro_turn_text = _label(_metro_nav_panel, "", Rect2(52, 2, 0, 32), 20, CREAM, true)
	_metro_target_label = _label(_metro_nav_panel, "", Rect2(52, 34, 0, 24), 15, TEAL)
	_metro_gps_button = _button(_telemetry, "", Rect2(0, 24, 148, 36), GOLD, INK, 18, metro_gps_toggled.emit)
	_metro_mode_button = _button(_telemetry, "", Rect2(0, 66, 148, 36), TEAL, INK, 18, metro_route_cycle_requested.emit)
	_metro_repair_button = _button(_telemetry, "", Rect2(0, 108, 148, 36), GOLD, INK, 18, metro_repair_navigation_requested.emit)
	_metro_crane_button = _button(_telemetry, "", Rect2(0, 150, 148, 36), CORAL, CREAM, 18, metro_crane_requested.emit)
	_metro_gps_button.name = "MetroGPS"
	_metro_mode_button.name = "MetroDestination"
	_metro_repair_button.name = "MetroRepairGPS"
	_metro_crane_button.name = "MetroCrane"
	_metro_gps_button.focus_mode = Control.FOCUS_NONE
	_metro_mode_button.focus_mode = Control.FOCUS_NONE
	_metro_repair_button.focus_mode = Control.FOCUS_NONE
	_metro_crane_button.focus_mode = Control.FOCUS_NONE
	_metro_crane_button.add_theme_stylebox_override("disabled", _style(Color(INK, 0.94)))
	_metro_crane_button.add_theme_color_override("font_disabled_color", GOLD)


func _build_metro_service_status() -> void:
	_metro_status_panel = Panel.new()
	_metro_status_panel.name = "MetroServiceStatus"
	_metro_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_metro_status_panel.clip_contents = true
	var background := _style(Color(INK, 0.94))
	background.set_border_width_all(1)
	background.border_color = Color(TEAL, 0.55)
	_metro_status_panel.add_theme_stylebox_override("panel", background)
	_telemetry.add_child(_metro_status_panel)
	_metro_status_panel.hide()

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	_metro_status_panel.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = 11.0
	row.offset_right = -11.0
	row.offset_top = 5.0
	row.offset_bottom = 35.0
	_metro_service_badge = _label(row, "", Rect2(), 16, INK, true)
	_metro_service_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_metro_service_badge.custom_minimum_size = Vector2(40, 22)
	_metro_service_badge_style = _style(TEAL)
	_metro_service_badge_style.content_margin_left = 6.0
	_metro_service_badge_style.content_margin_right = 6.0
	_metro_service_badge.add_theme_stylebox_override("normal", _metro_service_badge_style)
	_metro_service_fare = _label(row, "", Rect2(), 19, CREAM, true)

	var fare_effect := Control.new()
	fare_effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fare_effect.custom_minimum_size.x = 44.0
	row.add_child(fare_effect)
	_metro_fare_pop = _label(fare_effect, "", Rect2(0, 0, 44, 22), 16, GOLD, true)
	_metro_fare_pop.hide()
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_metro_service_occupancy = _label(row, "", Rect2(), 17, TEAL)
	_metro_service_streak = _label(row, "", Rect2(), 16, GOLD, true)
	_metro_service_streak.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_metro_service_streak.custom_minimum_size = Vector2(35, 22)
	_metro_service_streak.add_theme_stylebox_override("normal", _style(Color(GOLD, 0.17)))

	_metro_service_detail = _label(_metro_status_panel, "", Rect2(), 15, CREAM)
	_metro_service_detail.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_metro_service_detail.offset_left = 11.0
	_metro_service_detail.offset_right = -11.0
	_metro_service_detail.offset_top = 37.0
	_metro_service_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _build_metro_wallet_bar() -> void:
	_metro_wallet_bar = HBoxContainer.new()
	_metro_wallet_bar.name = "MetroWallet"
	_metro_wallet_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_metro_wallet_bar.add_theme_constant_override("separation", 6)
	_telemetry.add_child(_metro_wallet_bar)
	_metro_wallet_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_metro_wallet_bar.position = Vector2(25, size.y - 66)
	_metro_wallet_bar.hide()
	_metro_balance = _label(_metro_wallet_bar, "", Rect2(), 21, GOLD, true)
	_metro_delta = _label(_metro_wallet_bar, "", Rect2(), 21, INK, true)
	_metro_mail_icon = TextureRect.new()
	_metro_mail_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_metro_mail_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_metro_mail_icon.texture = _svg_texture('<svg xmlns="http://www.w3.org/2000/svg" width="27" height="20"><rect x="1" y="1" width="25" height="18" rx="2" fill="#ffd38a" stroke="#152d35" stroke-width="2"/><path d="M2 3l11.5 9L25 3" stroke="#152d35" fill="none" stroke-width="2"/></svg>')
	_metro_wallet_bar.add_child(_metro_mail_icon)
	_metro_pending = _label(_metro_wallet_bar, "", Rect2(), 18, CREAM, true)
	_metro_points = _label(_metro_wallet_bar, "", Rect2(), 18, CREAM, true)
	_metro_points_warning = _label(_telemetry, "", Rect2(), 17, CREAM)
	_metro_points_warning.name = "NextCrashWarning"
	_metro_points_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_metro_points_warning.add_theme_stylebox_override("normal", _style(CORAL))
	_metro_points_warning.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_metro_points_warning.offset_left = 25
	_metro_points_warning.offset_right = 490
	_metro_points_warning.offset_top = -108
	_metro_points_warning.offset_bottom = -73
	_metro_points_warning.hide()
	for label: Label in [_metro_balance, _metro_delta, _metro_pending, _metro_points]:
		var background := _style(Color(INK, 0.94))
		background.content_margin_left = 10
		background.content_margin_right = 10
		label.custom_minimum_size.y = 40
		label.add_theme_stylebox_override("normal", background)


func set_metro_wallet(wallet: MetroWallet) -> void:
	if _metro_wallet != null:
		if _responding:
			set_road_response("", false)
		_metro_wallet.changed.disconnect(_refresh_metro_wallet)
		_rules_signal.hide()
		_camera_notices.clear()
		_camera_remaining = 0.0
		_camera_notice.hide()
		_camera_photo.texture = null
		for photo in _camera_photos.values():
			photo.queue_free()
		_camera_photos.clear()
	_metro_wallet = wallet
	_metro_delta.hide()
	_metro_delta_remaining = 0.0
	_metro_wallet_button.visible = wallet != null
	var settings: Button = _pages["pause"].get_node("PauseSettings")
	settings.custom_minimum_size.x = 196 if wallet != null else 402
	settings.size.x = settings.custom_minimum_size.x
	if wallet != null:
		_last_receipt_id = 0 if wallet.history.is_empty() else wallet.history.back().id
		wallet.changed.connect(_refresh_metro_wallet)
	_refresh_metro_wallet()


func _refresh_metro_wallet() -> void:
	_metro_wallet_bar.visible = _metro_wallet != null and _metro_hud_active()
	_refresh_points_warning()
	if _metro_wallet == null:
		return
	_metro_balance.text = AppLocale.t("Wallet  $%d") % _metro_wallet.balance
	var mailed := 0
	for entry in _metro_wallet.pending:
		if entry.kind == "camera":
			mailed -= entry.amount
	_metro_mail_icon.visible = mailed > 0
	_metro_pending.visible = mailed > 0
	_metro_pending.text = AppLocale.t("Pending  $%d") % mailed
	_metro_points.visible = _metro_wallet.points > 0
	_metro_points.text = AppLocale.t("Crashes  %d/%d") % [_metro_wallet.points, MetroWallet.POINT_LIMIT]
	if not _metro_wallet.history.is_empty():
		var receipt: Dictionary = _metro_wallet.history.back()
		if receipt.id != _last_receipt_id:
			_last_receipt_id = receipt.id
			if receipt.kind == "station":
				_metro_delta_remaining = 0.0
				_metro_delta.hide()
			else:
				_metro_delta_remaining = 1.8
				_set_text(_metro_delta, _receipt_amount(receipt.amount))
				_metro_delta.get_theme_stylebox("normal").bg_color = TEAL if receipt.amount > 0 else GOLD
				_metro_delta.show()
	if _overlay_kind == "metro_wallet":
		_show_receipts(_metro_wallet_page, _metro_wallet_selection)


func _refresh_points_warning() -> void:
	_metro_points_warning.visible = _metro_wallet_bar.visible and _metro_wallet.points == MetroWallet.POINT_LIMIT - 1
	if _metro_points_warning.visible:
		var remaining := ceili(MetroWallet.SAFE_DISTANCE - _metro_wallet.safe_metres)
		_metro_points_warning.text = AppLocale.t("Next crash sends you to the station · %d m to clear a point") % remaining


func _receipt_amount(amount: int) -> String:
	if amount == 0:
		return "$0"
	return "+$%d" % amount if amount > 0 else "−$%d" % -amount


static func rules_icon(camera: bool) -> ImageTexture:
	if not _rules_icons.has(camera):
		var art := '<path d="M6 10h5l3-4h8l3 4h5v17H6z" fill="#152d35"/><circle cx="18" cy="18.5" r="6" fill="#faedce"/><circle cx="18" cy="18.5" r="4" fill="#152d35"/>'
		if not camera:
			art = '<path d="M18 4l12 5v9q0 7-12 14Q6 25 6 18V9z" fill="#245995"/><path d="M18 9l2.4 5.2 5.6.6-4.2 4 1.3 5.6-5.1-3-5.1 3 1.3-5.6-4.2-4 5.6-.6z" fill="#fff4cf"/>'
		_rules_icons[camera] = _svg_texture('<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 36 36"><rect width="36" height="36" rx="6" fill="#152d35"/><rect x="1" y="1" width="34" height="34" rx="5" fill="#faedce"/>%s</svg>' % art)
	return _rules_icons[camera]


func _rules_image(parent: Control, rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.position = rect.position
	image.size = rect.size
	parent.add_child(image)
	return image


func _build_rules_alerts() -> void:
	_rules_signal = Panel.new()
	_rules_signal.name = "MetroSignal"
	_rules_signal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rules_signal.add_theme_stylebox_override("panel", _style(Color(INK, 0.94)))
	_telemetry.add_child(_rules_signal)
	_rules_signal.size = Vector2(194, 42)
	_rules_signal.hide()
	_rules_signal_icon = _rules_image(_rules_signal, Rect2(9, 5, 32, 32))
	_rules_signal_text = _label(_rules_signal, "", Rect2(43, 0, 142, 42), 24, CREAM, true)
	_rules_signal_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_response_banner = Panel.new()
	_response_banner.name = "RoadResponse"
	_response_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_response_banner.add_theme_stylebox_override("panel", _style(Color(INK, 0.96)))
	_telemetry.add_child(_response_banner)
	_response_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_response_banner.offset_left = -190
	_response_banner.offset_right = 190
	_response_banner.offset_top = 78
	_response_banner.offset_bottom = 130
	_response_banner.hide()
	_rules_image(_response_banner, Rect2(11, 8, 36, 36)).texture = rules_icon(false)
	_response_text = _label(_response_banner, "", Rect2(53, 1, 317, 50), 24, GOLD, true)
	_response_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_camera_notice = Panel.new()
	_camera_notice.name = "MetroCamera"
	_camera_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camera_notice.add_theme_stylebox_override("panel", _style(CREAM))
	_telemetry.add_child(_camera_notice)
	_camera_notice.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_camera_notice.offset_left = -439
	_camera_notice.offset_right = -25
	_camera_notice.offset_top = -106
	_camera_notice.offset_bottom = -23
	_camera_notice.hide()
	_camera_photo = _rules_image(_camera_notice, Rect2(8, 9, 98, 65))
	_camera_icon = _rules_image(_camera_notice, Rect2(115, 7, 25, 25))
	_camera_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_camera_title = _label(_camera_notice, "", Rect2(147, 3, 260, 33), 22, CORAL, true)
	_camera_detail = _label(_camera_notice, "", Rect2(116, 34, 291, 45), 16, INK)
	_camera_detail.add_theme_constant_override("line_spacing", 0)
	_camera_flash = ColorRect.new()
	_camera_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camera_notice.add_child(_camera_flash)
	_camera_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_road_response(stage: String, can_skip: bool, offer_tow := false) -> void:
	if _response_text.get_meta("_l10n_en") != stage:
		_set_text(_response_text, stage)
	var mode := RoadResponse.NONE
	if offer_tow:
		mode = RoadResponse.TOW_OFFER
	elif not stage.is_empty():
		mode = RoadResponse.SKIPPABLE if can_skip else RoadResponse.WAITING
	if _response_mode == mode:
		return
	_response_mode = mode
	_touch_contacts.clear()
	set_work_action("")
	_rules_signal.hide()
	_camera_notice.visible = not _responding and _overlay_kind == "hidden" and not _camera_notices.is_empty()
	_map.visible = not _responding
	_timing.visible = not _responding and not _duty
	_duty_panel.visible = not _responding and _duty
	_speed_group.visible = not _responding
	_metro_crane_button.size = CONTEXT_BUTTON_SIZE if offer_tow else _metro_gps_button.size
	_refresh_metro_service_status()
	_refresh_metro_navigation()
	_sync_responder_buttons()
	_sync_wreck_reset()
	_layout_pedals()


func set_rules_signal(color: int, seconds: int, camera: bool) -> void:
	if _responding:
		return
	if _rules_signal.visible != (color >= 0):
		_rules_signal.visible = color >= 0
		_layout_metro_toast()
	if color < 0:
		return
	_rules_signal_icon.texture = rules_icon(camera)
	_rules_signal_text.add_theme_color_override("font_color", RULES_COLORS[color])
	_set_text(_rules_signal_text, "%s · %d s" % [RULES_LIGHTS[color], seconds])


func show_camera_capture(receipt: Dictionary, flash: bool, model: Node3D) -> void:
	var photo := MetroPhoto.new()
	_camera_notice.add_child(photo)
	photo.capture(model)
	_camera_photos[receipt.id] = photo
	_queue_camera_notice(receipt, false, flash)


func show_camera_letter(receipt: Dictionary) -> void:
	_queue_camera_notice(receipt, true, false)


func _queue_camera_notice(receipt: Dictionary, delivered: bool, flash: bool) -> void:
	var notice := receipt.duplicate()
	notice.balance = receipt.balance if delivered else _metro_wallet.balance
	notice.delivered = delivered
	notice.flash = flash
	notice.duration = 4.0 if delivered else 2.5
	_camera_notices.append(notice)
	if _camera_notices.size() == 1:
		_show_camera_notice()


func _show_camera_notice() -> void:
	var notice := _camera_notices[0]
	_camera_remaining = notice.duration
	_camera_photo.texture = _camera_photos[notice.id].get_texture()
	_camera_icon.texture = _metro_mail_icon.texture if notice.delivered else rules_icon(true)
	_camera_flash.visible = notice.flash and _preferences.effect_scale() > 0
	_camera_notice.modulate.a = 1.0
	_refresh_camera_notice()
	_camera_notice.visible = not _responding and _overlay_kind == "hidden"


func _refresh_camera_notice() -> void:
	var receipt := _camera_notices[0]
	var car: String = RacingGame.VEHICLE_NAMES[RacingGame.VEHICLE_IDS.find(receipt.vehicle_id)]
	var place := AppLocale.metro_location(receipt.location)
	var amount := AppLocale.t("Red light  −$%d" if receipt.delivered else "Captured  ·  Pending $%d") % -receipt.amount
	_camera_title.text = amount
	var funds := AppLocale.t("Wallet  $%d" if receipt.delivered else "At capture  $%d") % receipt.balance
	_camera_detail.text = "#%d  %s\n%s  ·  %s" % [receipt.id, place, AppLocale.t(car), funds]


func _finish_camera_notice() -> void:
	var notice: Dictionary = _camera_notices.pop_front()
	if notice.delivered:
		_camera_photos[notice.id].queue_free()
		_camera_photos.erase(notice.id)
	if _camera_notices.is_empty():
		_camera_photo.texture = null
		_camera_notice.hide()
	else:
		_show_camera_notice()


func _build_controls() -> void:
	_top_actions = HBoxContainer.new()
	_top_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_actions.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_top_actions.offset_left = -111
	_top_actions.offset_right = 111
	_top_actions.offset_top = 24
	_top_actions.offset_bottom = 68
	_top_actions.add_theme_constant_override("separation", 10)
	add_child(_top_actions)
	_view_button = _button(_top_actions, "VIEW", Rect2(), CREAM, INK, 19, view_requested.emit)
	_view_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pause := _button(_top_actions, "PAUSE", Rect2(), CREAM, INK, 19, pause_requested.emit)
	pause.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view_button.focus_mode = Control.FOCUS_NONE
	pause.focus_mode = Control.FOCUS_NONE
	_siren_button = _button(self, "", Rect2(25, 0, 174, 57), INK, CREAM, 23, siren_requested.emit)
	_work_button = _button(self, "", Rect2(Vector2.ZERO, CONTEXT_BUTTON_SIZE), CORAL, CREAM, 23, work_requested.emit)
	_wreck_reset_button = _button(self, "RESET" if OS.has_feature("mobile") else "RESET  /  R", Rect2(Vector2.ZERO, CONTEXT_BUTTON_SIZE), CORAL, CREAM, 25, restart_requested.emit)
	_wreck_reset_button.name = "WreckReset"
	_wreck_reset_button.focus_mode = Control.FOCUS_NONE
	_wreck_reset_button.accessibility_name = "Reset"
	_wreck_reset_button.hide()
	_siren_button.focus_mode = Control.FOCUS_NONE
	_work_button.focus_mode = Control.FOCUS_NONE
	_horn_button = _button(self, "", Rect2(Vector2.ZERO, CONTEXT_BUTTON_SIZE), CREAM, INK, 23, horn_requested.emit)
	_horn_button.name = "Horn"
	_horn_button.focus_mode = Control.FOCUS_NONE
	_horn_button.accessibility_name = "Horn"
	_horn_button.tooltip_text = "Horn (B)" if not OS.has_feature("mobile") else ""
	var horn_icon := '<svg xmlns="http://www.w3.org/2000/svg" width="36" height="36" viewBox="0 0 36 36"><path d="M3 13h7l11-7v24l-11-7H3z" fill="#%s"/><path d="M25 13q7 5 0 10m4-14q10 9 0 18" fill="none" stroke="#%s" stroke-width="2.5" stroke-linecap="round"/></svg>'
	var ink := INK.to_html(false)
	_horn_button.icon = _svg_texture(horn_icon % [ink, ink])
	_horn_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_brake = _pedal(false)
	_accelerator = _pedal(true)
	add_child(_brake)
	add_child(_accelerator)

func _build_flight_controls() -> void:
	_flight_deck = Control.new()
	_flight_deck.name = "FlightDeck"
	_flight_deck.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flight_deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flight_deck)
	var telemetry := HBoxContainer.new()
	telemetry.position = Vector2(25, 24)
	telemetry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	telemetry.add_theme_constant_override("separation", 8)
	_flight_deck.add_child(telemetry)
	_flight_readout = _label(telemetry, "", Rect2(0, 0, 156, 48), 28, CREAM, true)
	_flight_status = _label(telemetry, "", Rect2(0, 0, 116, 48), 24, GOLD, true)
	_flight_damage = _label(telemetry, "", Rect2(0, 0, 144, 48), 22, CREAM, true)
	for readout: Label in [_flight_readout, _flight_status, _flight_damage]:
		readout.custom_minimum_size = readout.size
		readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		readout.add_theme_stylebox_override("normal", _style(INK))
	var pause := _button(_flight_deck, "PAUSE", Rect2(0, 0, 108, 48), CREAM, INK, 22, pause_requested.emit)
	pause.name = "Pause"
	pause.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 25)
	pause.focus_mode = Control.FOCUS_NONE
	_flight_action = _button(_flight_deck, "", Rect2(Vector2.ZERO, CONTEXT_BUTTON_SIZE), CORAL, CREAM, 23, work_requested.emit)
	_flight_action.name = "FlightAction"
	_flight_action.focus_mode = Control.FOCUS_NONE
	_flight_action.add_theme_stylebox_override("disabled", _style(INK))
	_flight_action.add_theme_color_override("font_disabled_color", CREAM.darkened(0.2))
	_flight_attack = _button(_flight_deck, "", Rect2(Vector2.ZERO, CONTEXT_BUTTON_SIZE), CORAL, CREAM, 23, func() -> void: pass)
	_flight_attack.name = "FlightAttack"
	_flight_attack.focus_mode = Control.FOCUS_NONE
	_flight_attack.hide()
	var guide := "TILT BACK TO CLIMB   ·   FORWARD TO DIVE   ·   LEAN TO TURN" if OS.has_feature("mobile") else "W / S   CLIMB & DIVE     ·     A / D   TURN"
	_flight_hint = _label(_flight_deck, guide, Rect2(0, 0, 600, 42), 21, CREAM, true)
	_flight_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flight_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE, 24)
	_flight_hint.add_theme_stylebox_override("normal", _style(INK))


func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	_ticket = Control.new()
	_ticket.size = TICKET_SIZE
	_ticket.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_ticket)
	_grid_controls = _label(_overlay, "", Rect2(), 18, CREAM)
	_grid_controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_grid_controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_grid_controls.offset_left = -560
	_grid_controls.offset_right = -28
	_grid_controls.offset_top = -52
	_grid_controls.offset_bottom = -20
	_grid_controls.add_theme_color_override("font_shadow_color", INK)
	_grid_controls.add_theme_constant_override("shadow_offset_y", 2)
	_garage_version = _label(_overlay, "v%s" % ProjectSettings.get_setting("application/config/version"), Rect2(), 22, CREAM, true)
	_garage_version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_garage_version.add_theme_color_override("font_shadow_color", INK)
	_garage_version.add_theme_constant_override("shadow_offset_y", 2)
	_garage_version.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_garage_version.offset_left = -304
	_garage_version.offset_right = -196
	_garage_version.offset_top = 28
	_garage_version.offset_bottom = 76
	_garage_finish = HBoxContainer.new()
	_garage_finish.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_garage_finish)
	_garage_finish.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_garage_finish.offset_left = -400
	_garage_finish.offset_right = -28
	_garage_finish.offset_top = -113
	_garage_finish.offset_bottom = -63
	_garage_finish.add_theme_constant_override("separation", 10)
	_garage_paint = _button(_garage_finish, "PAINT", Rect2(0, 0, 177, 50), CREAM, INK, 21, paint_requested.emit)
	_garage_paint.name = "Paint"
	_garage_kit = _button(_garage_finish, "BODY KIT", Rect2(0, 0, 185, 50), INK, CREAM, 21, exterior_requested.emit)
	_garage_kit.name = "BodyKit"
	_garage_preferences = _button(_overlay, "SETTINGS", Rect2(0, 0, 185, 48), INK, CREAM, 22, preferences_requested.emit)
	_garage_preferences.name = "GarageSettings"
	_garage_preferences.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 28)
	_garage_preferences.offset_top -= 95
	_garage_preferences.offset_bottom -= 95

	_orbit_entry = _button(_overlay, "INSPECT", Rect2(0, 0, 156, 48), CREAM, INK, 24, func() -> void: orbit_requested.emit(_overlay_kind == "pause"))
	_orbit_entry.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 28)
	_overlay.add_child(orbit)
	orbit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	orbit.offset_top = 82
	_orbit_tools = HBoxContainer.new()
	_overlay.add_child(_orbit_tools)
	_orbit_tools.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_orbit_tools.offset_top = 24
	_orbit_tools.alignment = BoxContainer.ALIGNMENT_CENTER
	_orbit_tools.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_orbit_tools.add_theme_constant_override("separation", 12)
	_orbit_back = _button(_orbit_tools, "BACK", Rect2(0, 0, 134, 48), INK, CREAM, 24, close_orbit)
	_button(_orbit_tools, "RESET VIEW", Rect2(0, 0, 164, 48), CREAM, INK, 24, orbit.reset_view)
	_orbit_hud_toggle = _button(_orbit_tools, "SHOW HUD", Rect2(0, 0, 160, 48), TEAL, INK, 24, _toggle_photo_hud)
	if OS.is_debug_build():
		_build_paint_pack_picker()

	var start := _page("start")
	_label(start, "FREE DRIVE", Rect2(38, 150, 400, 33), 31, INK, true)
	_start_line_one = _label(start, "WHAT THE", Rect2(33, 177, START_TITLE_WIDTH, 112), 103, INK, true)
	_start_line_two = _label(start, "FUN CAR", Rect2(33, 255, START_TITLE_WIDTH, 112), 106, INK, true)
	_rule(start, 372, INK)
	_vehicle = _vehicle_selector(start)
	_vehicle.add_theme_color_override("font_disabled_color", INK)
	_vehicle.add_theme_stylebox_override("disabled", _style(Color("dfcfaa")))
	_vehicle_duty_label = _label(start, "", Rect2(37, 417, 97, 20), 15, Color("226358"), true)
	_vehicle_duty_label.hide()
	_metro_duty_button = _button(start, "", Rect2(35, 452, 402, 49), GOLD, INK, 24, metro_duty_requested.emit.bind(RacingGame.MetroOrder.PRIMARY))
	_metro_duty_button.name = "MetroDuty"
	_crane_tow_button = _button(start, RacingGame.MetroCraneTowDuty.TITLE, Rect2(171, 452, 130, 49), GOLD, INK, 17, metro_duty_requested.emit.bind(RacingGame.MetroOrder.CRANE_TOW))
	_crane_tow_button.name = "CraneRescue"
	_crash_rescue_button = _button(start, "Crash Rescue", Rect2(307, 452, 130, 49), CORAL, CREAM, 17, metro_duty_requested.emit.bind(RacingGame.MetroOrder.CRASH_RESCUE))
	_crash_rescue_button.name = "CrashRescue"
	_taxi_style_button = _button(start, "", Rect2(35, 452, 402, 49), GOLD, INK, 24, taxi_style_requested.emit)
	_taxi_style_button.name = "TaxiStyle"
	_rule(start, 516, INK)
	_map_detail = _label(start, "", Rect2(36, 528, 400, 62), 18, INK)
	_map_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_best = _label(start, "", Rect2(36, 606, 400, 24), 17, INK)
	_drive_button = _button(start, "DRIVE  ››", Rect2(35, 634, 196, 51), CORAL, CREAM, 36, start_requested.emit)
	_free_drive_button = _button(start, "CHANGE MAP", Rect2(241, 634, 196, 51), INK, CREAM, 28, open_free_drive_maps)
	_railway_button = _button(start, "RAILWAY", Rect2(35, 692, 110, 44), Color("226358"), CREAM, 23, show_overlay.bind("rail_select"))
	_railway_button.name = "Railway"
	_fly_button = _button(start, "FLY  ›", Rect2(153, 692, 76, 44), GOLD, INK, 25, show_overlay.bind("flight_select"))
	_fly_button.name = "Fly"
	_vr_button = _button(start, "VR / BLE" if OS.has_feature("ios") else "VR", Rect2(237, 692, 124, 44), TEAL, INK, 23 if OS.has_feature("ios") else 27, show_overlay.bind("vr_select"))
	_vr_button.name = "VRFlight"
	_button(start, "F1", Rect2(369, 692, 68, 44), CORAL, CREAM, 27, f1_requested.emit).name = "F1"

	var rail_select := _page("rail_select")
	rail_select.name = "RailSelection"
	_label(rail_select, "RAILWAY", Rect2(33, 134, 406, 76), 76, INK, true)
	_rule(rail_select, 234, INK)
	_rail_train_button = _rail_picker(rail_select, "TRAIN", "RailTrain", 252, _cycle_rail_train)
	_rail_train_detail = _label(rail_select, "", Rect2(138, 298, 299, 27), 15, INK)
	_rail_train_detail.name = "TrainDetails"
	_rail_route_button = _rail_picker(rail_select, "SERVICE", "RailRoute", 342, _cycle_rail_route)
	_rail_start_button = _rail_picker(rail_select, "START", "RailStart", 410, _cycle_rail_start, show_overlay.bind("rail_stations"))
	_rail_region = _label(rail_select, "", Rect2(138, 456, 299, 27), 16, INK)
	_rail_region.name = "RailRegion"
	_rail_entry_button = _button(rail_select, "SURFACE ENTRY", Rect2(35, 498, 196, 45), TEAL, INK, 24, _quick_rail_start.bind(false))
	_rail_entry_button.name = "QuickEntry"
	_rail_underground_button = _button(rail_select, "UNDERGROUND", Rect2(241, 498, 196, 45), TEAL, INK, 24, _quick_rail_start.bind(true))
	_rail_underground_button.name = "QuickUnderground"
	_rail_direction_button = _button(rail_select, "FORWARD DIRECTION", Rect2(35, 558, 402, 45), Color("dfd3b5"), INK, 25, _reverse_rail_start)
	_rail_direction_button.name = "RailDirection"
	_rail_launch_button = _button(rail_select, "DRIVE  ››", Rect2(35, 624, 402, 58), CORAL, CREAM, 37, railway_requested.emit)
	_rail_launch_button.name = "RailLaunch"
	var rail_garage := _button(rail_select, "GARAGE", Rect2(35, 697, 402, 38), INK, CREAM, 25, show_overlay.bind("start"))
	rail_garage.name = "Garage"
	var rail_controls: Array[Button] = [_rail_train_button, _rail_route_button, _rail_start_button, _rail_entry_button, _rail_underground_button, _rail_direction_button, _rail_launch_button, rail_garage]
	for index in rail_controls.size() - 1:
		var here := rail_controls[index]
		var below := rail_controls[index + 1]
		here.focus_neighbor_bottom = here.get_path_to(below)
		below.focus_neighbor_top = below.get_path_to(here)

	var rail_stations := _page("rail_stations")
	rail_stations.name = "RailStations"
	_label(rail_stations, "START STATION", Rect2(33, 143, 406, 76), 64, INK, true)
	_rule(rail_stations, 234, INK)
	_label(rail_stations, "SURFACE", Rect2(35, 241, 402, 28), 22, INK, true)
	_label(rail_stations, "UNDERGROUND", Rect2(35, 516, 402, 28), 22, INK, true)
	_rail_station_back = _button(rail_stations, "BACK", Rect2(35, 684, 402, 48), INK, CREAM, 28, close_railway_selection)
	_rail_station_back.name = "Back"

	var destinations := _page("free_drive_select")
	destinations.name = "FreeDriveSelection"
	_label(destinations, "FREE DRIVE", Rect2(33, 140, 406, 56), 48, INK, true)
	_rule(destinations, 205, INK)
	var destination_colors := [TEAL, GOLD, Color("b4cba9"), Color("f0b775"), Color("8fb6c9"), Color("bbca9e"), Color("e8a38b")]
	var top := 212.0
	for index in FREE_DRIVE_MAP_NAMES.size():
		var map_name: String = FREE_DRIVE_MAP_NAMES[index]
		var choice := _button(destinations, map_name.to_upper(), Rect2(35, top, 402, 44), destination_colors[index], INK, 26, _choose_free_drive_map.bind(index))
		choice.name = map_name.replace(" ", "")
		choice.accessibility_description = AppLocale.t(FREE_DRIVE_MAP_DETAILS[index])
		if index <= Destination.METRO_CITY:
			_label(destinations, FREE_DRIVE_MAP_DETAILS[index], Rect2(37, top + 45, 400, 24), 14, INK).name = String(choice.name) + "Details"
			top += 99.0 if index == Destination.METRO_CITY else 67.0
		else:
			top += 51.0
		_destination_buttons.append(choice)
	_map_picker_back = _button(destinations, "GARAGE", Rect2(35, 681, 402, 48), INK, CREAM, 28, close_free_drive_maps)
	_map_picker_back.name = "Garage"
	for index in _destination_buttons.size():
		var here := _destination_buttons[index]
		var below := _destination_buttons[index + 1] if index + 1 < _destination_buttons.size() else _map_picker_back
		here.focus_neighbor_bottom = here.get_path_to(below)
		below.focus_neighbor_top = below.get_path_to(here)

	_add_destination_challenge(destinations, Destination.PORT_ALDER, "RIDGE ASCENT")
	_add_destination_challenge(destinations, Destination.PINE_PASS, "MEADOW RUN")

	var flight_select := _page("flight_select")
	flight_select.name = "FlightSelection"
	_label(flight_select, "FLY", Rect2(33, 154, 406, 110), 103, INK, true)
	_rule(flight_select, 271, INK)
	for index in FLIGHT_MAPS.size():
		var map := FLIGHT_MAPS[index]
		var map_name: String = FREE_DRIVE_MAP_NAMES[map]
		var choice := _choice_button(flight_select, map_name.to_upper(), Rect2(35 + 137 * index, 292, 128, 45), 22, _choose_flight_map.bind(map))
		choice.name = "FlightMap" + map_name.replace(" ", "")
		_flight_map_buttons.append(choice)
	_vehicle_flight_button = _button(flight_select, "", Rect2(35, 355, 402, 58), GOLD, INK, 36, flight_requested.emit)
	_vehicle_flight_button.name = "VehicleFlight"
	_vehicle_flight_button.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
			_vehicle_flight_button.accept_event()
			if event.is_action_pressed("ui_left"):
				vehicle_previous_requested.emit()
			else:
				vehicle_requested.emit()
	)
	for index in _flight_map_buttons.size():
		var choice := _flight_map_buttons[index]
		choice.focus_neighbor_left = choice.get_path_to(_flight_map_buttons[posmod(index - 1, FLIGHT_MAPS.size())])
		choice.focus_neighbor_right = choice.get_path_to(_flight_map_buttons[(index + 1) % FLIGHT_MAPS.size()])
		choice.focus_neighbor_bottom = choice.get_path_to(_vehicle_flight_button)
	var previous_choice := _vehicle_flight_button
	for species in range(BirdVisual.NAMES.size()):
		var bird_name: String = BirdVisual.NAMES[species]
		var launch := bird_flight_requested.emit.bind(species)
		var bird := _button(flight_select, bird_name.to_upper(), Rect2(35, 428 + species * 68, 402, 56), TEAL, INK, 36, launch)
		bird.name = bird_name
		previous_choice.focus_neighbor_bottom = previous_choice.get_path_to(bird)
		bird.focus_neighbor_top = bird.get_path_to(previous_choice)
		previous_choice = bird
	var garage := _button(flight_select, "GARAGE", Rect2(35, 648, 402, 58), INK, CREAM, 29, show_overlay.bind("start"))
	garage.name = "Garage"
	previous_choice.focus_neighbor_bottom = previous_choice.get_path_to(garage)
	garage.focus_neighbor_top = garage.get_path_to(previous_choice)

	var flight_pause := _page("flight_pause")
	_flight_subject = _label(flight_pause, "", Rect2(38, 159, 400, 35), 31, INK, true)
	_label(flight_pause, "PAUSED", Rect2(33, 196, 406, 110), 103, INK, true)
	_rule(flight_pause, 320, INK)
	_flight_resume = _button(flight_pause, "RESUME", Rect2(35, 349, 402, 70), CORAL, CREAM, 42, pause_requested.emit)
	_button(flight_pause, "CENTRE CONTROLS", Rect2(35, 439, 402, 58), TEAL, INK, 29, calibrate_requested.emit)
	_button(flight_pause, "RESTART", Rect2(35, 511, 402, 58), TEAL, INK, 29, restart_requested.emit)
	_button(flight_pause, "GARAGE", Rect2(35, 601, 402, 58), INK, CREAM, 29, flight_garage_requested.emit).name = "Garage"

	_build_vr_menu()

	var paused := _page("pause")
	_label(paused, "POSTCARD RALLY", Rect2(38, 159, 400, 35), 31, INK, true)
	_pause_title = _label(paused, "PAUSED", Rect2(33, 196, 406, 110), 103, INK, true)
	_rule(paused, 320, INK)
	_resume_button = _button(paused, "RESUME", Rect2(35, 349, 402, 70), CORAL, CREAM, 42, pause_requested.emit)
	_pause_restart = _button(paused, "RESTART", Rect2(35, 438, 196, 62), TEAL, INK, 31, restart_requested.emit)
	_pause_kit = _button(paused, "BODY KIT", Rect2(241, 438, 196, 62), TEAL, INK, 22, exterior_requested.emit)
	_pause_kit.name = "BodyKit"
	_pause_calibrate = _button(paused, "CALIBRATE", Rect2(35, 516, 196, 62), TEAL, INK, 28, calibrate_requested.emit)
	_pause_paint = _button(paused, "PAINT", Rect2(241, 516, 196, 62), TEAL, INK, 28, paint_requested.emit)
	_pause_garage = _button(paused, "GARAGE", Rect2(35, 595, 402, 62), TEAL, INK, 31, selection_requested.emit)
	_pause_maps = _button(paused, "CHANGE MAP", Rect2(241, 595, 196, 62), GOLD, INK, 28, open_free_drive_maps)
	_pause_maps.hide()
	_button(paused, "SETTINGS", Rect2(35, 669, 402, 43), INK, CREAM, 22, preferences_requested.emit).name = "PauseSettings"
	_metro_wallet_button = _button(paused, "METRO STATEMENT", Rect2(241, 669, 196, 43), GOLD, INK, 21, show_overlay.bind("metro_wallet"))
	_metro_wallet_button.name = "MetroStatement"
	_metro_wallet_button.hide()
	_build_metro_statement()
	_build_station_result()
	_pause_message = _label(paused, "", Rect2(36, 321, 401, 27), 20, INK, true)
	_pause_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_siren_volume_button = _button(paused, "", Rect2(35, 276, 196, 38), INK, CREAM, 22, siren_volume_requested.emit)
	_siren_mute_button = _button(paused, "", Rect2(241, 276, 196, 38), INK, CREAM, 22, siren_mute_requested.emit)

	var result := _page("result")
	_result_heading = _label(result, "", Rect2(36, 154, 400, 26), 20, INK, true)
	_result_title = _label(result, "FINISH", Rect2(31, 187, 404, 91), 97, INK, true)
	_rule(result, 294, INK)
	_result_time = _label(result, "", Rect2(32, 297, 406, 84), 76, INK, true)
	_result_penalty = _label(result, "", Rect2(37, 378, 400, 28), 19, INK)
	_result_best = _label(result, "", Rect2(37, 411, 400, 28), 23, INK, true)
	_rule(result, 445, INK)
	for index in range(3):
		_result_splits.append(_label(result, "", Rect2(37, 454 + index * 33, 400, 30), 22, INK))
	_retry_button = _button(result, "RETRY", Rect2(35, 602, 402, 58), CORAL, CREAM, 35, restart_requested.emit)
	_button(result, "EXPLORE MAP", Rect2(35, 672, 402, 42), TEAL, INK, 25, free_drive_requested.emit)

	_build_preferences()
func _build_paint_pack_picker() -> void:
	_paint_pack_entry = _button(_orbit_tools, "PAINT PACK", Rect2(0, 0, 165, 48), TEAL, INK, 24, _toggle_paint_pack_picker)
	_paint_pack_panel = PanelContainer.new()
	_paint_pack_panel.position = Vector2(25, 95)
	var style := _style(CREAM)
	style.set_content_margin_all(14)
	_paint_pack_panel.add_theme_stylebox_override("panel", style)
	_overlay.add_child(_paint_pack_panel)
	_paint_pack_panel.hide()
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 294
	rows.add_theme_constant_override("separation", 10)
	_paint_pack_panel.add_child(rows)
	_paint_pack_dialog = FileDialog.new()
	_paint_pack_dialog.title = "Choose Local Paint Pack"
	_paint_pack_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_paint_pack_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_paint_pack_dialog.filters = PackedStringArray(["*.json ; JSON Paint Pack"])
	_paint_pack_dialog.use_native_dialog = true
	_paint_pack_dialog.file_selected.connect(paint_pack_requested.emit)
	add_child(_paint_pack_dialog)
	_button(rows, "CHOOSE JSON", Rect2(0, 0, 294, 43), INK, CREAM, 24, _paint_pack_dialog.popup_centered_ratio.bind(0.7))
	_paint_pack_metadata = _label(rows, "", Rect2(), 18, INK)
	_paint_pack_metadata.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_paint_pack_error = _label(rows, "", Rect2(), 18, CORAL)
	_paint_pack_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	rows.add_child(actions)
	_paint_pack_enable = _button(actions, "ENABLE", Rect2(0, 0, 142, 43), CORAL, CREAM, 24, paint_pack_enabled.emit)
	_paint_pack_disable = _button(actions, "DISABLE", Rect2(0, 0, 142, 43), INK, CREAM, 24, paint_pack_disabled.emit)
	set_paint_pack(null, null)

func _toggle_paint_pack_picker() -> void:
	_paint_pack_panel.visible = not _paint_pack_panel.visible
	if not _paint_pack_panel.visible:
		paint_pack_preview_closed.emit()

func set_paint_pack_available(available: bool) -> void:
	_paint_pack_available = available

func set_paint_pack(pack: LocalPaintPack, active: LocalPaintPack) -> void:
	_paint_pack_metadata.visible = pack != null
	if pack != null:
		var state := "ENABLED" if pack == active else "PREVIEW"
		_paint_pack_metadata.text = "%s    /    V%d\n%s    /    #%s\nAuthor  %s\nSource  %s\nLicense  %s" % [state, LocalPaintPack.FORMAT_VERSION, pack.id, pack.color.to_html(false).to_upper(), pack.author, pack.source, pack.license]
	_paint_pack_enable.visible = pack != null and pack != active
	_paint_pack_disable.visible = active != null
	set_paint_pack_error("")

func set_paint_pack_error(reason: String) -> void:
	_paint_pack_error.text = reason
	_paint_pack_error.visible = not reason.is_empty()
	_paint_pack_panel.reset_size.call_deferred()

func _build_metro_statement() -> void:
	var page := Panel.new()
	page.name = "MetroStatement"
	page.position.y = 75
	page.size = Vector2(TICKET_SIZE.x, 600)
	page.add_theme_stylebox_override("panel", _style(CREAM))
	_ticket.add_child(page)
	_pages["metro_wallet"] = page
	_label(page, "METRO STATEMENT", Rect2(34, 14, 404, 59), 46, INK, true)
	_metro_wallet_summary = _label(page, "", Rect2(35, 75, 402, 36), 26, Color("226358"), true)
	_metro_wallet_distance = _label(page, "", Rect2(35, 110, 402, 30), 18, INK)
	_rule(page, 147, INK)
	for index in 5:
		var row := _choice_button(page, "", Rect2(35, 160 + index * 52, 402, 46), 21, _select_receipt.bind(index))
		_metro_wallet_rows.append(row)
	_metro_wallet_detail = _label(page, "", Rect2(35, 422, 402, 96), 17, INK)
	_metro_wallet_detail.add_theme_constant_override("line_spacing", 0)
	_metro_wallet_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_metro_wallet_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_metro_wallet_previous = _button(page, "‹  PREV", Rect2(35, 530, 115, 47), TEAL, INK, 21, _step_receipts.bind(-1))
	_metro_wallet_next = _button(page, "NEXT  ›", Rect2(161, 530, 115, 47), TEAL, INK, 21, _step_receipts.bind(1))
	_metro_wallet_back = _button(page, "BACK", Rect2(287, 530, 150, 47), INK, CREAM, 23, close_metro_wallet)
	_metro_wallet_back.name = "Back"


func _step_receipts(step: int) -> void:
	_show_receipts(_metro_wallet_page + step, 0)
	_metro_wallet_rows[0].grab_focus()


func _select_receipt(index: int) -> void:
	_show_receipts(_metro_wallet_page, index)


func _show_receipts(page: int, selected: int) -> void:
	_metro_wallet_page = page
	_metro_wallet_selection = selected
	var wallet := _metro_wallet
	_metro_wallet_summary.text = AppLocale.t("Wallet  $%d") % wallet.balance + "   ·   " + AppLocale.t("Due  $%d") % wallet.due
	_metro_wallet_distance.text = AppLocale.t("Crashes  %d/%d") % [wallet.points, MetroWallet.POINT_LIMIT]
	if wallet.points > 0:
		_metro_wallet_distance.text += "   ·   " + AppLocale.t("%d m to clear one point") % ceili(MetroWallet.SAFE_DISTANCE - wallet.safe_metres)
	var entries := wallet.history + wallet.pending
	entries.reverse()
	var first := page * _metro_wallet_rows.size()
	_metro_wallet_previous.disabled = first == 0
	_metro_wallet_next.disabled = first + _metro_wallet_rows.size() >= entries.size()
	_metro_wallet_detail.text = AppLocale.t("No receipts yet")
	for i in _metro_wallet_rows.size():
		var row := _metro_wallet_rows[i]
		var index := first + i
		row.visible = index < entries.size()
		if not row.visible:
			continue
		var entry: Dictionary = entries[index]
		var pending := index < wallet.pending.size()
		var title := AppLocale.t(RECEIPT_TITLES[entry.kind])
		var amount := _receipt_amount(entry.amount)
		row.text = "%s     %s" % [title, amount]
		if pending:
			row.text = AppLocale.t("Pending") + "   ·   " + row.text
		row.set_pressed_no_signal(i == selected)
		if i != selected:
			continue
		var detail := PackedStringArray(["#%d    %s    %s" % [entry.id, title, amount]])
		if not entry.location.is_empty():
			detail.append(AppLocale.metro_location(entry.location))
		if entry.has("involved"):
			detail.append(AppLocale.t("%d involved · %d at fault") % [entry.involved, entry.responsible])
		if not pending:
			var totals := PackedStringArray([AppLocale.t("Wallet  $%d") % entry.balance, AppLocale.t("Due  $%d") % entry.due])
			if entry.waived > 0:
				totals.append(AppLocale.t("Waived  $%d") % entry.waived)
			if entry.repaid > 0:
				totals.append(AppLocale.t("Repaid  $%d") % entry.repaid)
			detail.append("   ·   ".join(totals))
		_metro_wallet_detail.text = "\n".join(detail)


func close_metro_wallet() -> void:
	show_overlay(_metro_wallet_return)


func _build_station_result() -> void:
	var page := _page("metro_station")
	page.name = "MetroStation"
	_label(page, "METRO POLICE STATION", Rect2(35, 151, 402, 61), 40, INK, true)
	_station_case = _label(page, "", Rect2(35, 216, 402, 31), 18, Color("226358"))
	_station_points = _label(page, "", Rect2(35, 248, 402, 62), 19, INK)
	_rule(page, 318, INK)
	_station_summary = _label(page, "", Rect2(35, 326, 402, 173), 21, INK)
	_station_summary.add_theme_constant_override("line_spacing", 0)
	_rule(page, 506, INK)
	_station_interrupted = _label(page, "", Rect2(35, 511, 402, 63), 18, CORAL)
	_station_interrupted.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_station_statement = _button(page, "METRO STATEMENT", Rect2(35, 582, 402, 48), TEAL, INK, 22, show_overlay.bind("metro_wallet"))
	_station_restart = _button(page, "DRIVE AGAIN", Rect2(35, 646, 196, 62), CORAL, CREAM, 28, restart_requested.emit)
	_station_garage = _button(page, "BACK TO GARAGE", Rect2(241, 646, 196, 62), INK, CREAM, 23, selection_requested.emit)


func show_station_result(receipt: Dictionary, interrupted: String) -> void:
	_station_case.text = "#%d   ·   %s" % [receipt.id, AppLocale.metro_location(receipt.location)]
	_station_points.text = AppLocale.t("%d involved · %d at fault") % [receipt.involved, receipt.responsible]
	_station_points.text += "\n" + AppLocale.t("Previous points %d · All points cleared") % receipt.prior_points
	var total: int = -receipt.crash_amount - receipt.amount + receipt.patrol_fine
	var paid: int = receipt.crash_debited + receipt.debited + receipt.patrol_debited
	var waived: int = receipt.crash_waived + receipt.waived + receipt.patrol_waived
	var lines := PackedStringArray()
	lines.append(AppLocale.t("Crash $%d   +   Station $%d") % [-receipt.crash_amount, -receipt.amount])
	if receipt.patrol_fine > 0:
		lines.append(AppLocale.t("Red light $%d") % receipt.patrol_fine)
	lines.append(AppLocale.t("Total $%d   ·   Paid $%d") % [total, paid])
	lines.append(AppLocale.t("Due  $%d") % receipt.due + "   ·   " + AppLocale.t("Waived  $%d") % waived)
	lines.append(AppLocale.t("Wallet  $%d") % receipt.balance)
	_station_summary.text = "\n".join(lines)
	if _metro_pending.visible:
		_station_summary.text += "   ·   " + _metro_pending.text
	_station_interrupted.text = AppLocale.t("Shift ended") if interrupted.is_empty() else AppLocale.t("Interrupted · %s") % AppLocale.t(interrupted)
	show_overlay("metro_station")


func _build_preferences() -> void:
	var page := Panel.new()
	page.name = "DrivingSettings"
	page.position = Vector2(0, 75)
	page.size = Vector2(TICKET_SIZE.x, 600)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_theme_stylebox_override("panel", _style(CREAM))
	_ticket.add_child(page)
	_pages["preferences"] = page
	_label(page, "DRIVING SETTINGS", Rect2(30, 18, 412, 63), 52, INK, true)
	var tab_x := 35
	for tab: StringName in PREFERENCE_TABS:
		var button := _choice_button(page, String(tab).to_upper(), Rect2(tab_x, 99, 128, 46), 22, _select_preferences_tab.bind(tab))
		button.name = tab
		_preference_tabs[tab] = button
		var group := Control.new()
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(group)
		_preference_groups[tab] = group
		var row_y := 155 if tab == &"Comfort" else 180
		var row_h := 45
		var row_step := 52
		var rows: Dictionary = PREFERENCE_TABS[tab]
		if tab == &"Controls":
			row_h = 40
			row_step = 44
		elif tab == &"Graphics":
			row_y = 190
			row_h = 49
			row_step = roundi(240.0 / (rows.size() - 1))
		for key: StringName in rows:
			var caption: String = rows[key][0]
			_label(group, caption, Rect2(35, row_y, 211, row_h), 24 if tab == &"Controls" else 22, INK)
			if key == &"metro_traffic":
				var options: Array = rows[key][1]
				for tier in options.size():
					var option: String = options[tier]
					var choice := _choice_button(group, "", Rect2(252 + tier * 63, row_y, 59, row_h), 18, _select_traffic.bind(tier))
					_set_text(choice, option)
					choice.name = "metro_traffic_" + option.to_lower()
					_traffic_choices.append(choice)
				row_y += row_step
				continue
			var decrease := _button(group, "−", Rect2(252, row_y, 48, row_h), TEAL, INK, 26, _adjust_preference.bind(key, -1))
			decrease.name = String(key) + "_decrease"
			decrease.accessibility_name = "Decrease " + caption
			var value_size := 18 if key in [&"hud_size", &"language", &"graphics_quality", &"frame_limit"] else 22
			_preference_values[key] = _label(group, "", Rect2(300, row_y, 89, row_h), value_size, INK)
			_preference_values[key].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var increase := _button(group, "+", Rect2(389, row_y, 48, row_h), TEAL, INK, 26, _adjust_preference.bind(key, 1))
			increase.name = String(key) + "_increase"
			increase.accessibility_name = "Increase " + caption
			if key == &"effect_intensity":
				_effect_adjusters.assign([decrease, increase])
			row_y += row_step
		tab_x += 137
	_steering_track = ColorRect.new()
	_steering_track.color = TEAL
	_steering_track.position = Vector2(35, 156)
	_steering_track.size = Vector2(402, 15)
	_steering_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preference_groups[&"Controls"].add_child(_steering_track)
	_rule(_steering_track, 0, INK, 200, 2, 15)
	_steering_marker = ColorRect.new()
	_steering_marker.color = CORAL
	_steering_marker.size = Vector2(10, 15)
	_steering_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steering_track.add_child(_steering_marker)
	_next_drive = _label(_preference_groups[&"Controls"], "Applies next drive", Rect2(35, 487, 402, 30), 18, CORAL)
	_button(page, "CANCEL", Rect2(35, 524, 125, 49), INK, CREAM, 24, close_preferences).name = "Cancel"
	_button(page, "DEFAULTS", Rect2(171, 524, 127, 49), TEAL, INK, 24, _reset_preferences).name = "Defaults"
	_preference_apply = _button(page, "APPLY", Rect2(310, 524, 127, 49), CORAL, CREAM, 27, _apply_preferences)
	_preference_apply.name = "Apply"

func _select_preferences_tab(selected: StringName) -> void:
	for tab: StringName in _preference_tabs:
		_preference_tabs[tab].set_pressed_no_signal(tab == selected)
		_preference_groups[tab].visible = tab == selected
	if _overlay_kind == "preferences":
		_telemetry.visible = selected == &"Comfort"
	_layout_readouts()
	_sync_pedals()

func set_preferences(preferences: DrivingPreferences) -> void:
	_preferences = preferences
	_layout_readouts()
	_layout_pedals()

func open_preferences(preferences: DrivingPreferences, delivery: bool = false) -> void:
	_preferences_return = _overlay_kind
	_delivery_preferences = delivery
	_draft_preferences.values.assign(preferences.values)
	_select_preferences_tab(&"Controls")
	show_overlay("preferences")
	_refresh_preferences()

func close_preferences() -> void:
	show_overlay(_preferences_return)

func is_editing_preferences() -> bool:
	return _overlay_kind == "preferences"

func _apply_preferences() -> void:
	preferences_applied.emit(_draft_preferences)
	close_preferences()

func _reset_preferences() -> void:
	_draft_preferences.reset()
	_refresh_preferences()

func _adjust_preference(key: StringName, direction: int) -> void:
	_draft_preferences.adjust(key, direction)
	_refresh_preferences()

func _select_traffic(tier: DrivingPreferences.TrafficDensity) -> void:
	_draft_preferences.values[&"metro_traffic"] = tier
	_refresh_preferences()

func _refresh_preferences() -> void:
	_next_drive.visible = _preferences_return == "pause"
	for rows: Dictionary in PREFERENCE_TABS.values():
		for key: StringName in rows:
			var value: Variant = _draft_preferences.values[key]
			if key == &"metro_traffic":
				var density := _draft_preferences.traffic_density(_delivery_preferences)
				for tier in _traffic_choices.size():
					_traffic_choices[tier].set_pressed_no_signal(tier == density)
				continue
			if key == &"language":
				_preference_values[key].text = AppLocale.language_value_label(int(value))
				continue
			if key == &"camera_motion":
				value = AppLocale.t("Reduced" if value == 0 else "Full")
			elif key in [&"dynamic_music", &"effects_enabled", &"metro_rules"]:
				value = AppLocale.t("Off" if value == 0 else "On")
			elif key == &"graphics_quality":
				value = AppLocale.t(["Low", "Standard", "High"][value])
			elif key == &"frame_limit":
				var fps: int = DrivingPreferences.FRAME_LIMITS[value]
				value = "%d FPS" % fps if fps else AppLocale.t("Uncapped")
			elif key == &"hud_size":
				value = AppLocale.t("Large" if value == 1 else "Standard")
			_preference_values[key].text = rows[key][1] % value
	var effects_off := _draft_preferences.values[&"effects_enabled"] == 0
	for button in _effect_adjusters:
		button.disabled = effects_off
	_preference_values[&"effect_intensity"].modulate.a = 0.45 if effects_off else 1.0
	_layout_readouts()
	_layout_pedals()


func refresh_language() -> void:
	for node in _l10n_nodes:
		if is_instance_valid(node) and node.has_meta("_l10n_en"):
			node.text = AppLocale.t(String(node.get_meta("_l10n_en")), node.get_meta("_l10n_stop_names"))
	_vehicle.accessibility_description = _vehicle_duty_label.text
	_layout_start_title()
	for index in _destination_buttons.size():
		_destination_buttons[index].accessibility_description = AppLocale.t(FREE_DRIVE_MAP_DETAILS[index])
	_refresh_preferences()
	_update_accelerator_caption()
	_refresh_metro_wallet()
	if not _camera_notices.is_empty():
		_refresh_camera_notice()
	_layout_metro_navigation()
	_refresh_metro_navigation()


func _layout_start_title() -> void:
	var zh := AppLocale.is_zh()
	var first_size := 74 if zh else 103
	if not zh and _free_drive and selected_free_drive_map == Destination.ALDER_VALE_RAILWAY:
		first_size = 92
	_start_line_one.add_theme_font_size_override("font_size", first_size)
	_start_line_two.add_theme_font_size_override("font_size", 76 if zh else 106)
	if _free_drive:
		var map_name: String = FREE_DRIVE_MAP_NAMES[selected_free_drive_map]
		var name_split := map_name.rfind(" ")
		_set_text(_start_line_one, map_name.left(name_split).to_upper())
		_set_text(_start_line_two, map_name.substr(name_split + 1).to_upper())
		if zh:
			var zh_map := AppLocale.t(map_name)
			var split_at := ceili(zh_map.length() * 0.5)
			_start_line_one.text = zh_map.substr(0, split_at)
			_start_line_two.text = zh_map.substr(split_at)
	_start_line_one.position.y = 186 if zh else 177
	_start_line_one.size = Vector2(START_TITLE_WIDTH, 84 if zh else 112)
	_start_line_two.position.y = 272 if zh else 255
	_start_line_two.size = Vector2(START_TITLE_WIDTH, 88 if zh else 112)


func _set_text(node: Control, raw: String, stop_names := false) -> void:
	node.set_meta("_l10n_en", raw)
	node.set_meta("_l10n_stop_names", stop_names)
	node.text = AppLocale.t(raw, stop_names)

func update_steering_preview(controls: MotionControls) -> void:
	if _overlay_kind != "preferences":
		return
	var draft := _draft_preferences.values
	var steering := controls.steering_for_tilt(draft[&"steering_sensitivity"] / 100.0, deg_to_rad(draft[&"steering_deadzone"]))
	_steering_marker.position.x = (_steering_track.size.x - _steering_marker.size.x) * (steering + 1.0) * 0.5

func _page(key: String) -> Control:
	var page := Control.new()
	page.size = TICKET_SIZE
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ticket.add_child(page)
	_pages[key] = page
	var art := Ticket.new()
	art.size = TICKET_SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(art)
	_art[key] = art
	return page

func _build_vr_menu() -> void:
	var selection := _page("vr_select")
	selection.name = "VRSelection"
	_vr_destination = _label(selection, "PORT ALDER", Rect2(36, 143, 400, 51), 36, INK, true)
	_vr_flight_tab = _choice_button(selection, "VR FLIGHT", Rect2(35, 208, 196, 60), 30, func() -> void: set_vr_subject(_vr_flyer))
	_vr_flight_tab.name = "VRFlightTab"
	_vr_drive_tab = _choice_button(selection, "VR DRIVE", Rect2(241, 208, 196, 60), 30, set_vr_subject.bind(VrBleProtocol.CAR_SUBJECT))
	_vr_drive_tab.name = "VRDrive"
	_vr_drive_tab.button_group = ButtonGroup.new()
	_vr_flight_tab.button_group = _vr_drive_tab.button_group
	_vr_flight_tab.set_pressed_no_signal(true)
	_rule(selection, 292, INK)
	_vr_vehicle = _label(selection, "", Rect2(35, 312, 402, 176), 43, INK, true)
	_vr_vehicle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vr_vehicle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vr_vehicle.hide()
	var subjects := ButtonGroup.new()
	var names := ["Biplane"] + BirdVisual.NAMES
	for index in names.size():
		var subject: String = names[index]
		var rect := Rect2(35 + (index % 2) * 206, 315 + floori(index * 0.5) * 58, 196, 50)
		var choice := _choice_button(selection, subject.to_upper(), rect, 28, set_vr_subject.bind(index))
		choice.name = subject
		choice.button_group = subjects
		choice.set_pressed_no_signal(index == 0)
		_vr_subject_buttons.append(choice)
	var modes := ButtonGroup.new()
	for index in VR_MODE_CAPTIONS.size():
		var choice := _choice_button(selection, VR_MODE_CAPTIONS[index], Rect2(35 + index * 137, 444, 128, 50), 20, set_vr_mode.bind(index as VrBleProtocol.FlightMode))
		choice.name = VR_MODE_CAPTIONS[index].capitalize().replace(" ", "")
		choice.button_group = modes
		choice.set_pressed_no_signal(index == 0)
		_vr_mode_buttons.append(choice)
	_add_vr_ble_labels(selection, Rect2(35, 501, 402, 34))
	_vr_launch = _button(selection, "START FLIGHT", Rect2(35, 544, 402, 64), CORAL, CREAM, 35, vr_start_requested.emit)
	_vr_launch.name = "StartFlight"
	_button(selection, "GARAGE", Rect2(35, 632, 402, 52), INK, CREAM, 27, show_overlay.bind("start")).name = "Garage"

	var paused := Panel.new()
	paused.name = "VRPause"
	paused.size = VR_PAUSE_SIZE
	paused.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paused.add_theme_stylebox_override("panel", _style(CREAM))
	_ticket.add_child(paused)
	_pages["vr_pause"] = paused
	_label(paused, "PAUSED", Rect2(24, 13, 198, 39), 34, INK, true)
	_vr_pause_mode = _label(paused, VR_MODE_CAPTIONS[_vr_mode], Rect2(224, 13, 224, 39), 23, INK, true)
	_vr_pause_mode.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_add_vr_ble_labels(paused, Rect2(24, 54, 424, 34))
	var optics_start := paused.get_child_count()
	_label(paused, "IPD", Rect2(24, 94, 320, 31), 25, INK, true)
	var ipd_readout := _label(paused, "%d mm" % roundi(VrStereo.DEFAULT_IPD_MM), Rect2(342, 94, 106, 31), 25, INK, true)
	ipd_readout.name = "IPDValue"
	ipd_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_vr_ipd = HSlider.new()
	_vr_ipd.name = "IPD"
	_vr_ipd.position = Vector2(24, 125)
	_vr_ipd.size = Vector2(424, 32)
	_vr_ipd.min_value = VrStereo.MIN_IPD_MM
	_vr_ipd.max_value = VrStereo.MAX_IPD_MM
	_vr_ipd.step = 1.0
	_vr_ipd.value = VrStereo.DEFAULT_IPD_MM
	var slider_colors := {"slider": Color("dfd3b5"), "grabber_area": Color("226358"), "grabber_area_highlight": INK}
	for style_name: String in slider_colors:
		var track := _style(slider_colors[style_name])
		track.content_margin_top = 4.0
		track.content_margin_bottom = 4.0
		_vr_ipd.add_theme_stylebox_override(style_name, track)
	_vr_ipd.value_changed.connect(func(value: float) -> void:
		_set_text(ipd_readout, "%d mm" % roundi(value))
		vr_optics_changed.emit())
	paused.add_child(_vr_ipd)
	_label(paused, "LENS DISTORTION", Rect2(24, 163, 424, 29), 24, INK, true)
	var lens_group := ButtonGroup.new()
	var lens_names := ["NONE", "LIGHT", "STANDARD"]
	for index in lens_names.size():
		var choice := _choice_button(paused, lens_names[index], Rect2(24 + index * 144, 194, 136, 36), 23, set_vr_distortion.bind(index as VrStereo.LensDistortion))
		choice.name = lens_names[index].capitalize()
		choice.button_group = lens_group
		choice.set_pressed_no_signal(index == vr_distortion)
		_vr_distortion_buttons.append(choice)
	_vr_optics = paused.get_children().slice(optics_start)
	_vr_resume = _button(paused, "RESUME", Rect2(24, 244, 208, 37), CORAL, CREAM, 25, pause_requested.emit)
	_vr_resume.name = "Resume"
	_button(paused, "GARAGE", Rect2(240, 244, 208, 37), INK, CREAM, 25, vr_garage_requested.emit).name = "Garage"
	_vr_pause_button = _button(self, "PAUSE", Rect2(0, 0, 100, 44), INK, CREAM, 22, pause_requested.emit)
	_vr_pause_button.name = "VRPauseButton"
	_vr_pause_button.focus_mode = Control.FOCUS_NONE
	_vr_pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 20)

func add_remote_display_choices() -> void:
	_vr_display_choices = Control.new()
	_vr_display_choices.name = "RemoteDisplay"
	_vr_display_choices.size = Vector2(208, 48)
	_vr_display_choices.hide()
	add_child(_vr_display_choices)
	_vr_display_choices.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 16)
	_vr_single_button = _choice_button(_vr_display_choices, "SINGLE VIEW", Rect2(0, 0, 110, 48), 20, remote_display_requested.emit.bind(true))
	_vr_single_button.name = "SingleView"
	_vr_stereo_button = _choice_button(_vr_display_choices, "STEREO VR", Rect2(114, 0, 94, 48), 20, remote_display_requested.emit.bind(false))
	_vr_stereo_button.name = "StereoVR"
	_vr_single_button.button_group = ButtonGroup.new()
	_vr_stereo_button.button_group = _vr_single_button.button_group
	_remote_garage = _button(_vr_display_choices, "GARAGE", Rect2(-128, 0, 112, 48), TEAL, INK, 22, show_overlay.bind("start"))
	_remote_garage.name = "RemoteGarage"
	_remote_garage.hide()

func show_remote_selection(paired: bool) -> void:
	_overlay.visible = not paired
	_remote_garage.visible = paired and single_view

func set_remote_display(single: bool) -> void:
	single_view = single
	_vr_single_button.set_pressed_no_signal(single)
	_vr_stereo_button.set_pressed_no_signal(not single)
	_set_text(_vr_drive_tab, "DRIVE" if single else "VR DRIVE")
	_set_text(_vr_flight_tab, "FLIGHT" if single else "VR FLIGHT")
	var pause := _pages["vr_pause"]
	for control in _vr_optics:
		control.visible = not single
	pause.size.y = 149.0 if single else VR_PAUSE_SIZE.y
	_vr_resume.position.y = pause.size.y - 50
	pause.get_node("Garage").position.y = _vr_resume.position.y
	for index in _vr_mode_buttons.size():
		var button := _vr_mode_buttons[index]
		var width := 196 if single else 128
		button.position.x = 35 + (103 if single else 137) * index
		button.custom_minimum_size.x = width
		button.size.x = width
	set_vr_subject(vr_subject())
	_select_vr_choice(_vr_mode_buttons, vr_mode())

func _add_vr_ble_labels(page: Control, row: Rect2) -> void:
	var code := _label(page, "", Rect2(row.position, Vector2(row.size.x * 0.45, row.size.y)), 21, INK, true)
	code.name = "PairingCode"
	_vr_ble_codes.append(code)
	var status := _label(page, "BLE DISCONNECTED", Rect2(row.position + Vector2(row.size.x * 0.45, 0), Vector2(row.size.x * 0.55, row.size.y)), 21, INK, true)
	status.name = "BluetoothStatus"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_vr_ble_statuses.append(status)

func set_vr_ble_status(code: String, status: String) -> void:
	for label in _vr_ble_codes:
		_set_text(label, code)
	for label in _vr_ble_statuses:
		_set_text(label, status)

func is_vr_overlay() -> bool:
	return _overlay_kind in VR_OVERLAYS

func vr_subject() -> int:
	return VrBleProtocol.CAR_SUBJECT if _vr_drive_tab.button_pressed else _vr_flyer

func set_vr_subject(slot: int) -> void:
	var driving := slot == VrBleProtocol.CAR_SUBJECT
	if not driving:
		_vr_flyer = slot
		_select_vr_choice(_vr_subject_buttons, slot)
	_vr_drive_tab.set_pressed_no_signal(driving)
	_vr_flight_tab.set_pressed_no_signal(not driving)
	for button in _vr_subject_buttons + _vr_mode_buttons:
		button.visible = not driving
	_vr_mode_buttons[VrBleProtocol.FlightMode.HEAD_STEERING].visible = not driving and not single_view
	if not driving:
		_select_vr_choice(_vr_mode_buttons, vr_mode())
	_vr_vehicle.visible = driving
	_set_text(_vr_destination, "Metro City" if driving else "PORT ALDER")
	_set_text(_vr_launch, "START DRIVE" if driving else "START FLIGHT")

func set_vr_vehicle(vehicle: String) -> void:
	_set_text(_vr_vehicle, vehicle)

func vr_mode() -> VrBleProtocol.FlightMode:
	if _vr_drive_tab.button_pressed or (single_view and _vr_mode == VrBleProtocol.FlightMode.HEAD_STEERING):
		return VrBleProtocol.FlightMode.REMOTE
	return _vr_mode

func set_vr_mode(mode: VrBleProtocol.FlightMode) -> void:
	_vr_mode_chosen = true
	_apply_vr_mode(mode)

func set_vr_remote_default(connected: bool) -> void:
	if not _vr_mode_chosen:
		_apply_vr_mode(VrBleProtocol.FlightMode.REMOTE if connected else VrBleProtocol.FlightMode.SIGHTSEEING)

func _apply_vr_mode(mode: VrBleProtocol.FlightMode) -> void:
	_vr_mode = mode
	_select_vr_choice(_vr_mode_buttons, mode)
	_set_text(_vr_pause_mode, VR_MODE_CAPTIONS[mode])

func vr_ipd_mm() -> float:
	return _vr_ipd.value

func set_vr_ipd_mm(value: float) -> void:
	_vr_ipd.value = value

func set_vr_distortion(distortion: VrStereo.LensDistortion) -> void:
	vr_distortion = distortion
	_select_vr_choice(_vr_distortion_buttons, distortion)
	vr_optics_changed.emit()

func _select_vr_choice(buttons: Array[Button], selected: int) -> void:
	for index in buttons.size():
		buttons[index].set_pressed_no_signal(index == selected)

func _vehicle_selector(parent: Control) -> Button:
	_vehicle_caption = _label(parent, "CAR", Rect2(37, 392, 97, 45), 23, INK, true)
	var picker := _button(parent, "", Rect2(138, 392, 300, 43), TEAL, INK, 28, vehicle_requested.emit)
	_label(picker, "‹", Rect2(10, -2, 26, 43), 29, INK, true)
	_label(picker, "›", Rect2(272, -2, 22, 43), 29, INK, true)
	_touch_actions[picker] = func(local: Vector2) -> void:
		if local.x < 52:
			vehicle_previous_requested.emit()
		else:
			vehicle_requested.emit()
	picker.gui_input.connect(func(input: InputEvent) -> void:
		if picker.disabled:
			return
		if input.is_action_pressed("ui_left"):
			picker.accept_event()
			vehicle_previous_requested.emit()
		elif input.is_action_pressed("ui_right"):
			picker.accept_event()
			vehicle_requested.emit()
		elif input is InputEventMouseButton and input.button_index == MOUSE_BUTTON_LEFT:
			picker.accept_event()
			if input.pressed:
				_selector_mouse_press = picker
				picker.grab_focus()
			elif _selector_mouse_press == picker:
				_selector_mouse_press = null
				if Rect2(Vector2.ZERO, picker.size).has_point(input.position):
					_touch_actions[picker].call(input.position)
	)
	return picker

func _rule(parent: Control, y: float, color: Color, x: float = 36, width: float = 401, height: float = 2) -> void:
	var line := ColorRect.new()
	line.color = color
	line.position = Vector2(x, y)
	line.size = Vector2(width, height)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

func _style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(5)
	return style

func _label(parent: Node, caption: String, rect: Rect2, font_size: int, color: Color, display: bool = false) -> Label:
	var label := Label.new()
	_set_text(label, caption)
	_l10n_nodes.append(label)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", AppLocale.title_font() if display else AppLocale.body_font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, rect: Rect2, background: Color, foreground: Color, font_size: int, action: Callable) -> Button:
	var button := Button.new()
	_set_text(button, caption)
	_l10n_nodes.append(button)
	button.position = rect.position
	button.size = rect.size
	button.custom_minimum_size = rect.size
	button.add_theme_font_override("font", AppLocale.title_font())
	button.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, foreground)
	button.add_theme_stylebox_override("normal", _style(background))
	button.add_theme_stylebox_override("hover", _style(background.lightened(0.11)))
	button.add_theme_stylebox_override("pressed", _style(background.darkened(0.11)))
	var focus := _style(background)
	focus.draw_center = false
	focus.border_color = foreground
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.pressed.connect(action)
	_touch_actions[button] = action.unbind(1)
	parent.add_child(button)
	return button

func _choice_button(parent: Control, caption: String, rect: Rect2, font_size: int, action: Callable) -> Button:
	var choice := _button(parent, caption, rect, Color("dfd3b5"), INK, font_size, action)
	choice.toggle_mode = true
	choice.add_theme_stylebox_override("pressed", _style(INK))
	choice.add_theme_stylebox_override("hover_pressed", _style(INK.lightened(0.11)))
	choice.add_theme_color_override("font_pressed_color", GOLD)
	choice.add_theme_color_override("font_hover_pressed_color", GOLD)
	_touch_actions[choice] = func(_point: Vector2) -> void:
		if choice.button_group != null:
			choice.button_pressed = true
		action.call()
	return choice

func _pedal(accelerator: bool) -> TouchScreenButton:
	var pedal := TouchScreenButton.new()
	pedal.name = "Accelerator" if accelerator else "Brake"
	pedal.texture_normal = pedal_texture(accelerator, false)
	if not accelerator:
		pedal.texture_pressed = pedal_texture(false, true)
	var hit_area := RectangleShape2D.new()
	hit_area.size = PEDAL_HIT_SIZE
	pedal.shape = hit_area
	pedal.shape_centered = true
	pedal.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	var label := _label(pedal, "GO" if accelerator else "BRAKE", Rect2(0, 52, 108, 32), 24, CREAM, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if accelerator:
		_accelerator_caption = label
	var bounds := ReferenceRect.new()
	bounds.name = "HitRegion"
	bounds.position = (PEDAL_TEXTURE_SIZE - PEDAL_HIT_SIZE) * 0.5
	bounds.size = PEDAL_HIT_SIZE
	bounds.editor_only = false
	bounds.border_color = TEAL
	bounds.border_width = 2.0
	bounds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bounds.hide()
	pedal.add_child(bounds)
	pedal.z_index = 1
	return pedal

static func pedal_texture(accelerator: bool, pressed: bool) -> ImageTexture:
	var fill := CORAL if accelerator else INK
	if pressed:
		fill = fill.lightened(0.28)
	var icon := '<path d="M47 47V29M61 47V29" stroke="#faedce" stroke-width="4" stroke-linecap="round"/>'
	if accelerator:
		icon = '<path d="m43 38 11-10 11 10M43 49l11-10 11 10M48 82l6 5 6-5" fill="none" stroke="#faedce" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>'
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="108" height="96" viewBox="0 0 108 96"><rect x="2" y="2" width="104" height="92" rx="11" fill="#%s" stroke="#faedce" stroke-opacity="0.85" stroke-width="2"/>%s</svg>' % [fill.to_html(false), icon]
	return _svg_texture(svg)

static func _svg_texture(svg: String) -> ImageTexture:
	var image := Image.new()
	var result := image.load_svg_from_string(svg)
	assert(result == OK)
	return ImageTexture.create_from_image(image)

func _layout() -> void:
	pivot_offset = size * 0.5
	var settings := _overlay_kind in ["preferences", "metro_wallet"]
	var ticket_width := minf(size.x * 0.39, size.y * 0.73)
	var ticket_scale := ticket_width / TICKET_SIZE.x
	_ticket.scale = Vector2(ticket_scale, ticket_scale if settings else size.y / TICKET_SIZE.y)
	_ticket.position = (size - TICKET_SIZE * _ticket.scale) * 0.5 if settings else Vector2.ZERO
	if _overlay_kind == "vr_pause":
		var pause_size := _pages["vr_pause"].size
		var panel_scale := minf(1.0, minf(size.x * 0.9 / pause_size.x, size.y * 0.42 / pause_size.y))
		var panel_size := pause_size * panel_scale
		_ticket.scale = Vector2.ONE * panel_scale
		_ticket.position = Vector2((size.x - panel_size.x) * 0.5, size.y - panel_size.y - 16.0)
	_layout_metro_navigation()
	_layout_readouts()
	_layout_pedals()

func _layout_metro_navigation() -> void:
	var service_visible := _metro_status_panel.visible
	var map_clearance := 2.0 if service_visible else 12.0
	var button_x := size.x + _map.offset_left - map_clearance - _metro_gps_button.size.x
	_metro_gps_button.position.x = button_x
	_metro_mode_button.position.x = button_x
	_metro_repair_button.position.x = button_x
	if _response_mode != RoadResponse.TOW_OFFER:
		_metro_crane_button.position.x = button_x
	var center := size.x * 0.5
	var left_clearance := center - _duty_panel.get_rect().end.x - 8.0
	var right_clearance := button_x - center - 8.0
	var width := clampf(minf(left_clearance, right_clearance) * 2.0, 0.0, 360.0)
	var left := center - width * 0.5
	_metro_status_panel.position = Vector2(left, 74.0)
	_metro_status_panel.size.x = width
	if service_visible:
		if _metro_service_status.stop_names and " ×" in _metro_service_detail.text:
			_wrap_bus_destinations()
		_metro_service_detail.offset_bottom = _metro_service_detail.offset_top + _metro_service_detail.get_minimum_size().y
		_metro_status_panel.size.y = _metro_service_detail.get_rect().end.y + 4.0
	_metro_nav_panel.position = Vector2(left, _metro_status_panel.get_rect().end.y + 4.0 if service_visible else 74.0)
	_metro_nav_panel.size.x = width
	_metro_turn_text.size.x = maxf(0.0, width - 64.0)
	_metro_target_label.size.x = _metro_turn_text.size.x
	_layout_metro_toast()

func _wrap_bus_destinations() -> void:
	var label := _metro_service_detail
	var font := label.get_theme_font("font")
	var pixels := label.get_theme_font_size("font_size")
	var parts := label.text.replace("\n", " · ").split(" · ")
	var lines := PackedStringArray([parts[0]])
	for index in range(1, parts.size()):
		var candidate := lines[-1] + " · " + parts[index]
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x <= label.size.x:
			lines[-1] = candidate
		else:
			lines.append(parts[index])
	label.text = "\n".join(lines)

func _layout_readouts() -> void:
	var preview := _overlay_kind == "preferences" and _preference_groups[&"Comfort"].visible
	var prefs := _draft_preferences.values if preview else _preferences.values
	var readout_scale := 1.25 if prefs[&"hud_size"] == 1 else 1.0
	_speed_group.scale = Vector2.ONE * readout_scale
	var speed_left := 25.0 + 97.0 * (readout_scale - 1.0) - size.x * 0.5 if preview else -97.0
	_speed_group.offset_left = speed_left
	_speed_group.offset_right = speed_left + 194.0
	_timing.scale = Vector2.ONE * (1.0 if _free_drive else readout_scale)

static func pedal_center(view_size: Vector2, size_percent: int, height_percent: int) -> Vector2:
	return Vector2(104.0 * size_percent / 100.0, view_size.y * height_percent / 100.0)


func _layout_pedals() -> void:
	var prefs := _draft_preferences.values if _overlay_kind == "preferences" else _preferences.values
	var scale_factor := prefs[&"pedal_size"] / 100.0
	var centre := pedal_center(size, prefs[&"pedal_size"], prefs[&"pedal_height"])
	var offset := PEDAL_TEXTURE_SIZE * scale_factor * 0.5
	var brake_position := centre - offset
	var accelerator_position := Vector2(size.x - centre.x, centre.y) - offset
	if _brake.position != brake_position or _accelerator.position != accelerator_position or _brake.scale.x != scale_factor:
		_brake.hide()
		_accelerator.hide()
		_brake.position = brake_position
		_accelerator.position = accelerator_position
		for pedal: TouchScreenButton in [_brake, _accelerator]:
			pedal.scale = Vector2.ONE * scale_factor
	_sync_pedals()
	for pedal: TouchScreenButton in [_brake, _accelerator]:
		pedal.self_modulate.a = prefs[&"pedal_opacity"] / 100.0
	var utility_y := centre.y - maxf(174.0, PEDAL_HIT_SIZE.y * scale_factor / 2.0 + 66.0)
	_siren_button.position = Vector2(25, utility_y)
	if _response_mode == RoadResponse.TOW_OFFER:
		_work_button.position = Vector2(size.x * 0.5 - _work_button.size.x - 6, 228)
		_metro_crane_button.position = Vector2(size.x * 0.5 + 6, 228)
	else:
		_work_button.position = Vector2(size.x - _work_button.size.x - 25, utility_y)
	_flight_attack.position = Vector2(25, utility_y)
	if _overlay_kind == "flight":
		_horn_button.position = _flight_attack.position - Vector2(0, _horn_button.size.y + 12.0)
	elif _responder_available:
		var top_panel := _duty_panel if _duty else _timing
		var top_clear := top_panel.position.y + top_panel.size.y * top_panel.scale.y + 8.0
		var stacked_y := utility_y - _horn_button.size.y - 12.0
		if stacked_y >= top_clear:
			_horn_button.position = Vector2(25, stacked_y)
		else:
			_horn_button.position = Vector2(_siren_button.position.x + _siren_button.size.x + 12.0, utility_y)
	else:
		_horn_button.position = Vector2(25, utility_y)
	var speed_top := size.y - 23.0 - 86.0 * _speed_group.scale.y
	_wreck_reset_button.position = Vector2((size.x - _wreck_reset_button.size.x) * 0.5, speed_top - _wreck_reset_button.size.y - 20.0)
	_layout_flight_action()

func _layout_flight_action() -> void:
	if _flight_action_at_pedal:
		var y := _accelerator.position.y + (PEDAL_TEXTURE_SIZE.y * _accelerator.scale.y - _flight_action.size.y) * 0.5
		_flight_action.position = Vector2(_work_button.position.x, y)
	else:
		_flight_action.position = _flight_attack.position

func set_opposite_bottom(opposite: bool) -> void:
	if _opposite_bottom == opposite:
		return
	_opposite_bottom = opposite
	_clear_flight_attack()
	_touch_contacts.clear()
	_selector_mouse_press = null
	rotation = PI if opposite else 0.0

func setup_open_area(streets: Array, shore: Array, bounds: Rect2, map: Destination) -> void:
	_map.ground_tint = [Color("577e72"), Color("946b4e"), Color("576e50"), Color("a57449"), Color("435562"), Color("647b59"), Color("648678")][map]
	_map.set_open_area(streets, shore, bounds)

func set_metro_navigation(state: Dictionary) -> void:
	_metro_navigation = state
	_refresh_metro_navigation()

func set_metro_crane(available: bool, stage: String) -> void:
	if _metro_crane_available == available and _metro_crane_stage == stage:
		return
	_metro_crane_available = available
	_metro_crane_stage = stage
	_refresh_metro_navigation()

func set_metro_service_status(status: Dictionary) -> void:
	if status == _metro_service_status:
		return
	var earned := int(status.get("fare_total", 0)) - int(_metro_service_status.get("fare_total", 0))
	_metro_service_status = status
	_refresh_metro_service_status()
	if earned > 0:
		_flash_metro_fare(earned)

func _flash_metro_fare(earned: int) -> void:
	_set_text(_metro_fare_pop, "+$%d" % earned)
	_metro_fare_pop.position.y = 2.0
	_metro_fare_pop.modulate.a = 1.0
	_metro_fare_pop_remaining = METRO_FARE_POP_SECONDS
	_metro_fare_pop.show()

func clear_metro_navigation() -> void:
	if not _metro_navigation.is_empty():
		_message_remaining = 0.0
		_set_text(_message, "")
		_message.hide()
		_pause_message.hide()
	_metro_navigation = {}
	_metro_crane_available = false
	_metro_crane_stage = ""
	_metro_service_status = {}
	_metro_fare_pop_remaining = 0.0
	_metro_fare_pop.hide()
	_refresh_metro_service_status()
	_refresh_metro_navigation()

func _metro_hud_active() -> bool:
	return (_metro_duty or (_free_drive and selected_free_drive_map == Destination.METRO_CITY)) and _overlay_kind == "hidden"

func _refresh_metro_service_status() -> void:
	var active := not _responding and _metro_hud_active() and not _metro_service_status.is_empty()
	_metro_status_panel.visible = active
	var status := _metro_service_status
	if not status.is_empty():
		_metro_service_badge_style.bg_color = status.color
		_set_text(_metro_service_badge, status.badge)
		_set_text(_metro_service_fare, "$%d" % status.fare_total)
		_set_text(_metro_service_occupancy, status.occupancy)
		_metro_service_occupancy.visible = not status.occupancy.is_empty()
		_metro_service_streak.visible = status.show_streak
		_set_text(_metro_service_streak, "×%d" % status.streak)
		_set_text(_metro_service_detail, status.detail, status.stop_names)
	_layout_metro_navigation()

func _layout_metro_toast() -> void:
	var top := 77.0
	for panel: Panel in [_metro_status_panel, _metro_nav_panel, _response_banner]:
		if panel.visible:
			top = maxf(top, panel.get_rect().end.y + 6.0)
	if _rules_signal.visible:
		_rules_signal.position = Vector2((size.x - _rules_signal.size.x) * 0.5, top)
		top += _rules_signal.size.y + 6.0
	_message.offset_top = top
	_message.offset_bottom = top + 41.0

func _refresh_metro_navigation() -> void:
	_response_banner.visible = _responding and _overlay_kind == "hidden"
	var recovering := not _metro_crane_stage.is_empty()
	var active := not _responding and _metro_hud_active() and not _metro_navigation.is_empty() and not recovering
	var repair_active: bool = active and _metro_navigation.repair_active
	_metro_gps_button.visible = active and not repair_active
	_metro_mode_button.visible = active and not _metro_navigation.mode_button_label.is_empty()
	_metro_repair_button.visible = active and (_metro_navigation.repair_available or repair_active)
	_metro_repair_button.position.y = 24.0 if repair_active else 108.0
	var handheld := OS.has_feature("mobile")
	var tow_offer := _response_mode == RoadResponse.TOW_OFFER
	_metro_crane_button.disabled = recovering and not tow_offer
	if tow_offer:
		_metro_crane_button.visible = _metro_hud_active()
		_set_text(_metro_crane_button, "TOW TO REPAIR" + ("" if handheld else "  /  K"))
	else:
		_metro_crane_button.visible = not _responding and _metro_hud_active() and (_metro_crane_available or recovering)
		_metro_crane_button.position.y = 24.0 if recovering else (66.0 if repair_active else 150.0)
		_set_text(_metro_crane_button, _metro_crane_stage if recovering else "CALL CRANE" + ("" if handheld else "  /  K"))
	var route_visible: bool = active and _metro_navigation.enabled and _metro_navigation.has_target
	_map.nav_path = _metro_navigation.polyline if route_visible else PackedVector2Array()
	_map.poi_markers.assign(_metro_navigation.poi_markers if route_visible else [])
	_map.queue_redraw()
	_metro_nav_panel.visible = route_visible and not _map.nav_path.is_empty()
	_layout_metro_toast()
	if _metro_navigation.is_empty():
		return
	var gps := "GPS ON" if _metro_navigation.enabled else "GPS OFF"
	_set_text(_metro_gps_button, gps + ("" if handheld else "  /  N"))
	_set_text(_metro_mode_button, _metro_navigation.mode_button_label + ("" if handheld else "  /  L"))
	var repair := "CANCEL GPS" if repair_active else "REPAIR GPS"
	_set_text(_metro_repair_button, repair + ("" if handheld else "  /  J"))
	_map.nav_color = _metro_navigation.color
	if _metro_navigation.has_target:
		var turn: String = _metro_navigation.next_turn
		_metro_turn_icon.texture = _metro_turn_icons[turn]
		_metro_turn_icon.self_modulate = _map.nav_color
		if _metro_duty and turn == "arrive" and _metro_navigation.turn_dist_m < 0.5:
			_metro_turn_text.text = AppLocale.t("ARRIVED")
		else:
			_metro_turn_text.text = "%s  %d m" % [AppLocale.t(METRO_TURNS[turn][0]), roundi(_metro_navigation.turn_dist_m)]
		var target: String = _metro_navigation.target_name
		var caption := "%s  ·  %d m" % [target, roundi(_metro_navigation.remaining_m)] if not _metro_service_status.is_empty() else target
		_set_text(_metro_target_label, caption, _metro_navigation.stop_names)

func set_vehicle_duty(area: String) -> void:
	_set_text(_vehicle_duty_label, area)
	_vehicle_duty_label.visible = not area.is_empty()
	_vehicle_caption.add_theme_font_size_override("font_size", 18 if _vehicle_duty_label.visible else 23)
	_vehicle_caption.position.y = _vehicle.position.y - 4.0 if _vehicle_duty_label.visible else _vehicle.position.y
	_vehicle_caption.size.y = 23.0 if _vehicle_duty_label.visible else 45.0
	_vehicle.accessibility_description = _vehicle_duty_label.text

func set_selection(vehicle: String, job: GDScript, taxi_style: String, explore: bool, aircraft: bool) -> void:
	_duty = false
	_metro_duty = false
	_free_drive = explore
	var scooter := job == RacingGame.ScooterPickup
	_pause_maps.visible = explore or scooter
	_pause_garage.custom_minimum_size.x = 196 if _pause_maps.visible else 402
	_pause_garage.size.x = _pause_garage.custom_minimum_size.x
	_garage_paint.visible = not scooter
	_garage_kit.visible = not scooter
	_pause_paint.visible = not scooter
	_pause_kit.visible = not scooter
	for button: Button in [_pause_restart, _pause_calibrate]:
		button.size.x = 402 if scooter else 196
	_timing.show()
	_duty_panel.hide()
	_set_text(_work_button, "")
	_set_text(_duty_clock, "ELAPSED  0:00.00")
	_map.has_stamp = false
	_set_text(_result_title, "FINISH")
	_set_text(_vehicle, vehicle)
	_vehicle.accessibility_name = _vehicle_caption.text + " " + _vehicle.text
	_set_text(_vehicle_flight_button, "" if scooter else vehicle.to_upper())
	set_vehicle_duty("METRO DUTY" if job != null else "")
	var crane := job == RacingGame.MetroMobileCraneDuty
	var rescue := crane or job == RacingGame.MetroPatrolDuty or job == RacingGame.MetroAmbulanceDuty
	_metro_duty_button.visible = job != null
	_set_text(_metro_duty_button, job.TITLE if job != null else "")
	_metro_duty_button.add_theme_font_size_override("font_size", 17 if crane else (20 if rescue else 24))
	_metro_duty_button.custom_minimum_size.x = 130 if crane else (226 if rescue else 402)
	_metro_duty_button.size.x = _metro_duty_button.custom_minimum_size.x
	_crane_tow_button.visible = crane
	_crash_rescue_button.visible = rescue
	_crash_rescue_button.add_theme_font_size_override("font_size", 17 if crane else 20)
	_crash_rescue_button.position.x = 307 if crane else 269
	_crash_rescue_button.custom_minimum_size.x = 130 if crane else 168
	_crash_rescue_button.size.x = _crash_rescue_button.custom_minimum_size.x
	_taxi_style_button.visible = not taxi_style.is_empty()
	_set_text(_taxi_style_button, taxi_style)
	_layout_start_title()
	var at_airfield := aircraft and selected_free_drive_map == Destination.PORT_ALDER
	_set_text(_map_detail, "Taxi the runway or follow the marked taxiway into town." if at_airfield else FREE_DRIVE_MAP_DETAILS[selected_free_drive_map])
	_set_text(_menu_best, "%.2f × %.2f KM" % [_map.course_bounds.size.x / 1000.0, _map.course_bounds.size.y / 1000.0])
	_time.add_theme_font_size_override("font_size", 36)
	set_free_drive_damage(0.0)
	for art: Control in _art.values():
		art.town = selected_free_drive_map == Destination.PORT_ALDER
		art.mesa = selected_free_drive_map == Destination.COPPER_BASIN
		art.pine = selected_free_drive_map == Destination.PINE_PASS
		art.room = selected_free_drive_map == Destination.SUNLIT_ROOM
		art.city = selected_free_drive_map == Destination.METRO_CITY
		art.zhushan = selected_free_drive_map == Destination.ZHUSHAN
		art.queue_redraw()
	_layout_readouts()
	_layout_pedals()
	_sync_responder_buttons()


func _add_destination_challenge(page: Control, destination: Destination, title: String) -> void:
	var explore := _destination_buttons[destination]
	explore.custom_minimum_size.x = 195
	explore.size.x = 195
	var challenge := _button(page, title, Rect2(240, explore.position.y, 197, explore.size.y), INK, CREAM, 23, func() -> void:
		selected_free_drive_map = destination
		destination_trial_requested.emit()
	)
	challenge.accessibility_description = "Pickup challenge at " + FREE_DRIVE_MAP_NAMES[destination]
	challenge.focus_neighbor_left = challenge.get_path_to(explore)
	explore.focus_neighbor_right = explore.get_path_to(challenge)


func set_destination_trial(title: String) -> void:
	set_duty_hud()
	_result_heading.text = title.to_upper()


func set_destination_progress(objective: String, detail: String, gates: String, best: float, target: Vector3, forward: Vector3) -> void:
	set_duty_progress(objective, detail, gates, "Best " + _record_time(best), "", target)
	_map.heading = Vector2(forward.x, forward.z).normalized()


func set_destination_result(elapsed: float, best: float, sectors: Array[float], failure: String, record: bool, gates: int, total: int) -> void:
	_result_time.text = format_time(elapsed)
	_set_text(_result_best, "NEW BEST   %s" % format_time(best) if record else "BEST   %s" % _record_time(best))
	for index in _result_splits.size():
		var split := format_time(sectors[index]) if index < sectors.size() else "—"
		_set_text(_result_splits[index], "SECTOR %d     %s" % [index + 1, split])
	_result_title.text = "FINISH" if failure.is_empty() else "TRY AGAIN"
	_result_penalty.text = failure
	if sectors.is_empty():
		for label in _result_splits:
			label.text = ""
		if failure.is_empty():
			_result_splits[0].text = "%d / %d GATES" % [gates, total]


func open_free_drive_maps() -> void:
	_map_picker_return = _overlay_kind
	_set_text(_map_picker_back, "BACK" if _map_picker_return == "pause" else "GARAGE")
	show_overlay("free_drive_select")

func close_free_drive_maps() -> void:
	show_overlay(_map_picker_return)

func _choose_free_drive_map(index: Destination) -> void:
	selected_free_drive_map = index
	if index in FLIGHT_MAPS:
		selected_flight_map = index
		_update_flight_map()
	free_drive_requested.emit()

func _choose_flight_map(map: Destination) -> void:
	selected_flight_map = map
	_update_flight_map()

func _update_flight_map() -> void:
	for index in FLIGHT_MAPS.size():
		var button := _flight_map_buttons[index]
		var selected := FLIGHT_MAPS[index] == selected_flight_map
		button.set_pressed_no_signal(selected)
		if selected:
			_vehicle_flight_button.focus_neighbor_top = _vehicle_flight_button.get_path_to(button)
	for page in ["flight_select", "flight_pause"]:
		var art := _art[page]
		art.town = selected_flight_map == Destination.PORT_ALDER
		art.room = selected_flight_map == Destination.SUNLIT_ROOM
		art.city = selected_flight_map == Destination.METRO_CITY
		art.zhushan = false
		art.mesa = false
		art.pine = false
		art.queue_redraw()

func set_free_drive_progress(district: String, distance_m: float, forward: Vector3) -> void:
	_set_text(_lap, district.to_upper())
	_time.text = "%.2f KM" % (distance_m / 1000.0)
	set_map_heading(forward)


func set_map_heading(forward: Vector3) -> void:
	_map.heading = Vector2(forward.x, forward.z).normalized()

func set_market_caption(active: bool) -> void:
	_market_caption.visible = active


func set_work_action(action: String) -> void:
	match _response_mode:
		RoadResponse.WAITING: action = ""
		RoadResponse.SKIPPABLE: action = "SKIP"
		RoadResponse.TOW_OFFER: action = "CONTINUE"
	var caption := action
	if not action.is_empty() and not OS.has_feature("mobile"):
		caption += "  /  F"
	if _work_button.get_meta("_l10n_en") == caption:
		return
	_set_text(_work_button, caption)
	_sync_responder_buttons()

func set_free_drive_damage(damage: float) -> void:
	_best.visible = damage > 0.0
	_timing.size.y = 123 if _best.visible else 100
	if damage >= 1.0:
		_set_text(_best, "ENGINE DISABLED")
	elif damage > 0.0:
		var percent := floori(damage * 100.0) if selected_free_drive_map == Destination.METRO_CITY else roundi(damage * 100.0)
		_set_text(_best, "DAMAGE   %d%%" % clampi(percent, 1, 99))

func set_wreck_reset_visible(available: bool) -> void:
	_wreck_reset_available = available
	_sync_wreck_reset()

func _sync_wreck_reset() -> void:
	_wreck_reset_button.visible = not _responding and _wreck_reset_available and _overlay_kind == "hidden"

func set_duty_hud(metro := false) -> void:
	_duty = true
	_metro_duty = metro
	set_clean_streak(0)
	_timing.hide()
	_duty_panel.show()
	_layout_pedals()


func set_duty_progress(objective: String, detail: String, work_label: String, quality_label: String, action_label: String, target: Vector3, has_target := true) -> void:
	_set_text(_duty_objective, objective)
	_set_text(_duty_detail, detail)
	_set_text(_duty_progress, "   /   ".join(PackedStringArray([work_label, quality_label])) if not work_label.is_empty() and not quality_label.is_empty() else work_label + quality_label)
	set_work_action(action_label)
	_map.has_stamp = has_target and not _metro_duty and not objective.is_empty()
	_map.stamp_position = Vector2(target.x, target.z)
	_map.queue_redraw()
	_sync_responder_buttons()

func set_clean_streak(streak: int) -> void:
	_set_text(_clean_streak, "CLEAN ×%d" % streak if streak > 0 else "")


func set_responder_controls(available: bool, siren_on: bool, volume: float, muted: bool) -> void:
	if _responder_available != available:
		_responder_available = available
		_pause_title.position.y = 185 if available else 196
		_pause_title.add_theme_font_size_override("font_size", 74 if available else 103)
		_pause_title.size.y = 82 if available else 110
		_layout()
	var state := "ON" if siren_on else "OFF"
	var shortcut := "" if OS.has_feature("mobile") else "  /  H"
	if muted or is_zero_approx(volume):
		shortcut = " · MUTED"
	_set_text(_siren_button, "SIREN " + state + shortcut)
	_set_text(_siren_volume_button, "SIREN VOLUME  %d%%" % roundi(volume * 100.0))
	_set_text(_siren_mute_button, "UNMUTE SIREN" if muted else "MUTE SIREN")
	_sync_responder_buttons()

func _sync_responder_buttons() -> void:
	var on_road := _overlay_kind == "hidden"
	_view_button.visible = _driving_enabled and not _responding
	_siren_button.visible = on_road and not _responding and _responder_available
	_work_button.visible = on_road and not _work_button.text.is_empty()
	_siren_volume_button.visible = _responder_available
	_siren_mute_button.visible = _responder_available

func update_state(speed_kph: float, elapsed: float, drift: float, car_position: Vector3) -> void:
	_speed.text = str(roundi(absf(speed_kph)))
	if _duty:
		_set_text(_duty_clock, "ELAPSED  " + format_time(elapsed))
	_drift.visible = drift > 0.18 and _overlay_kind == "hidden"
	_drift.modulate.a = clampf(drift, 0.55, 1.0)
	_map.car_position = Vector2(car_position.x, car_position.z)
	_map.queue_redraw()

func format_time(seconds: float) -> String:
	var hundredths := maxi(0, floori(seconds * 100.0))
	@warning_ignore("integer_division")
	return "%d:%02d.%02d" % [hundredths / 6000, (hundredths / 100) % 60, hundredths % 100]

func _record_time(seconds: float) -> String:
	return format_time(seconds) if seconds > 0.0 else "—"

func show_overlay(kind: String) -> void:
	assert(kind in ["hidden", "flight", "vr_flight", "inspect", "photo"] or _pages.has(kind))
	if _overlay_kind == "start" and kind in ["flight_select", "vr_select", "rail_select"]:
		standard_vehicle_requested.emit()
	var previous := _overlay_kind
	_overlay_kind = kind
	_clear_flight_attack()
	_touch_contacts.clear()
	_selector_mouse_press = null
	_overlay.visible = kind not in ["hidden", "flight", "vr_flight"]
	_slider_finger = -1
	_flight_deck.visible = kind == "flight"
	_vr_pause_button.visible = kind == "vr_flight"
	if _vr_display_choices != null:
		_vr_display_choices.visible = kind == "vr_select"
	_grid_controls.visible = kind == "start"
	_garage_version.visible = kind == "start"
	orbit.visible = kind in ["inspect", "photo"]
	_orbit_hud_toggle.visible = kind == "photo"
	_orbit_hud_toggle.text = "SHOW HUD"
	_orbit_tools.visible = orbit.visible
	if OS.is_debug_build():
		_paint_pack_entry.visible = kind == "inspect" and _paint_pack_available
		if previous == "inspect" and kind != "inspect" and _paint_pack_panel.visible:
			_paint_pack_panel.hide()
			paint_pack_preview_closed.emit()
	_orbit_entry.visible = kind == "start" or (kind == "pause" and not _responding and _free_drive and selected_free_drive_map in [Destination.PORT_ALDER, Destination.SUNLIT_ROOM, Destination.METRO_CITY, Destination.ZHUSHAN])
	_set_text(_orbit_entry, "PHOTO MODE" if kind == "pause" else "INSPECT")
	_garage_finish.visible = kind == "start"
	_garage_preferences.visible = kind == "start"
	_telemetry.visible = kind == "hidden" or (kind == "preferences" and _preference_groups[&"Comfort"].visible)
	_top_actions.visible = kind == "hidden"
	_metro_wallet_bar.visible = _metro_wallet != null and _metro_hud_active()
	_refresh_points_warning()
	if kind != "hidden":
		_rules_signal.hide()
		_camera_notice.hide()
	elif not _responding and not _camera_notices.is_empty():
		_camera_notice.show()
	_refresh_metro_service_status()
	_refresh_metro_navigation()
	for page: String in _pages:
		_pages[page].visible = page == kind
	match kind:
		"start":
			var focused := get_viewport().gui_get_focus_owner()
			if previous == "inspect":
				_orbit_entry.grab_focus()
			elif previous == "flight_select":
				_fly_button.grab_focus()
			elif previous in ["vr_select", "vr_pause", "vr_flight"]:
				_vr_button.grab_focus()
			elif previous == "rail_select":
				_railway_button.grab_focus()
			elif previous == "free_drive_select":
				_free_drive_button.grab_focus()
			elif not focused or not _pages["start"].is_ancestor_of(focused):
				_drive_button.grab_focus()
		"pause":
			if previous == "photo":
				_orbit_entry.grab_focus()
			elif previous == "metro_wallet":
				_metro_wallet_button.grab_focus()
			else:
				(_pause_maps if previous == "free_drive_select" else _resume_button).grab_focus()
		"metro_wallet":
			_metro_wallet_return = previous
			_show_receipts(0, 0)
			_metro_wallet_back.grab_focus()
		"metro_station":
			(_station_statement if previous == "metro_wallet" else _station_restart).grab_focus()
		"result":
			_retry_button.grab_focus()
		"inspect", "photo":
			_orbit_back.grab_focus()
		"preferences":
			_preference_apply.grab_focus()
		"rail_select":
			_refresh_rail_selection()
			(_rail_start_button if previous == "rail_stations" else _rail_train_button).grab_focus()
		"rail_stations":
			_refresh_rail_selection()
			_refresh_rail_station_picker()
			for index in rail_network.stations.size():
				if rail_network.stations[index].id == rail_start_id:
					_rail_station_buttons[index].grab_focus()
					break
		"free_drive_select":
			_destination_buttons[selected_free_drive_map].grab_focus()
		"flight_select":
			_update_flight_map()
			_vehicle_flight_button.grab_focus()
		"flight_pause":
			_flight_resume.grab_focus()
		"vr_select":
			set_vr_subject(vr_subject())
			_vr_launch.grab_focus()
		"vr_pause":
			var drive_caption := "DRIVE" if single_view else "VR DRIVE"
			_set_text(_vr_pause_mode, drive_caption if _vr_drive_tab.button_pressed else VR_MODE_CAPTIONS[vr_mode()])
			_vr_ipd.accessibility_name = AppLocale.t("IPD")
			_vr_resume.grab_focus()
		"flight":
			if previous == "start" or previous == "flight_select":
				_update_flight_map()
				_flight_hint.show()
				_message_remaining = 4.0
	if kind == "start" or kind == "result" or (kind == "hidden" and previous != "pause"):
		show_message("")
	if kind == "pause" and previous != "pause":
		_pause_message.hide()
	_drift.visible = false
	_layout()
	_sync_responder_buttons()
	_sync_wreck_reset()
	if is_vr_overlay() != (previous in VR_OVERLAYS):
		vr_scope_changed.emit(is_vr_overlay())

func close_orbit() -> void:
	show_overlay("pause" if _overlay_kind == "photo" else "start")

func _toggle_photo_hud() -> void:
	_telemetry.visible = not _telemetry.visible
	_set_text(_orbit_hud_toggle, "HIDE HUD" if _telemetry.visible else "SHOW HUD")

func _rail_picker(parent: Control, caption: String, node_name: String, y: float, cycle: Callable, activate := Callable()) -> Button:
	_label(parent, caption, Rect2(35, y, 100, 45), 22, INK, true)
	var previous := _button(parent, "‹", Rect2(138, y, 33, 45), TEAL, INK, 30, cycle.bind(-1))
	previous.name = node_name + "Previous"
	var value := _button(parent, "", Rect2(173, y, 229, 45), TEAL, INK, 24, activate if activate.is_valid() else cycle.bind(1))
	value.name = node_name
	value.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_left"):
			value.accept_event()
			cycle.call(-1)
		elif event.is_action_pressed("ui_right"):
			value.accept_event()
			cycle.call(1)
	)
	var following := _button(parent, "›", Rect2(404, y, 33, 45), TEAL, INK, 30, cycle.bind(1))
	following.name = node_name + "Next"
	return value

func _cycle_rail_train(step: int) -> void:
	selected_train_id = posmod(selected_train_id + step, RailStock.train_count())
	_refresh_rail_selection()

func _cycle_rail_route(step: int) -> void:
	var index := RAIL_SERVICES.find(rail_shuttle_id)
	rail_shuttle_id = RAIL_SERVICES[posmod(index + step, RAIL_SERVICES.size())]
	_refresh_rail_selection()

func _cycle_rail_start(step: int) -> void:
	var allowed: Array[String] = rail_network.shuttle_station_ids(rail_shuttle_id)
	var index := allowed.find(rail_start_id)
	rail_start_id = allowed[posmod(index + step, allowed.size())]
	_refresh_rail_selection()

func _quick_rail_start(underground: bool) -> void:
	var allowed: Array[String] = rail_network.shuttle_station_ids(rail_shuttle_id)
	for station_id in allowed:
		var station = rail_network.station_for_id(station_id)
		if (underground and station.kind == "metro_underground") or (not underground and station_id == "alder"):
			rail_start_id = station_id
			break
	_refresh_rail_selection()

func _reverse_rail_start() -> void:
	rail_start_reverse = not rail_start_reverse
	_refresh_rail_selection()

func _refresh_rail_selection() -> void:
	if rail_network == null:
		rail_network = RailNetwork.new()
	var allowed: Array[String] = rail_network.shuttle_station_ids(rail_shuttle_id)
	if rail_start_id not in allowed:
		rail_start_id = allowed[0]
	var spec: Dictionary = RailStock.train_spec(selected_train_id)
	_set_text(_rail_train_button, String(spec.name).to_upper())
	_rail_train_button.add_theme_font_size_override("font_size", 20 if String(spec.name).length() > 18 else 24)
	_set_text(_rail_train_detail, spec.subtitle)
	_rail_train_button.accessibility_description = AppLocale.t(spec.subtitle)
	_set_text(_rail_route_button, "FREE RUN" if rail_shuttle_id.is_empty() else String(rail_network.SHUTTLES[rail_shuttle_id].name).to_upper())
	_rail_route_button.add_theme_font_size_override("font_size", 20 if not rail_shuttle_id.is_empty() else 24)
	var station = rail_network.station_for_id(rail_start_id)
	_set_text(_rail_start_button, String(station.label).to_upper())
	_set_text(_rail_region, "UNDERGROUND" if station.kind == "metro_underground" else "SURFACE")
	_set_text(_rail_direction_button, "REVERSE DIRECTION" if rail_start_reverse else "FORWARD DIRECTION")
	_rail_entry_button.disabled = "alder" not in allowed
	var has_underground := false
	for station_id in allowed:
		if rail_network.station_for_id(station_id).kind == "metro_underground":
			has_underground = true
			break
	_rail_underground_button.disabled = not has_underground

func _refresh_rail_station_picker() -> void:
	if _rail_station_buttons.is_empty():
		var surface_index := 0
		var underground_index := 0
		for station in rail_network.stations:
			var underground: bool = station.kind == "metro_underground"
			var index := underground_index if underground else surface_index
			var top := 550.0 if underground else 275.0
			var rect := Rect2(35 + (index % 2) * 206, top + floori(float(index) / 2.0) * 39, 196, 36)
			var choice := _button(_pages["rail_stations"], String(station.label).to_upper(), rect, TEAL if underground else Color("dfd3b5"), INK, 21, _choose_rail_station.bind(station.id))
			choice.name = "Station_" + station.id
			choice.add_theme_color_override("font_disabled_color", Color("7e8176"))
			choice.add_theme_stylebox_override("disabled", _style(Color("e7ddc8")))
			_rail_station_buttons.append(choice)
			if underground:
				underground_index += 1
			else:
				surface_index += 1
	var allowed: Array[String] = rail_network.shuttle_station_ids(rail_shuttle_id)
	var enabled: Array[Button] = []
	for index in _rail_station_buttons.size():
		var choice := _rail_station_buttons[index]
		choice.disabled = rail_network.stations[index].id not in allowed
		if not choice.disabled:
			enabled.append(choice)
	for index in enabled.size():
		var choice := enabled[index]
		var above := enabled[index - 2] if index >= 2 else _rail_station_back
		var below := enabled[index + 2] if index + 2 < enabled.size() else _rail_station_back
		choice.focus_neighbor_top = choice.get_path_to(above)
		choice.focus_neighbor_bottom = choice.get_path_to(below)
	_rail_station_back.focus_neighbor_top = _rail_station_back.get_path_to(enabled.back())
	_rail_station_back.focus_neighbor_bottom = _rail_station_back.get_path_to(enabled.front())

func _choose_rail_station(station_id: String) -> void:
	rail_start_id = station_id
	show_overlay("rail_select")

func is_choosing_railway() -> bool:
	return _overlay_kind in ["rail_select", "rail_stations"]

func close_railway_selection() -> void:
	show_overlay("rail_select" if _overlay_kind == "rail_stations" else "start")

func is_choosing_flight() -> bool:
	return _overlay_kind in ["flight_select", "vr_select"]

func is_choosing_free_drive_map() -> bool:
	return _overlay_kind == "free_drive_select"

func set_flight_subject(subject: String) -> void:
	_set_text(_flight_subject, subject.to_upper())

func set_flight_readout(speed_or_altitude: float, driving: bool, status: String, damage: float, horn_available: bool) -> void:
	_flight_horn_available = horn_available
	_sync_horn()
	if _driving_enabled != driving:
		set_driving_enabled(driving)
	_set_text(_flight_readout, "%d KM/H" % roundi(absf(speed_or_altitude)) if driving else "ALT   %d M" % maxi(0, roundi(speed_or_altitude)))
	_set_text(_flight_status, status)
	_flight_status.visible = not status.is_empty()
	var percent := 100 if damage >= 1.0 else clampi(roundi(damage * 100.0), 1, 99)
	_set_text(_flight_damage, "DAMAGE   %d%%" % percent)
	_flight_damage.visible = damage > 0.0
	if driving or not status.is_empty():
		_flight_hint.hide()

func set_flight_action(caption: String, enabled: bool, at_pedal: bool) -> void:
	var visible := not caption.is_empty()
	var raw := "%s  /  F" % caption if visible and not OS.has_feature("mobile") else caption
	var text := AppLocale.t(raw)
	if not _flight_action.disabled and (not enabled or _flight_action.text != text):
		for finger: int in _touch_contacts.keys():
			if _touch_contacts[finger] == _flight_action:
				_touch_contacts.erase(finger)
	_flight_action.disabled = not enabled
	_flight_action.visible = visible
	_set_text(_flight_action, raw)
	if _flight_action_at_pedal != at_pedal:
		_flight_action_at_pedal = at_pedal
		_layout_flight_action()

func set_flight_attack(caption: String) -> void:
	var raw := caption + ("  /  G" if not caption.is_empty() and not OS.has_feature("mobile") else "")
	var text := AppLocale.t(raw)
	if _flight_attack.text == text:
		return
	_clear_flight_attack()
	_flight_attack.visible = not caption.is_empty()
	_set_text(_flight_attack, raw)

func _set_attack_held(held: bool) -> void:
	if _attack_held == held:
		return
	_attack_held = held
	_flight_attack.set_pressed_no_signal(held)
	flight_attack_changed.emit(held)

func _clear_flight_attack() -> void:
	_attack_mouse_held = false
	for finger: int in _touch_contacts.keys():
		if _touch_contacts[finger] == _flight_attack:
			_touch_contacts.erase(finger)
	_set_attack_held(false)

func set_finish(paint_name: String, fitted: bool) -> void:
	_set_text(_garage_paint, "PAINT  /  " + paint_name)
	var kit := "BODY KIT  /  FITTED" if fitted else "BODY KIT  /  STOCK"
	_set_text(_garage_kit, kit)
	_set_text(_pause_kit, kit)

func set_view_label(caption: String) -> void:
	_set_text(_view_button, caption)

func show_crash_result(receipt: Dictionary, patrol_fine: int, patrol_waived := 0) -> void:
	var fee: int = -receipt.amount
	var result := AppLocale.t("%d involved · %d at fault · $%d fee") % [receipt.involved, receipt.responsible, fee]
	if patrol_fine > 0:
		var total := fee + patrol_fine
		result += "\n" + AppLocale.t("Red light $%d · Total $%d") % [patrol_fine, total]
		_set_text(_metro_delta, _receipt_amount(-total))
	var waived: int = receipt.waived + patrol_waived
	if waived > 0:
		result += " · " + AppLocale.t("Waived  $%d") % waived
	show_message(result, 4.0)


func show_message(message: String, seconds: float = 2.0, sector_split := false, stop_names := false) -> void:
	var target := _pause_message if _overlay_kind == "pause" else _message
	if target == _message:
		_message.scale = Vector2.ONE * (1.25 if sector_split and _preferences.values[&"hud_size"] == 1 else 1.0)
	_set_text(target, message, stop_names)
	_message_remaining = seconds
	target.visible = not message.is_empty()

func set_forward_gears(count: int) -> void:
	_gesture.forward_gears = count
	if OS.has_feature("mobile"):
		_set_text(_grid_controls, "TILT TO STEER   ·   SLIDE GO UP FOR SPEED, DOWN TO REVERSE")
	elif count == 5:
		_set_text(_grid_controls, "A/D  STEER    W/2/3/4/5  DRIVE    S  REVERSE    SPACE  BRAKE")
	else:
		_set_text(_grid_controls, "A/D  STEER    W/2/3  DRIVE    S  REVERSE    SPACE  BRAKE")

func set_driving_enabled(enabled: bool) -> void:
	_driving_enabled = enabled
	_sync_pedals()
	_sync_responder_buttons()

func _pedals_enabled() -> bool:
	return not _responding and _driving_enabled and (_overlay_kind == "hidden" or _overlay_kind == "flight")

func _sync_pedals() -> void:
	var enabled := _pedals_enabled()
	var preview := _overlay_kind == "preferences" and _preference_groups[&"Controls"].visible
	if not enabled:
		_gesture.clear()
		_update_accelerator_caption()
	var brake_action := "brake" if enabled else ""
	if _brake.action != brake_action:
		_brake.hide()
		_brake.action = brake_action
	for pedal: TouchScreenButton in [_brake, _accelerator]:
		pedal.get_node("HitRegion").visible = preview
		pedal.visible = enabled or preview
	_brake.process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
	_accelerator.process_mode = Node.PROCESS_MODE_DISABLED
	_sync_horn()

func _sync_horn() -> void:
	_horn_button.visible = (_overlay_kind == "hidden" and not _responding and _driving_enabled) or (_overlay_kind == "flight" and _flight_horn_available)

func can_honk() -> bool:
	return _horn_button.is_visible_in_tree()

func _consume_slider_touch(event: InputEvent) -> bool:
	if event.device == InputEvent.DEVICE_ID_EMULATION or not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return false
	var slider := _vr_ipd
	if not slider.is_visible_in_tree():
		return false
	var point: Vector2 = slider.get_global_transform_with_canvas().affine_inverse() * event.position
	if event is InputEventScreenTouch and event.pressed and _slider_finger < 0 and Rect2(Vector2.ZERO, slider.size).has_point(point):
		_slider_finger = event.index
		slider.grab_focus()
	if _slider_finger != event.index:
		return false
	if event is InputEventScreenTouch and not event.pressed:
		_slider_finger = -1
	var fraction := clampf(point.x / slider.size.x, 0.0, 1.0)
	if not (event is InputEventScreenTouch and event.canceled):
		slider.ratio = fraction
	return true

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _consume_slider_touch(event):
		get_viewport().set_input_as_handled()
		return
	if orbit.visible and event is InputEventKey and event.is_action("brake"):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		var local: Vector2 = _flight_attack.get_global_transform_with_canvas().affine_inverse() * event.position
		if event.pressed and _flight_attack.is_visible_in_tree() and Rect2(Vector2.ZERO, _flight_attack.size).has_point(local):
			_attack_mouse_held = true
			_set_attack_held(true)
			get_viewport().set_input_as_handled()
			return
		if not event.pressed and _attack_mouse_held:
			_attack_mouse_held = false
			_set_attack_held(_touch_contacts.values().has(_flight_attack))
			get_viewport().set_input_as_handled()
			return
	if _pedals_enabled():
		var hit := Rect2((PEDAL_TEXTURE_SIZE - PEDAL_HIT_SIZE) * 0.5, PEDAL_HIT_SIZE)
		if _gesture.handle(event, _accelerator.get_global_transform_with_canvas(), hit, PEDAL_TEXTURE_SIZE.y):
			_update_accelerator_caption()
			get_viewport().set_input_as_handled()
			return
	if event is not InputEventScreenTouch or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if not event.pressed:
		if not _touch_contacts.has(event.index):
			return
		var captured := _touch_contacts[event.index]
		_touch_contacts.erase(event.index)
		get_viewport().set_input_as_handled()
		if captured == _flight_attack:
			_set_attack_held(_attack_mouse_held or _touch_contacts.values().has(_flight_attack))
			return
		var local: Vector2 = captured.get_global_transform_with_canvas().affine_inverse() * event.position
		if not event.canceled and captured.is_visible_in_tree() and not captured.disabled and Rect2(Vector2.ZERO, captured.size).has_point(local):
			_touch_actions[captured].call(local)
		return
	for button: Button in _touch_actions:
		if not button.is_visible_in_tree() or button.disabled:
			continue
		var local: Vector2 = button.get_global_transform_with_canvas().affine_inverse() * event.position
		if Rect2(Vector2.ZERO, button.size).has_point(local):
			_touch_contacts[event.index] = button
			if button == _flight_attack:
				_set_attack_held(true)
			if button.focus_mode != Control.FOCUS_NONE:
				button.grab_focus()
			get_viewport().set_input_as_handled()
			return

func _update_accelerator_caption() -> void:
	_set_text(_accelerator_caption, _gesture.caption())
	_accelerator_caption.modulate = Color.WHITE if _gesture.action.is_empty() else GOLD

func _notification(what: int) -> void:
	var paused := what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]
	if is_node_ready() and (paused or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree())):
		_clear_flight_attack()
		_gesture.clear()
		_update_accelerator_caption()
		if _brake.is_pressed():
			_brake.hide()
			_sync_pedals()
		_touch_contacts.clear()
		if _overlay_kind == "vr_pause":
			_slider_finger = -1

func _exit_tree() -> void:
	_clear_flight_attack()
	_gesture.clear()

func _process(delta: float) -> void:
	if _metro_points_warning.visible:
		_refresh_points_warning()
	if _camera_notice.visible:
		_camera_remaining = maxf(0.0, _camera_remaining - delta)
		var elapsed: float = _camera_notices[0].duration - _camera_remaining
		if elapsed >= 0.1:
			_camera_flash.hide()
		if is_zero_approx(_camera_remaining):
			_finish_camera_notice()
		else:
			var progress := smoothstep(0.0, 0.26, elapsed)
			_camera_notice.position.x = size.x - 439.0 + 20.0 * (1.0 - progress)
			_camera_notice.modulate.a = smoothstep(0.0, 0.22, _camera_remaining)
	if _metro_wallet_bar.visible and _metro_delta_remaining > 0:
		_metro_delta_remaining = maxf(0.0, _metro_delta_remaining - delta)
		_metro_delta.visible = _metro_delta_remaining > 0
	if _metro_status_panel.visible and _metro_fare_pop_remaining > 0.0:
		_metro_fare_pop_remaining = maxf(0.0, _metro_fare_pop_remaining - delta)
		var progress := 1.0 - _metro_fare_pop_remaining / METRO_FARE_POP_SECONDS
		_metro_fare_pop.position.y = lerpf(2.0, -3.0, progress)
		_metro_fare_pop.modulate.a = 1.0 - smoothstep(0.28, 1.0, progress)
		_metro_fare_pop.visible = _metro_fare_pop_remaining > 0.0
	if _message_remaining > 0.0:
		_message_remaining -= delta
		if _message_remaining <= 0.0:
			_message.hide()
			_pause_message.hide()
			_flight_hint.hide()
