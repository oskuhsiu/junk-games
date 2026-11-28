extends StaticBody3D

const PortAlder = preload("res://scripts/port_alder.gd")
const CANNON_STRENGTH := 10000.0
const MIN_IMPACT_FRACTION := 0.12
const DAMAGE_FRACTION := 0.24
const MAX_RUBBLE_DROP := 1.0

static var _shard := PrismMesh.new()
static var _splinter := BoxMesh.new()

var track: PortAlder
var break_strength: float
var hit_cue: StringName = &"crate_hit"
var break_cue: StringName = &"crate_break"
var paint: Color
var footprint: Vector2
var intact_visual := Node3D.new()
var light: OmniLight3D
var dependents: Array[StaticBody3D] = []
var damage_stage := 0
var rubble: MeshInstance3D
var _damage := 0.0
var _rubble_push := Vector3.ZERO


func _init() -> void:
	intact_visual.name = "Intact"
	add_child(intact_visual)
	set_physics_process(false)


func apply_crash_impact(strength: float, direction: Vector3, point: Vector3) -> StringName:
	if damage_stage == 2:
		return &""
	if strength < break_strength * MIN_IMPACT_FRACTION:
		return hit_cue
	_damage += strength
	if _damage >= break_strength:
		_collapse(direction, point)
		return break_cue
	if damage_stage == 0 and _damage >= break_strength * DAMAGE_FRACTION:
		damage_stage = 1
		_show_damage.call_deferred(1, direction, point)
	return hit_cue


func apply_cannon_hit(direction: Vector3, point: Vector3) -> StringName:
	return apply_crash_impact(CANNON_STRENGTH, direction, point)


func _collapse(direction: Vector3, point: Vector3) -> void:
	if damage_stage == 2:
		set_physics_process.call_deferred(true)
	else:
		damage_stage = 2
		_rubble_push = direction.slide(Vector3.UP).normalized()
		_show_damage.call_deferred(2, direction, point)
	for dependent in dependents:
		dependent._collapse(direction, dependent.global_position)


func _show_damage(stage: int, direction: Vector3, point: Vector3) -> void:
	if damage_stage != stage:
		return
	var push := (global_basis.inverse() * direction).slide(Vector3.UP).normalized()
	if stage == 1:
		intact_visual.rotation = Vector3(push.z * 0.12, 0.06, -push.x * 0.12)
		intact_visual.scale = Vector3(0.97, 0.94, 0.97)
		track.spawn_crash_debris(point, direction, paint, 0.24)
		return
	intact_visual.hide()
	if light != null:
		light.hide()
	for child in get_children():
		if child is CollisionShape3D:
			child.disabled = true
	set_physics_process(true)
	track.spawn_crash_debris(point, direction, paint, 0.57)


func _physics_process(_delta: float) -> void:
	set_physics_process(false)
	if damage_stage == 2:
		_build_rubble()


func _build_rubble() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(position)
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(track._material("alder_prop_colors", Color.WHITE))
	var diagonal := footprint.length()
	var count := clampi(roundi(diagonal * 0.75), 10, 24)
	var reach := footprint * 0.44
	var shard_scale := clampf(diagonal * 0.09, 0.5, 3.8)
	var shard_height := clampf(diagonal * 0.036, 0.32, 1.0)
	var floor_basis := Basis(Vector3.UP, global_basis.get_euler().y)
	var origin := global_position
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	var support := _support_height(space, ray, origin)
	for i in count:
		var angle := i * TAU / count + rng.randf_range(-0.22, 0.22)
		var scatter := Vector3(cos(angle) * reach.x, 0.0, sin(angle) * reach.y)
		var centre := origin + floor_basis * scatter * rng.randf_range(0.64, 1.0) + _rubble_push * 0.7
		var size := Vector3(rng.randf_range(0.6, 1.4) * shard_scale, rng.randf_range(shard_height * 0.35, shard_height), rng.randf_range(0.55, 1.5) * shard_scale)
		var height := _support_height(space, ray, centre)
		for proximity: float in [0.55, 0.25, 0.0]:
			if height >= support - MAX_RUBBLE_DROP:
				break
			centre = origin.lerp(centre, proximity)
			height = _support_height(space, ray, centre)
		centre.y = height + size.y * 0.5
		var tint := paint.lightened(0.23) if i % 3 == 0 else paint.darkened(rng.randf_range(0.08, 0.33))
		var pose := Transform3D(Basis(Vector3.UP, angle + 0.8).scaled_local(size), centre)
		track._prop_geometry(builder, _splinter if i % 3 == 0 else _shard, pose, tint)
	if rubble == null:
		rubble = MeshInstance3D.new()
		rubble.name = "Rubble"
		rubble.transform = global_transform.affine_inverse()
		add_child(rubble)
	rubble.mesh = builder.commit()


func _support_height(space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D, centre: Vector3) -> float:
	ray.from = centre + Vector3.UP * 0.15
	ray.to = centre + Vector3.DOWN * 128.0
	var excluded: Array[RID] = [get_rid()]
	ray.exclude = excluded
	var hit := space.intersect_ray(ray)
	while not hit.is_empty():
		if hit.collider is StaticBody3D and hit.normal.y > 0.2:
			return hit.position.y
		excluded.append(hit.rid)
		ray.exclude = excluded
		hit = space.intersect_ray(ray)
	return track.ground_height(Vector2(centre.x, centre.z))


func reset() -> void:
	_damage = 0.0
	if damage_stage == 0:
		return
	damage_stage = 0
	set_physics_process(false)
	intact_visual.transform = Transform3D.IDENTITY
	intact_visual.show()
	if light != null:
		light.show()
	if rubble != null:
		rubble.free()
		rubble = null
	for child in get_children():
		if child is CollisionShape3D:
			child.set_deferred(&"disabled", false)
