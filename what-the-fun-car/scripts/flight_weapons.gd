extends Node3D

signal impact(strength: float, cue: StringName)
signal cannon_fired

const Crash = preload("res://scripts/flight_crash.gd")
const Building = preload("res://scripts/breakable_building.gd")
const Layout = preload("res://scripts/port_alder_layout.gd")
const CANNON_INTERVAL := 0.075
const BOMB_INTERVAL := 0.95
const BLAST_RADIUS := 16.0
const BLAST_DURATION := 1.15
const SCORCH_LIMIT := 24

class Projectile extends MeshInstance3D:
	var velocity: Vector3
	var life: float
	var bomb: bool

class Blast extends Node3D:
	var burst: Crash
	var ring: MeshInstance3D
	var elapsed := 0.0

var collision_mask: int
var exclusions: Array[RID]
var _cooldown := 0.0
var _tracer := BoxMesh.new()
var _bomb := SphereMesh.new()
var _ring := TorusMesh.new()
var _scorch_material := StandardMaterial3D.new()
var _radius := SphereShape3D.new()
var _projectiles: Array[Projectile] = []
var _blasts: Array[Blast] = []
var _scorches: Array[MeshInstance3D] = []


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


func fire(pose: Transform3D, motion: Vector3, bomb: bool) -> void:
	if _cooldown > 0.0:
		return
	var projectile := Projectile.new()
	projectile.bomb = bomb
	projectile.name = "Bomb" if bomb else "CannonRound"
	projectile.mesh = _bomb if bomb else _tracer
	projectile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	projectile.life = 12.0 if bomb else 1.4
	projectile.velocity = motion + (Vector3.DOWN * 8.0 if bomb else -pose.basis.z * 225.0)
	add_child(projectile, true)
	projectile.global_position = pose * (Vector3.DOWN * 0.68 if bomb else Vector3.FORWARD * 0.8)
	_orient(projectile)
	_projectiles.append(projectile)
	_cooldown = BOMB_INTERVAL if bomb else CANNON_INTERVAL
	if not bomb:
		cannon_fired.emit()


func advance(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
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
				_hit_with_round(hit, projectile.velocity.normalized())
		if projectile.life <= 0.0 or not hit.is_empty():
			projectile.queue_free()
			_projectiles.remove_at(index)
		else:
			projectile.global_position = finish
			_orient(projectile)


func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_projectiles.clear()
	_blasts.clear()
	_scorches.clear()
	_cooldown = 0.0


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


func _hit_with_round(hit: Dictionary, direction: Vector3) -> void:
	var target: PhysicsBody3D = hit.collider
	var point: Vector3 = hit.position
	if target is RigidBody3D and not target.freeze:
		target.apply_impulse(direction * 10.0, point - target.global_position)
	if target is Building:
		var into_wall: Vector3 = -hit.normal if hit.normal != Vector3.ZERO else direction
		impact.emit(2.0, target.apply_cannon_hit(into_wall, point))
	elif target.has_method(&"apply_crash_impact"):
		impact.emit(2.0, target.apply_crash_impact(10000.0, direction, point))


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
	if not hit.collider.is_in_group(&"flight_water"):
		_mark_ground(origin)
	impact.emit(18.0, &"wall_collapse")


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
