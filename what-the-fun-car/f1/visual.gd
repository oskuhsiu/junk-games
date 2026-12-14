extends Node3D

const Car = preload("res://f1/car.gd")
const Pit = preload("res://f1/pit_lane.gd")
const FONT = preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const LIVERIES := [Color("00d7be"), Color("ff5d29"), Color("b37bff"), Color("ffcf23")]
const NUMBERS := ["17", "26", "58", "94"]
const CARBON := Color("141b26")
const INK := Color("070b0f")
const SILVER := Color("a8b8ce")
const LIME := Color("ceff3d")

var hubs: Array[Node3D] = []
var rims: Array[Node3D] = []
var smoke: Array[CPUParticles3D] = []
var camera: Camera3D
var chase := false
var mirror: TextureRect
var rear: Camera3D
var motion := 1.0
var effects := 1.0
var _edges: Array[ColorRect] = []
var _lock: Label3D
var _spin: Label3D
var _lock_time := 0.0
var _spin_time := 0.0
var _dash: Node3D
var _gear: Label3D
var _leds: Array[MeshInstance3D] = []
var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _id: int
var _helmet: Node3D
var _car: Car


func _init(number: int, preferences: DrivingPreferences) -> void:
	_id = number
	motion = preferences.values.camera_motion / 100.0
	effects = preferences.values.effect_intensity / 100.0


func _ready() -> void:
	_car = get_parent()
	var paint: Color = LIVERIES[_id]
	_box(self, Vector3(0, -0.235, 0.13), Vector3(1.62, 0.07, 2.78), CARBON)
	_box(self, Vector3(0, -0.04, 0.44), Vector3(0.61, 0.43, 3.32), CARBON)
	_box(self, Vector3(0, 0.083, -1.74), Vector3(0.37, 0.21, 1.81), paint).rotation.x = -0.135
	_box(self, Vector3(0, 0.193, -1.74), Vector3(0.075, 0.01, 1.8), Color.WHITE).rotation.x = -0.135
	_box(self, Vector3(0, 0.31, 1.22), Vector3(0.47, 0.54, 1.63), paint).rotation.x = 0.25
	_box(self, Vector3(0, 0.65, 0.69), Vector3(0.26, 0.32, 0.63), CARBON)
	_box(self, Vector3(0, 0.63, 2.21), Vector3(1.48, 0.09, 0.45), CARBON).rotation.x = -0.2
	_box(self, Vector3(0, 0.77, 2.34), Vector3(1.46, 0.1, 0.23), paint).rotation.x = -0.3
	_box(self, Vector3(0, 0.01, 2.38), Vector3(0.12, 0.17, 0.08), Color.RED)
	_number(Vector3(0, 0.69, 2.5), 0)
	for i in 3:
		_box(self, Vector3(0, -0.23 + 0.055 * i, -2.64 + i * 0.15), Vector3(1.96, 0.046, 0.21), paint if i == 2 else CARBON).rotation.x = -0.15
	for side: float in [-1.0, 1.0]:
		_box(self, Vector3(side * 0.96, -0.1, -2.47), Vector3(0.04, 0.27, 0.56), paint)
		_box(self, Vector3(side * 0.73, 0.61, 2.2), Vector3(0.04, 0.47, 0.56), paint)
		_box(self, Vector3(side * 0.13, 0.32, 2.11), Vector3(0.048, 0.69, 0.19), CARBON)
		_box(self, Vector3(side * 0.54, 0.01, 0.36), Vector3(0.47, 0.4, 1.78), paint).rotation.y = -side * 0.12
		_box(self, Vector3(side * 0.59, 0.06, -0.53), Vector3(0.35, 0.21, 0.08), INK)
		_box(self, Vector3(side * 0.32, 0.26, -0.08), Vector3(0.12, 0.16, 1.35), paint)
		_number(Vector3(side * 0.8, 0.015, 0.2), side * 1.46)
		_bar(Vector3(side * 0.36, 0.26, 0.35), Vector3(side * 0.37, 0.86, 0.18), 0.07, CARBON)
		_bar(Vector3(side * 0.37, 0.86, 0.18), Vector3(side * 0.32, 0.91, -0.48), 0.07, CARBON)
		_bar(Vector3(side * 0.32, 0.91, -0.48), Vector3(0, 0.9, -0.67), 0.07, CARBON)
	_bar(Vector3(0, 0.9, -0.67), Vector3(0, 0.28, -0.93), 0.032, CARBON)
	_helmet = Node3D.new()
	add_child(_helmet)
	var dome := SphereMesh.new()
	dome.radius = 0.185
	dome.height = 0.4
	_part(_helmet, dome, Vector3(0, 0.53, 0.13), paint)
	_box(_helmet, Vector3(0, 0.55, 0.01), Vector3(0.305, 0.11, 0.15), INK)
	for wheel in _car.wheels:
		_wheel(wheel, paint)
	if _id == 0:
		_cockpit()
		set_chase(false)


func _part(holder: Node3D, mesh: Mesh, center: Vector3, tint: Color) -> MeshInstance3D:
	if not _materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 0.8 if tint == INK else 0.48
		_materials[tint] = mat
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = _materials[tint]
	item.position = center
	holder.add_child(item)
	return item


func _box(holder: Node3D, center: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _part(holder, shape, center, tint)


func _bar(a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var bar := _box(self, (a + b) * 0.5, Vector3(width, a.distance_to(b), width), tint)
	bar.basis = Basis(Quaternion(Vector3.UP, a.direction_to(b)))


func _number(center: Vector3, yaw: float) -> void:
	var label := Label3D.new()
	label.text = NUMBERS[_id]
	label.font = FONT
	label.font_size = 96
	label.pixel_size = 0.0039
	label.position = center
	label.rotation.y = yaw
	label.outline_size = 14
	add_child(label)


func _wheel(wheel: Car.Wheel, paint: Color) -> void:
	var side := signf(wheel.offset.x)
	for y in [-0.07, 0.13]:
		for z in [-0.27, 0.27]:
			_bar(Vector3(0.17 * side, y, wheel.offset.z + z), wheel.offset, 0.032, CARBON)
	var hub := Node3D.new()
	add_child(hub)
	hub.position = wheel.offset
	hubs.append(hub)
	var rim := Node3D.new()
	hub.add_child(rim)
	rims.append(rim)
	for layer in [[Car.RADIUS, 0.36, INK], [0.291, 0.364, paint], [0.275, 0.37, CARBON], [0.07, 0.394, SILVER]]:
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = layer[0]
		cylinder.bottom_radius = layer[0]
		cylinder.height = layer[1]
		cylinder.radial_segments = 32
		_part(rim, cylinder, Vector3.ZERO, layer[2]).rotation.z = PI * 0.5
	for i in 5:
		_box(rim, Vector3(side * 0.189, 0, 0), Vector3(0.01, 0.5, 0.022), SILVER).rotation.x = i * PI / 5
	_box(rim, Vector3(0, Car.RADIUS, 0), Vector3(0.22, 0.003, 0.015), CARBON)
	var plume := CPUParticles3D.new()
	plume.amount = 18
	plume.lifetime = 0.65
	plume.local_coords = false
	plume.emitting = false
	plume.gravity = Vector3.UP * 1.4
	plume.direction = Vector3.UP
	plume.scale_amount_min = 0.3
	plume.scale_amount_max = 1.25
	plume.color_ramp = Gradient.new()
	plume.color_ramp.set_color(1, Color(1, 1, 1, 0))
	var quad := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = ArcadeCar.SMOKE_TEXTURE
	quad.material = mat
	plume.mesh = quad
	hub.add_child(plume)
	plume.position.y = -Car.RADIUS + 0.08
	smoke.append(plume)


func _cockpit() -> void:
	_dash = Node3D.new()
	add_child(_dash)
	_dash.position = Vector3(0, 0.326, -0.49)
	_dash.rotation.x = -0.32
	_box(_dash, Vector3.ZERO, Vector3(0.33, 0.157, 0.072), CARBON)
	_box(_dash, Vector3(0, -0.008, 0.038), Vector3(0.179, 0.11, 0.004), INK)
	for side in [-1, 1]:
		_box(_dash, Vector3(0.163 * side, 0, 0), Vector3(0.043, 0.196, 0.076), INK)
		for j in 3:
			_box(_dash, Vector3(0.12 * side, 0.04 - 0.04 * j, 0.041), Vector3(0.024, 0.024, 0.01), [LIME, Color.RED, SILVER][j])
	for i in 12:
		_leds.append(_box(_dash, Vector3((i - 5.5) * 0.016, 0.062, 0.04), Vector3(0.012, 0.01, 0.006), [LIME, Color.ORANGE_RED, Color.CYAN][i / 4]))
	_gear = Label3D.new()
	_gear.font = FONT
	_gear.font_size = 90
	_gear.pixel_size = 0.001
	_gear.position = Vector3(0, -0.001, 0.044)
	_dash.add_child(_gear)
	_lock = _warning("前鎖" if AppLocale.is_zh() else "LOCK", Vector3(-0.105, 0.032, 0.054), Color("ffcc48"))
	_spin = _warning("空轉" if AppLocale.is_zh() else "SPIN", Vector3(0.105, -0.035, 0.054), Color("71efff"))
	camera = Camera3D.new()
	camera.near = 0.04
	camera.far = 2300
	add_child(camera)
	camera.make_current()


func _warning(caption: String, center: Vector3, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.text = caption
	label.font = AppLocale.title_font()
	label.font_size = 64
	label.pixel_size = 0.00054
	label.modulate = tint
	label.outline_size = 20
	label.outline_modulate = INK
	label.position = center
	label.hide()
	_dash.add_child(label)
	return label


func add_mirror(layer: Control) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(512, 96)
	add_child(viewport)
	rear = Camera3D.new()
	rear.fov = 24
	rear.far = 220
	viewport.add_child(rear)
	mirror = TextureRect.new()
	mirror.texture = viewport.get_texture()
	mirror.flip_h = true
	mirror.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mirror.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(mirror)
	mirror.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	mirror.offset_left = -208
	mirror.offset_right = 208
	mirror.offset_top = 14
	mirror.offset_bottom = 92
	for x in [3, 404]:
		var edge := ColorRect.new()
		edge.color = Color("ffb32e")
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		edge.position = Vector2(x, 11)
		edge.size = Vector2(9, 56)
		edge.hide()
		mirror.add_child(edge)
		_edges.append(edge)


func update_overlap(cars: Array[Car]) -> void:
	for edge in _edges:
		edge.hide()
	if chase or not _car.visible:
		return
	var at := Pit.offset(_car.distance, _car.track.track_length)
	for other in cars:
		if other == _car or not other.visible:
			continue
		var relative := _car.to_local(other.global_position)
		if absf(relative.z) >= Car.NOSE * 2 or absf(relative.y) > 1.0:
			continue
		if absf(relative.x) < Car.WIDTH * 0.5 or absf(relative.x) > Car.WIDTH * 3:
			continue
		if at >= Pit.LIMIT_IN and at <= Pit.LIMIT_OUT and (_car.lateral > Pit.DIVIDER) != (other.lateral > Pit.DIVIDER):
			continue
		var helmet := other.global_transform * Vector3(0, 0.53, 0.13)
		if not camera.is_position_in_frustum(helmet) and not rear.is_position_in_frustum(helmet):
			_edges[1 if relative.x > 0 else 0].show()


func set_chase(enabled: bool) -> void:
	chase = enabled
	for edge in _edges:
		edge.hide()
	_helmet.visible = enabled
	camera.fov = 61.0 if enabled else 71.0
	camera.position = Vector3(0, 2.6, 6.8) if enabled else Vector3(0, 0.635, 0.145)


func sync(delta: float) -> void:
	_lock_time = maxf(0, _lock_time - delta) if delta > 0 else 0.0
	_spin_time = maxf(0, _spin_time - delta) if delta > 0 else 0.0
	for i in 4:
		var wheel := _car.wheels[i]
		hubs[i].rotation.y = -_car.front_angle if i < 2 else 0.0
		hubs[i].position.y = maxf(wheel.offset.y - 0.022, to_local(wheel.contact).y + Car.RADIUS)
		rims[i].rotate_x(-wheel.omega * delta)
		if _id == 0 and not chase and wheel.load > 0 and _car.gear > 0:
			if i < 2 and wheel.slip < -0.65 and _car.speed > 5:
				_lock_time = 0.3
			elif i >= 2 and wheel.slip > 0.25 and wheel.omega > 6:
				_spin_time = 0.3
		var slip := maxf(absf(wheel.slip), absf(wheel.slip_angle))
		var intensity := effects * clampf((slip - 0.18) * 2, 0, 1)
		smoke[i].emitting = intensity > 0 and wheel.load > 0
		if smoke[i].emitting:
			smoke[i].color_ramp.set_color(0, Color(0.8, 0.88, 0.95, intensity * 0.58))
	if _id != 0:
		return
	_lock.visible = _lock_time > 0
	_spin.visible = _spin_time > 0
	_dash.basis = Basis(Vector3.RIGHT, -0.32) * Basis(Vector3.BACK, -_car.front_angle * 5.0)
	_gear.text = "R" if _car.gear < 0 else str(_car.gear)
	for i in _leds.size():
		_leds[i].visible = _car.rpm > Car.REDLINE * (0.55 + i * 0.034)
	var pitch := -0.29 if chase else -0.145
	var level := Basis.looking_at(Vector3(-global_basis.z.x, 0, -global_basis.z.z))
	camera.global_basis = level.slerp(global_basis.orthonormalized(), motion) * Basis(Vector3.RIGHT, pitch)
	if rear:
		rear.global_transform = global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.66, 2.6))
