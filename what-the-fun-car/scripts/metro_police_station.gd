extends StaticBody3D

const Layout = preload("res://scripts/metro_city_layout.gd")
const Emergency = preload("res://assets/cars/emergency_bodywork.gd")
const STONE := Color("e4e2d5")
const ROYAL := Color("215992")
const GOLD := Color("ffca59")
const ENTRY := Vector3(0.35, 0, -11.35)

var _sign := Label3D.new()
var _panels: Array[Transform3D] = []
var _colors := PackedColorArray()
var _site: Dictionary

static var _shared_box: BoxMesh
static var _shared_finish: StandardMaterial3D


static func station_pose() -> Transform3D:
	return Layout.Facilities.by_id("metro_police").bay_pose


func _init(site: Dictionary = {}) -> void:
	_site = site


func _ready() -> void:
	var wall_color := STONE
	var roof_color := Emergency.NAVY
	if _site.is_empty():
		name = "MetroPoliceStation"
		transform = station_pose()
	else:
		name = "PoliceSubstation"
		transform = _site.pose.inverse() * _site.bay_pose
		wall_color = _site.facade
		roof_color = _site.roof
	collision_layer |= Layout.WRECK_OBSTACLE_MASK
	set_meta(&"impact_sound_cue", &"wall_hit")
	_build_lobby()
	_build_wings(wall_color, roof_color)
	_build_forecourt()
	if _shared_box == null:
		_shared_box = BoxMesh.new()
	if _shared_finish == null:
		_shared_finish = StandardMaterial3D.new()
		_shared_finish.vertex_color_use_as_albedo = true
		_shared_finish.vertex_color_is_srgb = true
	var masonry := MultiMesh.new()
	masonry.transform_format = MultiMesh.TRANSFORM_3D
	masonry.use_colors = true
	masonry.mesh = _shared_box
	masonry.instance_count = _panels.size()
	masonry.custom_aabb = AABB(Vector3(-19.0, -0.5, -29.0), Vector3(38.0, 17.5, 42.0))
	for index in _panels.size():
		masonry.set_instance_transform(index, _panels[index])
		masonry.set_instance_color(index, _colors[index])
	_panels.clear()
	_colors.clear()
	var facade := MultiMeshInstance3D.new()
	facade.name = "Facade"
	facade.multimesh = masonry
	facade.material_override = _shared_finish
	if not _site.is_empty():
		facade.visibility_range_end = 650.0
		facade.visibility_range_end_margin = 25.0
	add_child(facade)
	_sign.name = "StationSign"
	_sign.position = Vector3(0, 5.1, -11.32)
	_sign.font = AppLocale.title_font()
	_sign.font_size = 80
	_sign.modulate = GOLD
	_sign.outline_size = 0
	_sign.visibility_range_end = 200.0
	_sign.visibility_range_end_margin = 15.0
	add_child(_sign)
	_localize_sign()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_localize_sign()


func _localize_sign() -> void:
	_sign.text = AppLocale.t("METRO POLICE STATION")
	var size := _sign.font.get_string_size(_sign.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _sign.font_size)
	_sign.pixel_size = minf(11.8 / size.x, 1.85 / size.y)


func _build_lobby() -> void:
	_solid(Vector3(0, 6.7, -19.6), Vector3(13.6, 13.4, 15.2), Emergency.NAVY)
	_panel(Vector3(0, 1.9, -11.94), Vector3(11.8, 3.8, 0.14), Emergency.GLASS)
	_solid(Vector3(0, 3.74, -10.7), Vector3(13.9, 0.4, 3.6), ROYAL)
	_panel(Vector3(0, 3.62, -8.86), Vector3(13.9, 0.09, 0.1), GOLD)
	_panel(Vector3(0, 5.12, -11.72), Vector3(13.6, 2.38, 0.6), Emergency.NAVY)
	_panel(Vector3(0, 6.4, -11.83), Vector3(14.0, 0.2, 0.95), STONE)
	_panel(Vector3(0, 9.61, -11.86), Vector3(11.8, 5.96, 0.3), Emergency.GLASS_LIGHT)
	_panel(Vector3(0, 9.58, -11.58), Vector3(11.9, 0.26, 0.36), Emergency.NAVY)
	_panel(Vector3(0, 13.44, -19.6), Vector3(14.4, 0.46, 16.2), STONE)
	_panel(Vector3(0, 13.83, -19.6), Vector3(13.4, 0.36, 15.7), ROYAL)
	for side: float in [-1, 1]:
		_panel(Vector3(side * 0.87, 1.46, -11.79), Vector3(1.68, 2.92, 0.18), Emergency.GLASS_LIGHT)
		_panel(Vector3(side * 0.24, 1.3, -11.66), Vector3(0.09, 0.87, 0.1), GOLD)
		for x: float in [1.82, 3.88, 5.98]:
			_panel(Vector3(side * x, 1.77, -11.72), Vector3(0.14, 3.54, 0.42), Emergency.STEEL)
		for x: float in [2.4, 4.24, 6.14]:
			_panel(Vector3(side * x, 9.65, -11.53), Vector3(0.24, 6.3, 0.62), STONE)
		_panel(Vector3(side * 1.08, 12.96, -11.85), Vector3(2.02, 0.34, 0.5), Emergency.RED_LENS if side < 0 else Emergency.BLUE_LENS)
	_panel(Vector3(0, 9.94, -11.28), Vector3(3.78, 3.75, 0.5), Emergency.NAVY)
	_panel(Vector3(0, 8.62, -11.28), Vector3(2.66, 2.66, 0.49), Emergency.NAVY, PI * 0.25)
	var badge := Label3D.new()
	badge.name = "PoliceBadge"
	badge.text = "★"
	badge.font = AppLocale.title_font()
	badge.font_size = 100
	badge.pixel_size = 0.032
	badge.modulate = GOLD
	badge.outline_size = 0
	badge.visibility_range_end = 200.0
	badge.visibility_range_end_margin = 15.0
	badge.position = Vector3(0, 9.88, -10.97)
	add_child(badge)


func _build_wings(wall_color: Color, roof_color: Color) -> void:
	for side: float in [-1, 1]:
		var x := side * 12.1
		_solid(Vector3(x, 5.3, -20.7), Vector3(10.6, 10.6, 13), wall_color)
		_panel(Vector3(x, 10.6, -20.7), Vector3(11.4, 0.56, 13.8), roof_color)
		_panel(Vector3(x, 11.46, -21.5), Vector3(6.3, 1.35, 6), Emergency.STEEL)
		_panel(Vector3(x, 0.48, -14.1), Vector3(10.6, 0.96, 0.32), ROYAL)
		for y: float in [2.18, 5.56, 8.94]:
			_panel(Vector3(x, y, -14.1), Vector3(9.5, 2.04, 0.28), Emergency.GLASS)
			_panel(Vector3(x, y - 1.09, -13.95), Vector3(9.75, 0.16, 0.72), Emergency.STEEL)
			_panel(Vector3(side * 17.45, y, -20.7), Vector3(0.22, 2.04, 11.2), Emergency.GLASS)
			_panel(Vector3(x, y, -27.25), Vector3(9.5, 2.04, 0.22), Emergency.GLASS)
			for offset: float in [-3.56, -1.19, 1.19, 3.56]:
				_panel(Vector3(x + offset, y + 0.37, -13.94), Vector3(2.16, 1.02, 0.1), Emergency.GLASS_LIGHT)
				_panel(Vector3(side * 17.58, y, -20.7 + offset * 1.18), Vector3(0.18, 2.05, 0.18), STONE)
	for x: float in [9, 11]:
		_panel(Vector3(x, 14.02, -22), Vector3(0.16, 4.1, 0.16), Emergency.NAVY)
		_panel(Vector3(x, 16.12, -22), Vector3(0.22, 0.33, 0.22), Emergency.RED_LENS)
		for y: float in [14.9, 15.5]:
			_panel(Vector3(x, y, -22), Vector3(1.4, 0.1, 0.1), Emergency.STEEL)


func _build_forecourt() -> void:
	if _site.is_empty():
		_panel(Vector3(0, -0.012, -1), Vector3(17, 0.048, 22), Color("52626f"))
		for side: float in [-1, 1]:
			_panel(Vector3(side * 7.76, 0.019, -0.7), Vector3(0.14, 0.01, 21), Emergency.CREAM)
	for side: float in [-1, 1]:
		for z: float in [-9, 5]:
			_solid(Vector3(side * 10.3, 0.46, z), Vector3(3.7, 0.92, 4.4), STONE)
			_panel(Vector3(side * 10.3, 1.14, z), Vector3(3.24, 0.64, 4.0), Color("43816a"))
			_solid(Vector3(side * 8.94, 1.58, z + 1.42), Vector3(0.54, 3.16, 0.54), Emergency.NAVY)
			_panel(Vector3(side * 8.94, 3.32, z + 1.42), Vector3(0.72, 0.64, 0.72), Emergency.BLUE_LENS)
			_panel(Vector3(side * 8.94, 3.67, z + 1.42), Vector3(0.82, 0.1, 0.82), GOLD)


func _solid(center: Vector3, size: Vector3, color: Color) -> void:
	_panel(center, size, color)
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position = center
	add_child(collider)


func _panel(center: Vector3, size: Vector3, color: Color, angle := 0.0) -> void:
	_panels.append(Transform3D(Basis(Vector3.BACK, angle) * Basis.from_scale(size), center))
	_colors.append(color)
