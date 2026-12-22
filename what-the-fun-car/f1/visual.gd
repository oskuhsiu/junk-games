extends Node3D

const Car = preload("res://f1/car.gd")
const Pit = preload("res://f1/pit_lane.gd")
const Bodywork = preload("res://assets/cars/rally_bodywork.gd")
const Carbon = preload("res://f1/carbon.gdshader")
const Slick = preload("res://f1/slick.gdshader")
const FONT = preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const LIVERIES := [Color("bd1835"), Color("ff7d18"), Color("9c65ff"), Color("ffda32")]
const NUMBERS := ["17", "26", "58", "94"]
const CARBON := Color("25262c")
const IVORY := Color("fff3d5")
const BRASS := Color("f0af53")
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
var _materials: Dictionary[Color, Material] = {}
var _rubber: Array[ShaderMaterial] = []
var _pillar: MeshInstance3D
var _head_shift := Vector3.ZERO
var _last_speed := 0.0
var _id: int
var _helmet: Node3D
var _car: Car


func _init(number: int, preferences: DrivingPreferences) -> void:
	_id = number
	motion = preferences.values.camera_motion / 100.0
	effects = preferences.effect_scale()


func _ready() -> void:
	_car = get_parent()
	var paint: Color = LIVERIES[_id]
	var composite := ShaderMaterial.new()
	composite.shader = Carbon
	_materials[CARBON] = composite
	var nose: Array[Vector4] = [
		Vector4(-2.69, 0.073, -0.175, -0.077), Vector4(-2.50, 0.085, -0.17, -0.042),
		Vector4(-2.09, 0.118, -0.075, 0.088), Vector4(-1.58, 0.14, -0.037, 0.176),
		Vector4(-1.14, 0.21, -0.13, 0.244), Vector4(-0.84, 0.30, -0.18, 0.288)]
	_shell(nose, paint)
	_stripe(nose, 0, 0.22, IVORY)
	for side in [-1.0, 1.0]:
		_stripe(nose, side * 0.30, 0.035, BRASS)
	_shell([Vector4(-1.31, 0.24, -0.27, -0.16), Vector4(-0.58, 0.79, -0.27, -0.216),
		Vector4(1.18, 0.80, -0.27, -0.218), Vector4(2.35, 0.49, -0.14, -0.085)], CARBON)
	_shell([Vector4(-1.24, 0.24, -0.22, 0.17), Vector4(-0.68, 0.32, -0.22, 0.21),
		Vector4(0.55, 0.37, -0.22, 0.20), Vector4(2.16, 0.16, -0.16, 0.14)], CARBON)
	var spine: Array[Vector4] = [Vector4(0.34, 0.29, 0.14, 0.42), Vector4(0.56, 0.23, 0.08, 0.73),
		Vector4(0.91, 0.19, 0.05, 0.64), Vector4(1.54, 0.14, 0.01, 0.34), Vector4(2.05, 0.092, -0.01, 0.2)]
	_shell(spine, paint)
	_stripe(spine, 0.0, 0.25, IVORY)
	_shell([Vector4(0.38, 0.105, 0.618, 0.794), Vector4(0.6, 0.12, 0.58, 0.81),
		Vector4(0.93, 0.082, 0.46, 0.621)], CARBON)
	_box(self, Vector3(0, 0.7, 0.37), Vector3(0.128, 0.098, 0.025), INK)
	_box(self, Vector3(0, 0.60, 2.19), Vector3(1.48, 0.069, 0.45), CARBON).rotation.x = -0.24
	_box(self, Vector3(0, 0.75, 2.34), Vector3(1.46, 0.11, 0.23), paint).rotation.x = -0.34
	_box(self, Vector3(0, 0.564, 2.409), Vector3(1.4, 0.036, 0.042), IVORY)
	_box(self, Vector3(0, 0.01, 2.38), Vector3(0.12, 0.17, 0.08), Color.RED)
	_number(Vector3(0, 0.69, 2.5), 0)
	for i in 3:
		_box(self, Vector3(0, -0.23 + 0.055 * i, -2.64 + i * 0.15), Vector3(1.96, 0.038, 0.21), paint if i == 2 else CARBON).rotation.x = -0.15
	for side: float in [-1.0, 1.0]:
		_box(self, Vector3(side * 0.96, -0.1, -2.47), Vector3(0.04, 0.27, 0.56), paint)
		_box(self, Vector3(side * 0.73, 0.61, 2.2), Vector3(0.04, 0.47, 0.56), paint)
		_box(self, Vector3(side * 0.13, 0.32, 2.11), Vector3(0.048, 0.69, 0.19), CARBON)
		_box(self, Vector3(side * 0.52, -0.1, 2.15), Vector3(0.035, 0.22, 0.52), CARBON).rotation.x = -0.11
		_shell([Vector4(-0.65, 0.16, -0.084, 0.185), Vector4(-0.42, 0.265, -0.155, 0.252),
			Vector4(0.12, 0.263, -0.182, 0.246), Vector4(0.75, 0.208, -0.19, 0.10),
			Vector4(1.37, 0.062, -0.207, -0.065)], paint).position.x = side * 0.53
		_box(self, Vector3(side * 0.55, 0.05, -0.65), Vector3(0.26, 0.147, 0.022), INK)
		_number(Vector3(side * 0.802, 0.016, 0.05), side * PI * 0.5)
		var sill: Array[Vector4] = [Vector4(-1.04, 0.055, 0.11, 0.25), Vector4(-0.8, 0.082, 0.17, 0.318),
			Vector4(-0.53, 0.064, 0.18, 0.322), Vector4(0.06, 0.058, 0.18, 0.276),
			Vector4(0.53, 0.093, 0.12, 0.36)]
		var surround := _shell(sill, paint)
		surround.position.x = side * 0.324
		_stripe(sill, side * 0.26, 0.118, IVORY).position.x = surround.position.x
		_bar(Vector3(side * 0.251, 0.293, -0.75), Vector3(side * 0.255, 0.27, 0.18), 0.055, CARBON)
		_bar(Vector3(side * 0.343, 0.25, 0.36), Vector3(side * 0.368, 0.883, 0.18), 0.064, CARBON)
		for anchor in [Vector3(0.304, 0.323, -0.67), Vector3(0.304, 0.311, -0.38), Vector3(0.304, 0.287, -0.07)]:
			var screw := CylinderMesh.new()
			screw.radial_segments = 6
			screw.top_radius = 0.009
			screw.bottom_radius = 0.011
			screw.height = 0.01
			_part(self, screw, anchor * Vector3(side, 1, 1), SILVER)
		var prev := Vector3(side * 0.368, 0.883, 0.18)
		for j in range(1, 10):
			var angle := PI * 0.5 * j / 9
			var end := Vector3(side * 0.368 * cos(angle), 0.883 + 0.072 * sin(angle), 0.18 - 0.86 * sin(angle))
			_bar(prev, end, 0.061, CARBON)
			prev = end
	_pillar = _bar(Vector3(0, 0.954, -0.68), Vector3(0, 0.272, -0.935), 0.04, CARBON)
	_helmet = Node3D.new()
	add_child(_helmet)
	var dome := SphereMesh.new()
	dome.radius = 0.185
	dome.height = 0.4
	_part(_helmet, dome, Vector3(0, 0.53, 0.13), paint)
	_box(_helmet, Vector3(0, 0.55, 0.01), Vector3(0.305, 0.11, 0.15), INK)
	for wheel in _car.wheels:
		_wheel(wheel)
	_batch_fixed_parts(self)
	if _id == 0:
		_cockpit()
		set_chase(false)
		if effects > 0:
			_warm_smoke()


func _batch_fixed_parts(holder: Node3D) -> void:
	var groups: Dictionary[Material, Array] = {}
	for part in holder.get_children():
		if part is MeshInstance3D and part != _pillar:
			groups.get_or_add(part.material_override, []).append(part)
	for material in groups:
		var parts := groups[material]
		if parts.size() < 2:
			continue
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part: MeshInstance3D in parts:
			surface.append_from(part.mesh, 0, part.transform)
			part.free()
		Bodywork.part(holder, Vector3.ZERO, surface.commit(), material)


func _warm_smoke() -> void:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.use_custom_data = true
	instances.mesh = smoke[0].mesh
	instances.instance_count = 1
	instances.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3.FORWARD))
	instances.set_instance_color(0, Color.TRANSPARENT)
	var sample := MultiMeshInstance3D.new()
	sample.multimesh = instances
	camera.add_child(sample)
	RenderingServer.frame_post_draw.connect(sample.queue_free, CONNECT_ONE_SHOT)


func _shell(profiles: Array[Vector4], tint: Color) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := PackedVector3Array()
	for profile in profiles:
		var z := profile.x
		var w := profile.y
		var low := profile.z
		var high := profile.w
		var bevel := minf(w * 0.25, (high - low) * 0.28)
		var ring := PackedVector3Array([
			Vector3(-w + bevel, low, z), Vector3(-w, low + bevel, z),
			Vector3(-w, high - bevel, z), Vector3(-w + bevel, high, z),
			Vector3(w - bevel, high, z), Vector3(w, high - bevel, z),
			Vector3(w, low + bevel, z), Vector3(w - bevel, low, z)])
		if not last.is_empty():
			for j in 8:
				var k := (j + 1) % 8
				var outward := ring[j] + ring[k] - Vector3(0, high + low, 2 * z)
				Bodywork.add_quad(surface, last[j], last[k], ring[k], ring[j], outward)
		if last.is_empty() or profile == profiles.back():
			var normal := Vector3.FORWARD if last.is_empty() else Vector3.BACK
			Bodywork.add_quad(surface, ring[0], ring[1], ring[6], ring[7], normal)
			Bodywork.add_quad(surface, ring[1], ring[2], ring[5], ring[6], normal)
			Bodywork.add_quad(surface, ring[2], ring[3], ring[4], ring[5], normal)
		last = ring
	surface.index()
	return _part(self, surface.commit(), Vector3.ZERO, tint)


func _stripe(profiles: Array[Vector4], offset: float, half: float, tint: Color) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, profiles.size()):
		var a := profiles[i - 1]
		var b := profiles[i]
		Bodywork.add_quad(surface, Vector3(a.y * (offset - half), a.w, a.x), Vector3(a.y * (offset + half), a.w, a.x),
			Vector3(b.y * (offset + half), b.w, b.x), Vector3(b.y * (offset - half), b.w, b.x), Vector3.UP)
	surface.index()
	return _part(self, surface.commit(), Vector3.UP * 0.0015, tint)


func _part(holder: Node3D, mesh: Mesh, center: Vector3, tint: Color) -> MeshInstance3D:
	if not _materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 0.75 if tint == INK else 0.31
		if tint in [SILVER, BRASS]:
			mat.metallic = 0.68
		elif tint in LIVERIES:
			mat.metallic = 0.23
			mat.rim_enabled = true
			mat.rim = 0.11
		elif tint in [LIME, Color.ORANGE_RED, Color.CYAN, Color.RED]:
			mat.emission_enabled = true
			mat.emission = tint
			mat.emission_energy_multiplier = 0.8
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


func _bar(a: Vector3, b: Vector3, width: float, tint: Color) -> MeshInstance3D:
	var rod := CylinderMesh.new()
	rod.radial_segments = 10
	rod.top_radius = width * 0.5
	rod.bottom_radius = width * 0.5
	rod.height = a.distance_to(b) + width * 0.22
	var bar := _part(self, rod, (a + b) * 0.5, tint)
	bar.basis = Basis(Quaternion(Vector3.UP, a.direction_to(b)))
	return bar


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


func _wheel(wheel: Car.Wheel) -> void:
	var side := signf(wheel.offset.x)
	for y in [-0.042, 0.065]:
		for z in [-0.26, 0.31]:
			var root := Vector3(0.082 * side, y, wheel.offset.z + z)
			var joint := Vector3(0.67 * side, wheel.offset.y + y, wheel.offset.z)
			_bar(root, joint, 0.027, CARBON)
	_bar(Vector3(side * 0.11, 0.116, wheel.offset.z + 0.24), wheel.offset, 0.023, SILVER)
	var hub := Node3D.new()
	add_child(hub)
	hub.position = wheel.offset
	hubs.append(hub)
	var rim := Node3D.new()
	hub.add_child(rim)
	rims.append(rim)
	var tyre := SurfaceTool.new()
	tyre.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := [Vector2(-0.179, 0.229), Vector2(-0.181, 0.299), Vector2(-0.169, 0.335),
		Vector2(-0.15, 0.352), Vector2(-0.125, Car.RADIUS), Vector2(0.125, Car.RADIUS),
		Vector2(0.15, 0.352), Vector2(0.169, 0.335), Vector2(0.181, 0.299), Vector2(0.179, 0.229)]
	for i in 44:
		var a := Vector3.UP.rotated(Vector3.RIGHT, TAU * i / 44)
		var b := Vector3.UP.rotated(Vector3.RIGHT, TAU * (i + 1) / 44)
		for j in range(1, profile.size()):
			var u: Vector2 = profile[j - 1]
			var v: Vector2 = profile[j]
			var outward := (a + b) * (v.x - u.x) - Vector3.RIGHT * 2 * (v.y - u.y)
			Bodywork.add_quad(tyre, Vector3.RIGHT * u.x + a * u.y, Vector3.RIGHT * u.x + b * u.y,
				Vector3.RIGHT * v.x + b * v.y, Vector3.RIGHT * v.x + a * v.y, outward)
	var compound := ShaderMaterial.new()
	compound.shader = Slick
	_rubber.append(compound)
	Bodywork.part(rim, Vector3.ZERO, tyre.commit(), compound)
	for layer in [[0.234, 0.361, SILVER], [0.22, 0.366, INK], [0.083, 0.39, CARBON], [0.04, 0.408, BRASS]]:
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = layer[0]
		cylinder.bottom_radius = layer[0]
		cylinder.height = layer[1]
		cylinder.radial_segments = 32
		_part(rim, cylinder, Vector3.ZERO, layer[2]).rotation.z = PI * 0.5
	for i in 5:
		_box(rim, Vector3(side * 0.186, 0, 0), Vector3(0.01, 0.431, 0.018), SILVER).rotation.x = i * PI / 5
	_batch_fixed_parts(rim)
	if effects == 0.0:
		return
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
	_box(_dash, Vector3.ZERO, Vector3(0.31, 0.158, 0.073), CARBON)
	_box(_dash, Vector3(0, -0.005, 0.037), Vector3(0.191, 0.115, 0.006), SILVER)
	_box(_dash, Vector3(0, -0.005, 0.041), Vector3(0.182, 0.108, 0.008), INK)
	for side in [-1.0, 1.0]:
		var handle := CapsuleMesh.new()
		handle.radius = 0.028
		handle.height = 0.223
		handle.radial_segments = 16
		_part(_dash, handle, Vector3(0.164 * side, 0, 0.016), INK).rotation.z = side * 0.11
		_box(_dash, Vector3(0.125 * side, 0.058, -0.022), Vector3(0.058, 0.116, 0.009), SILVER)
		for j in 3:
			var dial := CylinderMesh.new()
			dial.top_radius = 0.013
			dial.bottom_radius = 0.016
			dial.height = 0.016
			dial.radial_segments = 12
			var color: Color = [LIME, Color.RED, BRASS][j]
			var pos := Vector3(0.121 * side, 0.042 - 0.042 * j, 0.041)
			_part(_dash, dial, pos, color).rotation.x = PI * 0.5
			_box(_dash, pos + Vector3.BACK * 0.009, Vector3(0.002, 0.016, 0.002), INK).rotation.z = side * j * 0.4
		for j in 3:
			_box(_dash, Vector3(0.148 * side, 0.06 - j * 0.06, 0.037), Vector3(0.007, 0.007, 0.004), SILVER)
	_box(_dash, Vector3(0, 0.079, 0), Vector3(0.024, 0.005, 0.076), BRASS)
	_batch_fixed_parts(_dash)
	for i in 12:
		_leds.append(_box(_dash, Vector3((i - 5.5) * 0.016, 0.064, 0.042), Vector3(0.012, 0.01, 0.006), [LIME, Color.ORANGE_RED, Color.CYAN][i / 4]))
	_gear = Label3D.new()
	_gear.font = FONT
	_gear.font_size = 90
	_gear.pixel_size = 0.001
	_gear.position = Vector3(0, -0.001, 0.049)
	_dash.add_child(_gear)
	_lock = _warning("前鎖" if AppLocale.is_zh() else "LOCK", Vector3(-0.121, 0.023, 0.063), Color("ffcc48"))
	_spin = _warning("空轉" if AppLocale.is_zh() else "SPIN", Vector3(0.121, -0.023, 0.063), Color("71efff"))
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
	_pillar.visible = enabled
	_head_shift = Vector3.ZERO
	_last_speed = _car.speed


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
		if effects == 0.0:
			continue
		_rubber[i].set_shader_parameter("spin", absf(wheel.omega) * effects)
		var slip := maxf(absf(wheel.slip), absf(wheel.slip_angle))
		var intensity := effects * clampf((slip - 0.18) * 2, 0, 1)
		smoke[i].emitting = intensity > 0 and wheel.load > 0
		if smoke[i].emitting:
			smoke[i].color_ramp.set_color(0, Color(0.8, 0.88, 0.95, intensity * 0.58))
	if _id != 0:
		return
	_lock.visible = _lock_time > 0
	_spin.visible = _spin_time > 0
	var rotation_angle := _car.front_angle * 5.0
	_dash.basis = Basis(Vector3.RIGHT, -0.32) * Basis(Vector3.BACK, -rotation_angle)
	_gear.rotation.z = rotation_angle
	_lock.rotation.z = rotation_angle
	_spin.rotation.z = rotation_angle
	_gear.text = "R" if _car.gear < 0 else str(_car.gear)
	for i in _leds.size():
		_leds[i].visible = _car.rpm > Car.REDLINE * (0.55 + i * 0.034)
	var speed := _car.speed
	var rush := smoothstep(9.0, 88.0, speed) * motion
	var surge := clampf((speed - _last_speed) / delta, -25.0, 10.0) if delta > 0 else 0.0
	_last_speed = speed
	var corner := clampf(_car.angular_velocity.y * speed, -19.0, 19.0)
	var shift := Vector3(corner * 0.002, minf(0, surge) * 0.0007, surge * 0.0015)
	_head_shift = _head_shift.lerp(shift * motion, 1.0 - exp(-10 * delta)) if delta > 0 else Vector3.ZERO
	camera.position = Vector3(0, 2.07 - 0.25 * rush, 6.25 + 0.42 * rush) if chase else Vector3(0, 0.643, 0.145) + _head_shift
	camera.fov = (58.0 if chase else 69.5) + rush * (10.0 if chase else 8.0)
	var pitch := -0.218 if chase else -0.137
	var level := Basis.looking_at(Vector3(-global_basis.z.x, 0, -global_basis.z.z))
	camera.global_basis = level.slerp(global_basis.orthonormalized(), motion) * Basis(Vector3.RIGHT, pitch)
	if rear:
		rear.global_transform = global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.66, 2.6))
