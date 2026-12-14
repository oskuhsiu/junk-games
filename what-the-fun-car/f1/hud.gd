extends Control

signal pit_requested

const Controls = preload("res://f1/input.gd")
const Car = preload("res://f1/car.gd")
const PitStop = preload("res://f1/pit_stop.gd")
const Pit = preload("res://f1/pit_lane.gd")
const GOLD := Color("ffcf53")
const INK := Color("0b1827")
const MINT := Color("35e6c4")
const PAPER := Color("fff6e4")
const RED := Color("ff6846")

var controls: Controls
var pit_button: Button
var follow_road := false
var _editing := false
var _value_labels: Dictionary[StringName, Label] = {}
var _pedals := {
	"gas": DrivingHud.pedal_texture(true, false),
	"brake": DrivingHud.pedal_texture(false, false)
}
var telemetry: Label
var battery: Label
var _energy: Car.Energy
var _stop: PitStop
var _automatic_pit := false
var _handover_until := 0.0
var _wheel := 0
var sector: Label
var position_readout: Label
var actions: HBoxContainer
var modal: ColorRect
var menu: VBoxContainer
var heading: Label
var _buttons: Array[Button] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	telemetry = _label(self, 37)
	telemetry.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	telemetry.offset_left = -214
	telemetry.offset_right = 214
	telemetry.offset_top = -80
	telemetry.offset_bottom = -24
	battery = _label(self, 21)
	battery.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	battery.offset_left = -154
	battery.offset_right = 154
	battery.offset_top = -116
	battery.offset_bottom = -82
	sector = _label(self, 22)
	sector.position = Vector2(22, 14)
	sector.size = Vector2(370, 80)
	position_readout = _label(self, 22)
	position_readout.position = Vector2(22, 103)
	position_readout.size = Vector2(370, 45)
	actions = HBoxContainer.new()
	add_child(actions)
	actions.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	actions.grow_horizontal = GROW_DIRECTION_BEGIN
	actions.offset_right = -22
	actions.offset_top = 18
	actions.add_theme_constant_override("separation", 8)
	modal = ColorRect.new()
	add_child(modal)
	modal.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	modal.color = Color(INK, 0.86)
	modal.hide()
	menu = VBoxContainer.new()
	modal.add_child(menu)
	menu.set_anchors_and_offsets_preset(PRESET_CENTER)
	menu.grow_horizontal = GROW_DIRECTION_BOTH
	menu.grow_vertical = GROW_DIRECTION_BOTH
	menu.add_theme_constant_override("separation", 10)
	heading = _label(menu, 38)
	pit_button = button(self, "", pit_requested.emit)
	pit_button.add_theme_font_size_override("font_size", 20)
	modal.move_to_front()
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var config := controls.layout
	var factor := config.pedal_size / 100.0
	var center := DrivingHud.pedal_center(size, config.pedal_size, config.pedal_height)
	var inset := size.y * config.inset / 100.0
	center.x += inset
	var hit := DrivingHud.PEDAL_HIT_SIZE * factor
	var inner := center.x + hit.x * 0.5 + 10
	var width := minf(clampf(134 * factor, 120, 150), size.x * 0.5 - inner - 209)
	var top := center.y - (110 if battery.visible else 71)
	for group in [["brake", "down", "wing"], ["gas", "up", "boost"]]:
		var left: bool = group[0] == "brake"
		var pedal := center if left else Vector2(size.x - center.x, center.y)
		var x := inner if left else size.x - inner - width
		controls.areas[group[0]] = Rect2(pedal - hit * 0.5, hit)
		controls.areas[group[1]] = Rect2(x, top, width, 62)
		if battery.visible:
			controls.areas[group[2]] = Rect2(x, top + 72, width, 76)
		else:
			controls.areas.erase(group[2])
	controls.areas.reverse = Rect2(inner, top + (158 if battery.visible else 72), width, 62)
	pit_button.size = Vector2(364, 54)
	pit_button.position = Vector2(size.x - 378 - inset, center.y - maxf(110.0, hit.y / 2) - 66)
	queue_redraw()


func _draw_pedal(action: String, area: Rect2) -> void:
	var factor := controls.layout.pedal_size / 100.0
	var texture_size := DrivingHud.PEDAL_TEXTURE_SIZE * factor
	var face := Rect2(area.get_center() - texture_size * 0.5, texture_size)
	var alpha := controls.layout.pedal_opacity / 100.0
	var amount := controls.throttle if action == "gas" else controls.brake
	draw_texture_rect(_pedals[action], face, false, Color(1, 1, 1, alpha))
	var text := AppLocale.t("GO" if action == "gas" else "BRAKE")
	draw_string(AppLocale.title_font(), face.position + Vector2(0, 76 * factor), text,
		HORIZONTAL_ALIGNMENT_CENTER, texture_size.x, roundi(24 * factor), DrivingHud.CREAM)
	if amount > 0:
		var x := face.end.x + 7 if action == "brake" else face.position.x - 15
		draw_rect(Rect2(x, face.position.y, 8, texture_size.y), INK)
		draw_rect(Rect2(x, face.end.y - amount * texture_size.y, 8, amount * texture_size.y), MINT if action == "gas" else RED)
	if _editing:
		draw_rect(area, DrivingHud.TEAL, false, 2)


func _draw() -> void:
	var captions := {"up": "+", "down": "−", "reverse": "R",
		"boost": local("BOOST", "電能加速"), "wing": local("WING", "直線翼")}
	for action in controls.areas:
		var area: Rect2 = controls.areas[action]
		if action in ["gas", "brake"]:
			_draw_pedal(action, area)
			continue
		if action in ["wing", "boost"]:
			var boost: bool = action == "boost"
			var ready := _energy.boost_ready if boost else _energy.wing_ready
			var active := _energy.deploying if boost else _energy.wing_open
			var held: bool = controls.boost_held if boost else controls.wing_held
			var hint := local("HOLD", "按住")
			if not OS.has_feature("mobile"):
				hint += " B" if boost else " F"
			var color := MINT if ready and not _automatic_pit else PAPER
			if active:
				color = INK
				hint = local("ACTIVE", "啟用中")
			elif held:
				color = GOLD
				hint = local("NOT READY", "暫不可用")
			draw_rect(area, MINT if active else Color(INK, 0.88))
			if color != PAPER:
				draw_rect(area, color if not active else MINT, false, 3)
			draw_string(AppLocale.title_font(), area.position + Vector2(0, 34), captions[action], HORIZONTAL_ALIGNMENT_CENTER, area.size.x, mini(25, floori(area.size.x / 4.5)), color)
			draw_string(AppLocale.body_font(), area.position + Vector2(0, 62), hint, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, 19, color)
			continue
		draw_rect(area, Color(INK, 0.76))
		draw_string(AppLocale.title_font(), area.position + Vector2(0, area.size.y * 0.5 + 10), captions[action], HORIZONTAL_ALIGNMENT_CENTER, area.size.x, 30, PAPER)


func _label(holder: Node, font_size: int) -> Label:
	var label := Label.new()
	holder.add_child(label)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", AppLocale.title_font() if font_size > 24 else AppLocale.body_font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", PAPER)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(INK, 0.87)
	label.add_theme_stylebox_override("normal", bg)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label


func button(holder: Control, text: String, callback: Callable, primary := false) -> Button:
	var control := Button.new()
	holder.add_child(control)
	control.text = text
	control.custom_minimum_size = Vector2(372, 58) if holder == menu else Vector2(100, 52)
	control.add_theme_font_override("font", AppLocale.title_font())
	control.add_theme_font_size_override("font_size", 26 if holder == menu else 22)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = (MINT if primary else PAPER) if state == "normal" else Color("ffcf53")
		style.set_corner_radius_all(5)
		control.add_theme_stylebox_override(state, style)
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
		control.add_theme_color_override(state, INK)
	control.pressed.connect(callback)
	if holder != menu:
		control.focus_mode = FOCUS_NONE
	_buttons.append(control)
	return control


func touch(event: InputEventScreenTouch) -> bool:
	if not event.pressed or event.canceled or event.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	for control in _buttons:
		if control.is_visible_in_tree() and (not modal.visible or modal.is_ancestor_of(control)) and control.get_global_rect().has_point(event.position):
			get_viewport().set_input_as_handled()
			control.pressed.emit()
			return true
	return false


func panel(title: String) -> void:
	for item in _buttons.duplicate():
		if menu.is_ancestor_of(item):
			_buttons.erase(item)
	for child in menu.get_children():
		if child != heading:
			menu.remove_child(child)
			child.queue_free()
	heading.visible = not title.is_empty()
	heading.text = title
	modal.show()


func update_pit(button: Button, stop: PitStop, car: Car, elapsed: float) -> void:
	if _stop != stop:
		_stop = stop
		_wheel = 0
		_automatic_pit = false
		_handover_until = 0.0
	if _automatic_pit and not stop.active:
		_handover_until = elapsed + 2.5
	_automatic_pit = stop.active
	var worst := 0
	for index in car.wheels.size():
		if car.wheels[index].tyre.wear > car.wheels[worst].tyre.wear:
			worst = index
	if car.wheels[worst].tyre.wear > car.wheels[_wheel].tyre.wear + 0.005:
		_wheel = worst
	var tyre := car.wheels[_wheel].tyre
	var corner: String = local(["FL", "FR", "RL", "RR"][_wheel], ["左前", "右前", "左後", "右後"][_wheel])
	var status := local("PIT", "進站")
	button.modulate = Color.WHITE
	if stop.active:
		var remaining := Pit.EXIT - Pit.offset(car.distance, car.track.track_length)
		if stop.servicing:
			status = local("TYRES", "換胎中") + " %.1f s" % (ceilf(stop.waiting * 10) / 10)
		elif not stop.serviced:
			status = local("AUTO ENTRY", "自動進站")
		elif remaining > 70:
			status = local("AUTO EXIT", "自動出站")
		else:
			status = local("TAKE OVER IN %d m", "再 %d m 接手") % ceili(remaining)
			button.modulate = GOLD
	elif not stop.compound.is_empty():
		var names := {"soft": local("SOFT", "軟胎"), "medium": local("MEDIUM", "中胎"), "hard": local("HARD", "硬胎")}
		status = local("NEXT", "已預約") + " " + names[stop.compound]
	elif elapsed < _handover_until:
		status = local("YOU DRIVE", "已交還操控")
		button.modulate = MINT
	button.text = "%s    /    %s %s  %d°C  %d%%" % [status, corner, tyre.compound[0].to_upper(),
		roundi(tyre.temperature), roundi(tyre.wear * 100)]


func update_car(car: Car, automatic: bool) -> void:
	telemetry.text = "%s   %s      %03d KM/H   %05d" % ["A" if automatic else "M", "R" if car.gear < 0 else str(car.gear), roundi(absf(car.speed) * 3.6), roundi(car.rpm)]
	if battery.visible != car.energy.enabled:
		battery.visible = car.energy.enabled
		_layout()
	if battery.visible:
		_energy = car.energy
		var mode := "ERS"
		if _energy.deploying:
			mode = local("BOOST", "加速")
		elif _energy.charge == 1.0:
			mode = local("FULL", "滿電")
		elif _energy.recovering:
			mode = local("CHARGING", "回充中")
		var wing := local("LOW DRAG", "直線翼") if _energy.wing_open else local("CORNER", "彎道翼")
		battery.text = "%s %d%%    %s" % [mode, roundi(_energy.charge * 100.0), wing]
		battery.modulate = MINT if _energy.deploying or _energy.recovering else Color.WHITE
	sector.visible = not sector.text.is_empty()
	position_readout.visible = not position_readout.text.is_empty()
	queue_redraw()


static func local(en: String, zh: String) -> String:
	return zh if AppLocale.is_zh() else en


func edit_layout(preferences: DrivingPreferences, close: Callable) -> void:
	_editing = true
	follow_road = false
	panel("")
	modal.color = Color.TRANSPARENT
	var card := PanelContainer.new()
	menu.add_child(card)
	var paper := StyleBoxFlat.new()
	paper.bg_color = DrivingHud.CREAM
	paper.set_corner_radius_all(8)
	paper.set_content_margin_all(14)
	card.add_theme_stylebox_override("panel", paper)
	var rows := VBoxContainer.new()
	card.add_child(rows)
	rows.add_theme_constant_override("separation", 10)
	_editor_label(rows, local("F1 CONTROLS", "F1 操控"), 38)
	for key in Controls.FIELDS:
		var row := HBoxContainer.new()
		rows.add_child(row)
		var caption := local("Inset", "向內距離") if key == &"inset" else AppLocale.t(DrivingHud.PREFERENCE_TABS.Controls[key][0])
		var label := _editor_label(row, caption, 20)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		_editor_button(row, "−", _adjust.bind(key, -1), 51, DrivingHud.TEAL)
		_value_labels[key] = _editor_label(row, "", 21)
		_value_labels[key].custom_minimum_size.x = 62
		_editor_button(row, "+", _adjust.bind(key, 1), 51, DrivingHud.TEAL)
	var footer := HBoxContainer.new()
	rows.add_child(footer)
	_editor_button(footer, AppLocale.t("CANCEL"), close.bind(false), 110, DrivingHud.INK)
	_editor_button(footer, AppLocale.t("DEFAULTS"), _restore.bind(preferences), 120, DrivingHud.TEAL)
	_editor_button(footer, AppLocale.t("APPLY"), close.bind(true), 110, DrivingHud.CORAL).grab_focus()
	_refresh_editor()


func _editor_label(parent: Control, caption: String, font_size: int) -> Label:
	var label := _label(parent, font_size)
	label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	label.add_theme_color_override("font_color", DrivingHud.INK)
	label.text = caption
	return label


func _editor_button(parent: Control, text: String, action: Callable, width: int, color: Color) -> Button:
	var item := button(parent, text, action)
	item.custom_minimum_size = Vector2(width, 56)
	item.focus_mode = FOCUS_ALL
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(5)
	item.add_theme_stylebox_override("normal", style)
	if color != DrivingHud.TEAL:
		item.add_theme_color_override("font_color", DrivingHud.CREAM)
	return item


func _adjust(key: StringName, step: int) -> void:
	var field: Dictionary = Controls.FIELDS[key]
	controls.layout[key] = clampi(controls.layout[key] + step * field.step, field.min, field.max)
	follow_road = false
	_refresh_editor()


func _restore(preferences: DrivingPreferences) -> void:
	controls.load_layout(ConfigFile.new(), preferences)
	follow_road = true
	_refresh_editor()


func _refresh_editor() -> void:
	for key in _value_labels:
		_value_labels[key].text = "%d%%" % controls.layout[key]
	_layout()


func end_layout() -> void:
	_editing = false
	_value_labels.clear()
	modal.color = Color(INK, 0.86)
	_layout()
