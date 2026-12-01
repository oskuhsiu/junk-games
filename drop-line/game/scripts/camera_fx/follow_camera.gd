extends Camera3D

const Rider := preload("res://scripts/rider/rider.gd")
const WIND_SHADER := preload("res://scripts/camera_fx/velocity.gdshader")
const BLUR_SHADER := preload("res://scripts/camera_fx/peripheral_blur.gdshader")

enum Mode { THRILL, CHASE, HELMET }

const MODE_NAMES: Array[String] = ["Thrill Cam", "Chase", "Helmet"]

var mode := Mode.THRILL
var _rider: Rider
var _wind: ShaderMaterial
var _blur: ShaderMaterial
var _blur_quad: MeshInstance3D
var _offset := Vector3.ZERO
var _aim := Vector3.FORWARD
var _bank := 0.0
var _bank_speed := 0.0
var _elapsed := 0.0
var _wind_time := 0.0
var _dive_room := 1.0
var _rock_impact := 0.0
var _frame_retreat := 0.0
var _crest_view := 0.0
var _road_focus := Vector3.ZERO
var _road_station := -1.0
var _road_focus_age := 0.0
var _fall_heading := Vector3(-0.73, 0.0, -0.68)

func _ready() -> void:
	keep_aspect = Camera3D.KEEP_WIDTH
	near = 0.085
	far = 11000.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_blur = ShaderMaterial.new()
	_blur.shader = BLUR_SHADER
	_blur.render_priority = -100
	_blur_quad = MeshInstance3D.new()
	_blur_quad.mesh = quad
	_blur_quad.material_override = _blur
	_blur_quad.extra_cull_margin = 2.0
	_blur_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blur_quad)
	var layer := CanvasLayer.new()
	layer.name = "VelocityPass"
	layer.layer = 1
	add_child(layer)
	var pass_rect := ColorRect.new()
	pass_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pass_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wind = ShaderMaterial.new()
	_wind.shader = WIND_SHADER
	pass_rect.material = _wind
	layer.add_child(pass_rect)

func setup(rider: Rider) -> void:
	_rider = rider
	_rider.phase_changed.connect(_on_rider_phase_changed)
	snap_to_rider()

func set_mode(next_mode: int) -> void:
	mode = posmod(next_mode, MODE_NAMES.size()) as Mode
	snap_to_rider()

func get_mode_name() -> String:
	return MODE_NAMES[mode]

func snap_to_rider() -> void:
	_rock_impact = 0.0
	_frame_retreat = 0.0
	_crest_view = 0.0
	_update_view(0.0, true)

func rock_punch() -> void:
	_rock_impact = 1.0

func _on_rider_phase_changed(phase: StringName) -> void:
	if phase == &"freefall":
		_frame_retreat = 0.0
		_road_station = -1.0
		_road_focus_age = 0.0
		if mode == Mode.HELMET:
			snap_to_rider()
		_fall_heading = Vector3(-0.73, 0.0, -0.68)

func _physics_process(delta: float) -> void:
	if _rider.phase != Rider.Phase.FREEFALL:
		_dive_room = 1.0
		return
	_road_focus_age -= delta
	if _road_focus_age <= 0.0:
		_select_visible_road()
		_road_focus_age = 0.12
	var start := _rider.global_position + Vector3.UP * 0.40
	var finish := _rider.global_position + _offset
	var ray := PhysicsRayQueryParameters3D.create(start, finish, Rider.Landscape.RIM_COLLISION_MASK)
	ray.hit_back_faces = false
	var contact := get_world_3d().direct_space_state.intersect_ray(ray)
	if contact.is_empty():
		_dive_room = move_toward(_dive_room, 1.0, delta * 3.0)
	else:
		var obstruction: Vector3 = contact["position"]
		var clearance := clampf((start.distance_to(obstruction) - 0.20) / start.distance_to(finish), 0.02, 1.0)
		_dive_room = minf(clearance, move_toward(_dive_room, 1.0, delta * 3.0))

func _process(delta: float) -> void:
	_update_view(delta, false)

func _update_view(delta: float, snap: bool) -> void:
	var body := _rider.get_global_transform_interpolated()
	var speed := _rider.speed_mps
	var velocity_load := smoothstep(15.0, 48.0, speed)
	var cresting := _rider.phase == Rider.Phase.CREST
	var falling := _rider.phase == Rider.Phase.FREEFALL
	var crest_goal := 1.0 if cresting and not _rider.rock_airborne else 0.0
	if _rider.phase == Rider.Phase.ROAD and _rider.course.is_crest_vista(_rider.distance_m):
		var lip := _rider.course.frame_at(_rider.distance_m + speed * 0.34)
		var roll_over := lip.basis.z.y - _rider.road_frame.basis.z.y
		crest_goal = 0.48 * velocity_load * smoothstep(0.10, 0.39, roll_over)
	_crest_view = move_toward(_crest_view, crest_goal, delta * (5.0 if crest_goal > _crest_view else 3.4))
	var fall_time := _rider.fall_time_s
	var fall := smoothstep(0.0, 0.40, fall_time)
	var forward := -_rider.road_frame.basis.z
	var right := _rider.road_frame.basis.x
	var look_distance := 8.0 + speed * 0.34
	var ahead := _rider.course.frame_at(_rider.distance_m + look_distance)
	var horizon := _rider.road_frame.origin.direction_to(ahead.origin)
	var crest_pitch := maxf(0.0, forward.y - horizon.y) * 0.36
	var road_heading := forward.lerp(horizon, 0.63)
	var road_look := road_heading.rotated(Vector3.UP, 0.081 - _rider.steer * 0.075)
	road_look.y -= 0.031 + crest_pitch

	var follow := forward.lerp(-body.basis.z, 0.22).normalized()
	var road_width := _rider.course.half_width_at(_rider.distance_m)
	var lane := clampf(_rider.lateral_m / road_width, -1.0, 1.0)
	var offset_goal: Vector3
	var aim_goal := road_look.normalized()
	var bank_goal := _rider.steer * 0.31 - right.y * 0.57
	var lens_goal := 82.0 + 27.0 * velocity_load + 5.0 * _rider.tuck
	match mode:
		Mode.THRILL:
			if not falling:
				var heading := Vector3(follow.x, 0.0, follow.z).normalized()
				var across := heading.cross(Vector3.UP)
				var carve := absf(_rider.steer)
				var speed_back := 2.64 + (1.0 - _rider.tuck) * 0.16 - carve * 0.07
				var back := lerpf(2.46, speed_back, velocity_load)
				var height := lerpf(1.81, 3.16, velocity_load) + carve * lerpf(0.14, 0.25, velocity_load)
				var outside := -_rider.lateral_m * lerpf(0.21, 0.38, velocity_load) - _rider.steer * 0.43
				var crest_release := smoothstep(0.0, 0.22, _rider.airtime_s) if cresting else 0.0
				offset_goal = -heading * back + Vector3.UP * height + across * outside
				var sea_release := smoothstep(0.25, 0.50, -heading.x) * smoothstep(0.25, 0.50, -heading.z)
				var crest_side := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(14.0) * sea_release)
				var crest_height := lerpf(2.90, 2.17, sea_release)
				var crest_offset := crest_side * 5.25 - heading * 0.45 + Vector3.UP * crest_height
				offset_goal = offset_goal.lerp(crest_offset, _crest_view)
				var near_road := _rider.course.frame_at(_rider.distance_m + 5.0 + speed * 0.12)
				var near_grade := _rider.road_frame.origin.direction_to(near_road.origin).y
				var grade := asin(clampf(maxf(-forward.y, -near_grade), 0.0, 1.0))
				var slope_pitch := clampf((grade - deg_to_rad(9.0)) * 0.48, 0.0, deg_to_rad(8.0))
				var pitch := deg_to_rad(lerpf(23.0, 34.5, velocity_load) + carve * 1.7 * velocity_load) + slope_pitch
				var downhill := Vector3(road_heading.x, 0.0, road_heading.z).normalized()
				downhill = downhill.rotated(Vector3.UP, -_rider.steer * 0.032)
				aim_goal = downhill * cos(pitch) + Vector3.DOWN * sin(pitch)
				bank_goal = clampf(_rider.steer * 0.028 - right.y * 0.035, deg_to_rad(-1.5), deg_to_rad(1.5))
				bank_goal *= 1.0 - 0.5 * crest_release
				lens_goal = 96.0 + 20.0 * velocity_load + 4.0 * _rider.tuck
				lens_goal = lerpf(lens_goal, 103.0, _crest_view)
		Mode.CHASE:
			offset_goal = -follow * 6.35 + Vector3.UP * 3.20 + right * (0.8 - _rider.lateral_m * 0.23)
			aim_goal = (road_look + Vector3.DOWN * 0.096).normalized()
			bank_goal *= 0.48
			lens_goal = 77.0 + 16.0 * velocity_load
		Mode.HELMET:
			offset_goal = -body.basis.z * 0.32 + Vector3.UP * lerpf(1.26, 0.95, _rider.tuck)
			aim_goal = (road_look + Vector3.UP * 0.063).normalized()
			bank_goal *= 1.12
			lens_goal += 3.0

	if cresting:
		offset_goal.y += 0.13
		if mode != Mode.THRILL:
			aim_goal = (aim_goal + Vector3.DOWN * 0.075).normalized()

	if mode != Mode.HELMET and not falling:
		var side := signf(lane)
		if side < 0.0 or _rider.course.wall_at(_rider.distance_m) < 0.72:
			var edge := _rider.course.edge_at(_rider.distance_m, side)
			var leaving := smoothstep(0.68, 0.98, absf(_rider.lateral_m) / edge)
			leaving *= smoothstep(0.42, 0.88, _rider.steer * side)
			offset_goal += right * side * leaving * (0.32 if mode == Mode.THRILL else 1.05)

	if falling:
		var swing := smoothstep(0.03, 0.23, fall_time)
		var deep := smoothstep(0.32, 2.70, fall_time)
		if _road_station >= 0.0:
			var toward_road := (_road_focus - body.origin) * Vector3(1.0, 0.0, 1.0)
			var broadside := toward_road.normalized().rotated(Vector3.UP, deg_to_rad(48.0))
			if broadside.x < -0.35:
				_fall_heading = _fall_heading.slerp(broadside, 1.0 - exp(-delta * 2.5)).normalized()
		var radius := lerpf(3.15, 3.55, swing)
		var dive_height := lerpf(2.36, 2.48, deep)
		offset_goal = -_fall_heading * radius + Vector3.UP * dive_height
		var dive_bank := float(_rider.fall_side) * (0.018 + 0.009 * sin(fall_time * 2.65))
		bank_goal = lerpf(bank_goal, dive_bank, fall)
		lens_goal = lerpf(lens_goal, lerpf(106.0, 102.0, deep), 0.52 + 0.48 * fall)

	_rock_impact = move_toward(_rock_impact, 0.0, delta * 5.5)
	offset_goal.y += sin(_rock_impact * PI) * 0.17
	lens_goal += _rock_impact * 2.8

	_elapsed += delta
	var ease := 1.0 - exp(-delta * (22.0 if falling else 13.0))
	if snap:
		_offset = offset_goal
		_bank = bank_goal
		_bank_speed = 0.0
		_dive_room = 1.0
		fov = lens_goal
	else:
		_offset = _offset.lerp(offset_goal, ease)
		var tick := minf(delta, 0.03125)
		_bank_speed += ((bank_goal - _bank) * 158.0 - _bank_speed * 20.0) * tick
		_bank += _bank_speed * tick
		fov = lerpf(fov, lens_goal, 1.0 - exp(-delta * 7.0))

	var buzz := velocity_load * (0.014 if mode == Mode.CHASE else 0.024) * (1.0 - fall * 0.58)
	var ripple := Vector3(sin(_elapsed * 26.0) * 0.34 + sin(_elapsed * 53.0) * 0.28,
		sin(_elapsed * 41.0) * 0.64 + sin(_elapsed * 23.0) * 0.28, sin(_elapsed * 36.0) * 0.17)
	var camera_offset := (Vector3.UP * 0.40).lerp(_offset, _dive_room)
	var eye := body.origin + camera_offset + ripple * buzz
	if mode == Mode.THRILL and _crest_view > 0.0 and not falling:
		var crest_subject := _rider.model.get_fall_focus()
		aim_goal = aim_goal.slerp(eye.direction_to(crest_subject), _crest_view).normalized()
	if falling:
		eye.y = maxf(eye.y, _rider.landscape.height_at(eye.x, eye.z) + 0.45)
		aim_goal = _fall_aim(eye, fall_time)
	_aim = aim_goal if snap else _aim.slerp(aim_goal, ease).normalized()
	global_transform = Transform3D(Basis.looking_at(_aim, Vector3.UP).rotated(_aim, _bank), eye)
	_update_projection(velocity_load, falling, fall, ease)
	if mode == Mode.THRILL or falling:
		_frame_subject(_rider.model.get_framing_points(), delta, velocity_load, falling, fall, ease)
	var show_rider := mode != Mode.HELMET or falling
	if get_cull_mask_value(2) != show_rider:
		set_cull_mask_value(2, show_rider)

	var effect_pace := smoothstep(27.0, 46.0, speed)
	var plunge := fall * smoothstep(9.0, 42.0, -_rider.velocity.y)
	var road_focus := Vector2(0.5 + _rider.steer * 0.052, 0.44)
	if not falling and mode == Mode.THRILL:
		var road_uv := unproject_position(ahead.origin) / get_viewport().get_visible_rect().size
		road_focus = road_uv.clamp(Vector2(0.28, 0.24), Vector2(0.72, 0.57))
	var focus := road_focus.lerp(Vector2(0.5, 0.60 + plunge * 0.025), fall)
	_wind_time += delta * (0.69 + effect_pace * 1.42 + fall * 0.54 + plunge * 0.79)
	_wind.set_shader_parameter("pace", effect_pace)
	_wind.set_shader_parameter("tuck", _rider.tuck)
	_wind.set_shader_parameter("drop", fall * (0.76 + plunge * 0.24))
	_wind.set_shader_parameter("phase_time", _wind_time)
	_wind.set_shader_parameter("focus", focus)
	var foreground_pace := effect_pace * (1.0 - fall * 0.86)
	_blur_quad.visible = foreground_pace > 0.012
	_blur.set_shader_parameter("pace", foreground_pace)
	_blur.set_shader_parameter("focus", focus)

func _update_projection(_velocity_load: float, falling: bool, fall: float, ease: float) -> void:
	if mode != Mode.THRILL or fall >= 1.0 or (falling and projection == PROJECTION_PERSPECTIVE):
		if projection != PROJECTION_PERSPECTIVE:
			keep_aspect = Camera3D.KEEP_WIDTH
			set_perspective(fov, near, far)
		return
	if projection != PROJECTION_FRUSTUM:
		keep_aspect = Camera3D.KEEP_HEIGHT
	var viewport := get_viewport().get_visible_rect().size
	var near_height := 2.0 * near * tan(deg_to_rad(fov * 0.5)) * viewport.y / viewport.x
	var shift := frustum_offset.y * (1.0 - ease)
	if not falling:
		var horizon_row := 0.30
		var horizontal := Vector3(_aim.x, 0.0, _aim.z).normalized()
		var sea_horizon := global_position + horizontal * (far * 0.82)
		sea_horizon.y = 0.0
		var horizon_view := global_basis.inverse() * (sea_horizon - global_position)
		var horizon_height := horizon_view.y * near / -horizon_view.z
		shift = horizon_height - near_height * (0.5 - horizon_row)
	set_frustum(near_height, Vector2(0.0, shift), near, far)

func _fall_aim(eye: Vector3, fall_time: float) -> Vector3:
	var subject := eye.direction_to(_rider.model.get_fall_focus())
	if _road_station < 0.0:
		return subject
	var lip := eye.direction_to(_road_focus)
	var separation := acos(clampf(subject.dot(lip), -1.0, 1.0))
	var reveal := smoothstep(0.02, 0.24, fall_time) * (1.0 - smoothstep(1.9, 2.5, separation))
	var tangent_x := tan(deg_to_rad(fov * 0.5))
	var viewport := get_viewport().get_visible_rect().size
	var tangent_y := tangent_x * viewport.y / viewport.x
	var horizontal := Vector3(lip.x, 0.0, lip.z).normalized().rotated(Vector3.UP, atan(0.64 * tangent_x))
	if _rider.fall_side > 0:
		var subject_horizontal := Vector3(subject.x, 0.0, subject.z).normalized()
		var yaw_separation := acos(clampf(subject_horizontal.dot(horizontal), -1.0, 1.0))
		horizontal = subject_horizontal.slerp(horizontal, minf(1.0, deg_to_rad(20.0) / maxf(yaw_separation, 0.001))).normalized()
	var road_pitch := atan2(lip.y, horizontal.dot(lip))
	var subject_pitch := atan2(subject.y, horizontal.dot(subject))
	var pitch := clampf(road_pitch - atan(0.48 * tangent_y), subject_pitch - deg_to_rad(10.0), subject_pitch + deg_to_rad(10.0))
	var composed := horizontal * cos(pitch) + Vector3.UP * sin(pitch)
	return subject.slerp(composed, reveal).normalized()

func _select_visible_road() -> void:
	var eye := _rider.global_position + _offset
	var subject := _rider.model.get_fall_focus()
	var view := Basis.looking_at(eye.direction_to(subject), Vector3.UP)
	var tangent_x := tan(deg_to_rad(fov * 0.5))
	var tangent_y := tangent_x * get_viewport().get_visible_rect().size.y / get_viewport().get_visible_rect().size.x
	var best_score := -INF
	var selected := -1.0
	var selected_focus := Vector3.ZERO
	for distance in range(maxi(0, floori(_rider.distance_m - 90.0)), floori(_rider.course.length - 24.0), 16):
		var road := _rider.course.frame_at(distance)
		var point := road.origin + road.basis.y * 0.08
		var ray := point - eye
		var bayward_view := Vector3(ray.x, 0.0, ray.z).normalized().rotated(Vector3.UP, deg_to_rad(48.0))
		if _rider.fall_side > 0 and bayward_view.x > -0.35:
			continue
		var range_squared := ray.length_squared()
		var facing := road.basis.y.dot(-ray.normalized())
		if facing < 0.10 or range_squared < 225.0 or range_squared > 1000000.0:
			continue
		var local := view.inverse() * ray
		if local.z >= -8.0:
			continue
		var uv := Vector2(0.5 + local.x / (-local.z * tangent_x * 2.0), 0.5 - local.y / (-local.z * tangent_y * 2.0))
		var left_limit := -1.8 if _rider.fall_side > 0 else 0.58
		if uv.x < left_limit or uv.x > 1.62 or uv.y < -0.30 or uv.y > 0.58:
			continue
		var beyond := _rider.course.frame_at(distance + 24.0)
		var end_facing := beyond.basis.y.dot(eye.direction_to(beyond.origin) * -1.0)
		if end_facing < 0.08:
			continue
		var query := PhysicsRayQueryParameters3D.create(eye, point, Rider.Landscape.RIM_COLLISION_MASK)
		query.hit_back_faces = true
		var obstruction := get_world_3d().direct_space_state.intersect_ray(query)
		if not obstruction.is_empty() and eye.distance_squared_to(obstruction["position"]) < range_squared - 1.0:
			continue
		var width := _rider.course.half_width_at(distance) * 2.0
		var area := width * 24.0 * minf(facing, end_facing) / range_squared
		var score := area * 100000.0 - absf(uv.x - 0.96) * 0.22 - absf(uv.y - 0.24) * 0.35
		if _road_station >= 0.0:
			score -= absf(distance - _road_station) * 0.0003
		if score > best_score:
			best_score = score
			selected = distance
			selected_focus = point.lerp(beyond.origin, 0.5)
	_road_station = selected
	_road_focus = selected_focus

func _frame_subject(points: PackedVector3Array, delta: float, velocity_load: float, falling: bool, fall: float, ease: float) -> void:
	var viewport := get_viewport().get_visible_rect().size
	var retreat_axis := global_basis.z
	if not falling:
		retreat_axis.y = 0.0
		retreat_axis = retreat_axis.normalized()
	var recovery := 14.0 if _crest_view > 0.60 and not falling else 1.4
	_frame_retreat = maxf(0.0, _frame_retreat - delta * recovery)
	global_position += retreat_axis * _frame_retreat
	for iteration in 3:
		if not falling:
			_update_projection(velocity_load, false, fall, ease)
		var minimum := Vector2(INF, INF)
		var maximum := Vector2(-INF, -INF)
		for point in points:
			var uv := unproject_position(point) / viewport
			minimum = minimum.min(uv)
			maximum = maximum.max(uv)
		var edge := 0.105 if falling else 0.075
		var excess := maxf(maxf(edge - minimum.x, maximum.x - (1.0 - edge)), maxf(edge - minimum.y, maximum.y - 0.89))
		if excess <= 0.0:
			break
		var retreat := minf(0.85, excess * 5.0 + 0.035)
		_frame_retreat += retreat
		global_position += retreat_axis * retreat
