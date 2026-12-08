extends Node3D

signal impact(strength: float, cue: StringName)
signal cannon_fired
signal cannon_resolved(target: PhysicsBody3D)
signal bomb_dropped
signal weapon_feedback(kind: StringName, direction: Vector3, intensity: float)

const Crash = preload("res://scripts/flight_crash.gd")
const Layout = preload("res://scripts/port_alder_layout.gd")
const CANNON_SOURCE_OFFSET := Vector3.FORWARD * 0.8
const CANNON_INTERVAL := 0.075
const BOMB_INTERVAL := 0.95
const BLAST_RADIUS := 16.0
const BLAST_DURATION := 1.15
const SCORCH_LIMIT := 24
const MUZZLE_DURATION := 0.075
const SHELL_LIMIT := 32
const SHELL_LIFE := 0.85

class Projectile extends MeshInstance3D:
	var velocity: Vector3
	var life: float
	var bomb: bool

class Blast extends Node3D:
	var burst: Crash
	var ring: MeshInstance3D
	var light: OmniLight3D
	var peak_energy := 8.5
	var elapsed := 0.0

var collision_mask: int
var exclusions: Array[RID]
var world: Node3D
var muzzle_anchor: Node3D
var cannon_target_filter: Callable
var effect_intensity := 1.0:
	set(value):
		effect_intensity = value
		if is_zero_approx(value):
			_reset_muzzle_effects()
var _cooldown := 0.0
var _tracer := BoxMesh.new()
var _bomb := SphereMesh.new()
var _ring := TorusMesh.new()
var _scorch_material := StandardMaterial3D.new()
var _radius := SphereShape3D.new()
var _projectiles: Array[Projectile] = []
var _blasts: Array[Blast] = []
var _scorches: Array[MeshInstance3D] = []
var _muzzle_flash: Node3D
var _muzzle_core: MeshInstance3D
var _muzzle_core_material: StandardMaterial3D
var _muzzle_halo: MeshInstance3D
var _muzzle_halo_material: StandardMaterial3D
var _muzzle_light: OmniLight3D
var _muzzle_age := MUZZLE_DURATION
var _muzzle_duration := MUZZLE_DURATION
var _muzzle_bomb := false
var _muzzle_track_anchor := false
var _muzzle_offset := Transform3D.IDENTITY
var _shot_index := 0
var _shells: MultiMeshInstance3D
var _shell_active: Array[bool] = []
var _shell_pos := PackedVector3Array()
var _shell_vel := PackedVector3Array()
var _shell_rot := PackedVector3Array()
var _shell_spin := PackedVector3Array()
var _shell_age := PackedFloat32Array()
var _next_shell := 0


func _ready() -> void:
	_tracer.size = Vector3(0.10, 0.10, 2.4)
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color("ffcf64")
	_tracer.material = gold
	_bomb.radius = 0.30
	_bomb.height = 1.0
	_bomb.radial_segments = 10
	_bomb.rings = 4
	var casing := StandardMaterial3D.new()
	casing.albedo_color = Color("be512e")
	_bomb.material = casing
	_ring.inner_radius = 0.94
	_ring.outer_radius = 1.0
	_ring.rings = 36
	_ring.ring_segments = 6
	_scorch_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_scorch_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_scorch_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_scorch_material.vertex_color_use_as_albedo = true
	_radius.radius = BLAST_RADIUS
	_build_muzzle_nodes()


func fire(pose: Transform3D, motion: Vector3, bomb: bool) -> bool:
	if _cooldown > 0.0:
		return false
	var projectile := Projectile.new()
	projectile.bomb = bomb
	projectile.name = "Bomb" if bomb else "CannonRound"
	projectile.mesh = _bomb if bomb else _tracer
	projectile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	projectile.life = 12.0 if bomb else 1.4
	projectile.velocity = motion + (Vector3.DOWN * 8.0 if bomb else -pose.basis.z * 225.0)
	add_child(projectile, true)
	projectile.global_position = pose * (Vector3.DOWN * 0.68 if bomb else CANNON_SOURCE_OFFSET)
	_orient(projectile)
	_projectiles.append(projectile)
	_cooldown = BOMB_INTERVAL if bomb else CANNON_INTERVAL
	_trigger_muzzle_flash(pose, bomb)
	if bomb:
		bomb_dropped.emit()
		weapon_feedback.emit(&"bomb_drop", (pose.basis.y * 0.78 + pose.basis.z * 0.62).normalized(), 1.0)
	else:
		_eject_shell(pose, motion)
		cannon_fired.emit()
		weapon_feedback.emit(&"cannon", pose.basis.z, 1.0)
	return true


func advance(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_step_muzzle_flash(delta)
	_step_shells(delta)
	for index in range(_blasts.size() - 1, -1, -1):
		var blast := _blasts[index]
		blast.elapsed += delta
		if blast.elapsed >= BLAST_DURATION:
			blast.queue_free()
			_blasts.remove_at(index)
		else:
			blast.burst.set_progress(blast.elapsed / BLAST_DURATION)
			var wave := clampf(blast.elapsed / 0.48, 0.0, 1.0)
			blast.ring.scale = Vector3.ONE * lerpf(1.4, BLAST_RADIUS, wave)
			(blast.ring.material_override as StandardMaterial3D).albedo_color.a = 0.85 * (1.0 - wave)
			blast.ring.visible = wave < 1.0
			var light_t := blast.elapsed / 0.40
			blast.light.visible = light_t < 1.0 and blast.peak_energy > 0.0
			blast.light.light_energy = blast.peak_energy * pow(maxf(0.0, 1.0 - light_t), 2.0) if blast.light.visible else 0.0
	for index in range(_projectiles.size() - 1, -1, -1):
		var projectile := _projectiles[index]
		var start := projectile.global_position
		if projectile.bomb:
			projectile.velocity += Vector3.DOWN * 19.0 * delta
		var finish := start + projectile.velocity * delta
		var hit := _ray(start, finish, collision_mask, true)
		projectile.life -= delta
		if not hit.is_empty():
			if projectile.bomb:
				_detonate(hit, projectile.velocity.normalized())
			else:
				cannon_resolved.emit(_hit_with_round(hit, projectile.velocity.normalized()))
		elif projectile.life <= 0.0 and not projectile.bomb:
			cannon_resolved.emit(null)
		if projectile.life <= 0.0 or not hit.is_empty():
			projectile.queue_free()
			_projectiles.remove_at(index)
		else:
			projectile.global_position = finish
			_orient(projectile)


func clear() -> void:
	for projectile in _projectiles:
		remove_child(projectile)
		projectile.queue_free()
	for blast in _blasts:
		remove_child(blast)
		blast.queue_free()
	for scorch in _scorches:
		remove_child(scorch)
		scorch.queue_free()
	_projectiles.clear()
	_blasts.clear()
	_scorches.clear()
	_cooldown = 0.0
	_reset_muzzle_effects()


func _orient(projectile: Projectile) -> void:
	var direction := projectile.velocity.normalized()
	var up := Vector3.RIGHT if absf(direction.y) > 0.98 else Vector3.UP
	projectile.global_basis = Basis.looking_at(direction, up)
	if projectile.bomb:
		projectile.rotate_object_local(Vector3.RIGHT, PI * 0.5)


func _ray(from: Vector3, to: Vector3, mask: int, hit_inside := false) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask, exclusions)
	query.hit_from_inside = hit_inside
	return get_world_3d().direct_space_state.intersect_ray(query)


func _hit_with_round(hit: Dictionary, direction: Vector3) -> PhysicsBody3D:
	var target: PhysicsBody3D = hit.collider
	var point: Vector3 = hit.position
	var outward: Vector3 = hit.normal if hit.normal != Vector3.ZERO else -direction
	var can_damage := cannon_target_filter.is_null() or bool(cannon_target_filter.call(target))
	if can_damage and target is RigidBody3D and not target.freeze:
		target.apply_impulse(direction * 10.0, point - target.global_position)
	if can_damage and target.has_method(&"apply_cannon_hit"):
		var into_wall: Vector3 = -hit.normal if hit.normal != Vector3.ZERO else direction
		var cue: StringName = target.apply_cannon_hit(into_wall, point)
		impact.emit(2.0, cue)
		if _is_kill_cue(cue):
			weapon_feedback.emit(&"kill", outward, 0.55)
	elif can_damage and target.has_method(&"apply_crash_impact"):
		var cue: StringName = target.apply_crash_impact(10000.0, direction, point)
		impact.emit(2.0, cue)
		if _is_kill_cue(cue):
			weapon_feedback.emit(&"kill", outward, 0.55)
	else:
		if world != null and world.has_method(&"spawn_impact_feedback"):
			world.spawn_impact_feedback(point, outward, false)
		impact.emit(1.4, &"")
	return target if can_damage else null


func _detonate(hit: Dictionary, direction: Vector3) -> void:
	var origin: Vector3 = hit.position
	var normal: Vector3 = hit.normal if hit.normal != Vector3.ZERO else -direction
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _radius
	query.transform.origin = origin
	query.collision_mask = collision_mask
	query.exclude = exclusions
	var contacts: Dictionary[PhysicsBody3D, Vector3] = {}
	for overlap: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 256):
		var target: PhysicsBody3D = overlap.collider
		if target is not RigidBody3D and not target.has_method(&"apply_crash_impact"):
			continue
		var owner_id := target.shape_find_owner(overlap.shape)
		var centre := target.to_global(target.shape_owner_get_transform(owner_id).origin)
		var surface := _ray(origin + normal * 0.06, centre, collision_mask)
		var point: Vector3 = surface.position if surface.get("collider") == target else centre
		if not contacts.has(target) or origin.distance_squared_to(point) < origin.distance_squared_to(contacts[target]):
			contacts[target] = point
	contacts[hit.collider] = origin
	for target: PhysicsBody3D in contacts:
		var point := contacts[target]
		var offset := point - origin
		var force := 1.0 - smoothstep(4.0, BLAST_RADIUS, offset.length())
		var push := offset.normalized() if not offset.is_zero_approx() else direction
		if target is RigidBody3D and not target.freeze:
			var lift := (push.slide(Vector3.UP).normalized() + Vector3.UP * 0.46).normalized()
			target.apply_central_impulse(lift * minf(target.mass, 45.0) * 11.0 * force)
		if target.has_method(&"apply_crash_impact"):
			target.apply_crash_impact(235000.0 * force, push, point)
	_show_blast(origin, normal)
	if world != null and world.has_method(&"spawn_impact_feedback"):
		world.spawn_impact_feedback(origin, normal, true)
	if not hit.collider.is_in_group(&"flight_water"):
		_mark_ground(origin)
	impact.emit(18.0, &"wall_collapse")
	weapon_feedback.emit(&"blast", normal, 1.0)


func _show_blast(origin: Vector3, normal: Vector3) -> void:
	var blast := Blast.new()
	blast.name = "Blast"
	add_child(blast, true)
	blast.global_position = origin
	blast.burst = Crash.new()
	blast.add_child(blast.burst)
	blast.burst.scale = Vector3.ONE * 1.25
	blast.burst.set_progress(0.0)
	blast.ring = MeshInstance3D.new()
	blast.ring.name = "Shockwave"
	blast.ring.mesh = _ring
	blast.ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(1.0, 0.82, 0.50, 0.85)
	blast.ring.material_override = glow
	blast.add_child(blast.ring)
	blast.ring.position = normal * 0.4
	blast.ring.basis = Basis(Quaternion(Vector3.UP, normal))
	blast.light = OmniLight3D.new()
	blast.light.name = "BlastLight"
	blast.light.shadow_enabled = false
	blast.light.light_color = Color(1.0, 0.72, 0.32)
	blast.light.omni_range = 34.0
	blast.light.omni_attenuation = 1.4
	blast.peak_energy = 8.5 * effect_intensity
	blast.light.light_energy = blast.peak_energy
	blast.light.visible = blast.peak_energy > 0.0
	blast.add_child(blast.light)
	blast.light.position = normal * 1.2
	_blasts.append(blast)


func _mark_ground(origin: Vector3) -> void:
	var centre := _ground_point(origin)
	if not centre.is_finite():
		return
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(_scorch_material)
	var drawn := false
	var soot := Color(0.13, 0.07, 0.04, 0.80)
	var ash := Color(0.22, 0.12, 0.07, 0.55)
	var edge := Color(ash, 0.0)
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	for index in 18:
		var angle := TAU * index / 18.0
		var arm := Vector3(cos(angle), 0.0, sin(angle)) * (3.8 + 0.55 * sin(angle * 5.0) + 0.34 * cos(angle * 7.0))
		inner.append(_ground_point(origin + arm * 0.44))
		outer.append(_ground_point(origin + arm))
	for index in inner.size():
		var next := (index + 1) % inner.size()
		if not inner[index].is_finite() or not inner[next].is_finite():
			continue
		mesh.set_color(soot)
		mesh.add_vertex(Vector3.ZERO)
		mesh.set_color(ash)
		mesh.add_vertex(inner[index] - centre)
		mesh.add_vertex(inner[next] - centre)
		drawn = true
		if not outer[index].is_finite() or not outer[next].is_finite():
			continue
		mesh.add_vertex(inner[index] - centre)
		mesh.set_color(edge)
		mesh.add_vertex(outer[index] - centre)
		mesh.add_vertex(outer[next] - centre)
		mesh.add_vertex(outer[next] - centre)
		mesh.set_color(ash)
		mesh.add_vertex(inner[next] - centre)
		mesh.add_vertex(inner[index] - centre)
	if not drawn:
		return
	var mark := MeshInstance3D.new()
	mark.name = "ScorchMark"
	mark.mesh = mesh.commit()
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark, true)
	mark.global_position = centre
	_scorches.append(mark)
	if _scorches.size() > SCORCH_LIMIT:
		_scorches.pop_front().queue_free()


func _ground_point(origin: Vector3) -> Vector3:
	var ground := _ray(origin + Vector3.UP * 8.0, origin + Vector3.DOWN * 40.0, Layout.FLIGHT_SURFACE_MASK)
	if ground.is_empty() or not ground.collider.is_in_group(&"driving_terrain"):
		return Vector3.INF
	return ground.position + Vector3.UP * 0.10


func _build_muzzle_nodes() -> void:
	_muzzle_flash = Node3D.new()
	_muzzle_flash.name = "MuzzleFlash"
	_muzzle_flash.visible = false
	add_child(_muzzle_flash)
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.24
	core_mesh.height = 1.45
	core_mesh.radial_segments = 8
	core_mesh.rings = 4
	_muzzle_core_material = StandardMaterial3D.new()
	_muzzle_core_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_muzzle_core_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_muzzle_core_material.albedo_color = Color(1.0, 0.99, 0.84, 0.98)
	_muzzle_core = MeshInstance3D.new()
	_muzzle_core.name = "FlameCore"
	_muzzle_core.mesh = core_mesh
	_muzzle_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_core.material_override = _muzzle_core_material
	_muzzle_core.rotation.x = PI * 0.5
	_muzzle_core.position = Vector3(0.0, 0.0, -0.58)
	_muzzle_flash.add_child(_muzzle_core)
	var halo_mesh := SphereMesh.new()
	halo_mesh.radius = 0.46
	halo_mesh.height = 0.92
	halo_mesh.radial_segments = 10
	halo_mesh.rings = 5
	_muzzle_halo_material = StandardMaterial3D.new()
	_muzzle_halo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_muzzle_halo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_muzzle_halo_material.albedo_color = Color(1.0, 0.58, 0.16, 0.65)
	_muzzle_halo = MeshInstance3D.new()
	_muzzle_halo.name = "Halo"
	_muzzle_halo.mesh = halo_mesh
	_muzzle_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_halo.material_override = _muzzle_halo_material
	_muzzle_halo.position = Vector3(0.0, 0.0, -0.35)
	_muzzle_flash.add_child(_muzzle_halo)
	_muzzle_light = OmniLight3D.new()
	_muzzle_light.name = "MuzzleLight"
	_muzzle_light.shadow_enabled = false
	_muzzle_light.light_color = Color(1.0, 0.72, 0.34)
	_muzzle_light.omni_range = 13.5
	_muzzle_light.omni_attenuation = 1.5
	_muzzle_light.light_energy = 0.0
	_muzzle_light.visible = false
	_muzzle_light.position = Vector3(0.0, 0.0, -0.65)
	_muzzle_flash.add_child(_muzzle_light)
	var shell_mesh := CylinderMesh.new()
	shell_mesh.top_radius = 0.055
	shell_mesh.bottom_radius = 0.06
	shell_mesh.height = 0.28
	shell_mesh.radial_segments = 6
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("f0c258")
	brass.metallic = 0.75
	brass.roughness = 0.32
	brass.emission_enabled = true
	brass.emission = Color("ffbe44")
	brass.emission_energy_multiplier = 0.45
	shell_mesh.material = brass
	_shells = MultiMeshInstance3D.new()
	_shells.name = "ShellCasings"
	_shells.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shells.multimesh = MultiMesh.new()
	_shells.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_shells.multimesh.instance_count = SHELL_LIMIT
	_shells.multimesh.visible_instance_count = 0
	_shells.multimesh.mesh = shell_mesh
	_shells.multimesh.custom_aabb = AABB(Vector3(-400, -400, -400), Vector3(800, 800, 800))
	add_child(_shells)
	_shell_active.resize(SHELL_LIMIT)
	_shell_active.fill(false)
	_shell_pos.resize(SHELL_LIMIT)
	_shell_vel.resize(SHELL_LIMIT)
	_shell_rot.resize(SHELL_LIMIT)
	_shell_spin.resize(SHELL_LIMIT)
	_shell_age.resize(SHELL_LIMIT)


func _trigger_muzzle_flash(pose: Transform3D, bomb: bool) -> void:
	if is_zero_approx(effect_intensity) or _muzzle_flash == null:
		return
	_muzzle_bomb = bomb
	_muzzle_duration = 0.065 if bomb else MUZZLE_DURATION
	_muzzle_age = 0.0
	_shot_index += 1
	var local_mount := Vector3.DOWN * 0.68 if bomb else Vector3.FORWARD * 0.85
	var flash_pose := Transform3D(pose.basis, pose * local_mount)
	_muzzle_track_anchor = muzzle_anchor != null and pose.origin.distance_squared_to(muzzle_anchor.global_position) < 9.0
	if _muzzle_track_anchor:
		_muzzle_offset = muzzle_anchor.global_transform.affine_inverse() * flash_pose
	_muzzle_flash.global_transform = flash_pose
	_muzzle_core.rotation = Vector3(PI * 0.5, 0.0, float(_shot_index) * 1.15)
	_muzzle_flash.visible = true
	_apply_muzzle_state()


func _step_muzzle_flash(delta: float) -> void:
	if _muzzle_flash == null or not _muzzle_flash.visible:
		return
	_muzzle_age += delta
	if _muzzle_age >= _muzzle_duration:
		_muzzle_flash.visible = false
		_muzzle_light.light_energy = 0.0
		_muzzle_light.visible = false
		return
	if _muzzle_track_anchor and is_instance_valid(muzzle_anchor):
		_muzzle_flash.global_transform = muzzle_anchor.global_transform * _muzzle_offset
	_apply_muzzle_state()


func _apply_muzzle_state() -> void:
	var core_life := 0.042
	if _muzzle_bomb:
		_muzzle_core.visible = false
		var halo_t := clampf(_muzzle_age / _muzzle_duration, 0.0, 1.0)
		_muzzle_halo.visible = true
		_muzzle_halo.scale = Vector3.ONE * lerpf(0.55, 1.45, halo_t)
		_muzzle_halo_material.albedo_color.a = 0.42 * (1.0 - halo_t)
		_muzzle_light.visible = true
		_muzzle_light.light_energy = 2.4 * effect_intensity * pow(1.0 - halo_t, 2.0)
		return
	var core_t := _muzzle_age / core_life
	_muzzle_core.visible = core_t < 1.0
	if _muzzle_core.visible:
		var swell := 1.0 + 0.35 * sin(minf(core_t * 2.0, 1.0) * PI * 0.5)
		var fade := 1.0 - smoothstep(0.45, 1.0, core_t)
		_muzzle_core.scale = Vector3(swell * (0.7 + 0.3 * fade), swell * (0.8 + 0.45 * fade), swell)
		_muzzle_core_material.albedo_color.a = 0.98 * fade
	var halo_t := clampf((_muzzle_age - 0.008) / maxf(0.001, _muzzle_duration - 0.008), 0.0, 1.0)
	_muzzle_halo.visible = _muzzle_age >= 0.004 and halo_t < 1.0
	if _muzzle_halo.visible:
		_muzzle_halo.scale = Vector3.ONE * lerpf(0.42, 2.15, halo_t)
		_muzzle_halo_material.albedo_color.a = 0.65 * (1.0 - halo_t * halo_t)
	var light_t := clampf(_muzzle_age / _muzzle_duration, 0.0, 1.0)
	_muzzle_light.visible = light_t < 1.0 and effect_intensity > 0.0
	_muzzle_light.light_energy = 5.4 * effect_intensity * pow(1.0 - light_t, 2.0)


func _eject_shell(pose: Transform3D, motion: Vector3) -> void:
	if is_zero_approx(effect_intensity) or _shells == null:
		return
	var slot := _next_shell
	_next_shell = (_next_shell + 1) % SHELL_LIMIT
	_shell_active[slot] = true
	_shell_age[slot] = 0.0
	_shell_pos[slot] = pose * Vector3(0.55, -0.12, -0.25)
	var jitter := float((_shot_index * 37) % 11) / 10.0
	var local_eject := Vector3(lerpf(5.2, 7.6, jitter), lerpf(1.6, 3.2, 1.0 - jitter), lerpf(1.8, 3.8, jitter))
	_shell_vel[slot] = motion + pose.basis * local_eject
	_shell_rot[slot] = Vector3(jitter * TAU, float(_shot_index), jitter * 3.0)
	_shell_spin[slot] = Vector3(lerpf(14.0, 22.0, jitter), lerpf(-16.0, 16.0, jitter), lerpf(12.0, 24.0, 1.0 - jitter))
	_sync_shells()


func _step_shells(delta: float) -> void:
	if _shells == null:
		return
	var any_active := false
	for i in SHELL_LIMIT:
		if not _shell_active[i]:
			continue
		_shell_age[i] += delta
		if _shell_age[i] >= SHELL_LIFE:
			_shell_active[i] = false
			continue
		_shell_vel[i] += Vector3.DOWN * 22.0 * delta
		_shell_pos[i] += _shell_vel[i] * delta
		_shell_rot[i] += _shell_spin[i] * delta
		any_active = true
	if any_active or _shells.multimesh.visible_instance_count > 0:
		_sync_shells()


func _sync_shells() -> void:
	var visible_count := 0
	for i in SHELL_LIMIT:
		if not _shell_active[i]:
			continue
		var fade := 1.0 - smoothstep(SHELL_LIFE * 0.72, SHELL_LIFE, _shell_age[i])
		var basis := Basis.from_euler(_shell_rot[i]).scaled_local(Vector3.ONE * fade)
		_shells.multimesh.set_instance_transform(visible_count, Transform3D(basis, _shell_pos[i]))
		visible_count += 1
	_shells.multimesh.visible_instance_count = visible_count


func _reset_muzzle_effects() -> void:
	_muzzle_age = _muzzle_duration
	if _muzzle_flash != null:
		_muzzle_flash.visible = false
	if _muzzle_light != null:
		_muzzle_light.light_energy = 0.0
		_muzzle_light.visible = false
	for i in _shell_active.size():
		_shell_active[i] = false
	if _shells != null:
		_shells.multimesh.visible_instance_count = 0


func _is_kill_cue(cue: StringName) -> bool:
	var text := String(cue)
	return text.ends_with("_break") or cue == &"wall_collapse"
