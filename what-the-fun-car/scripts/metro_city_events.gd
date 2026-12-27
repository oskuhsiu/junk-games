extends Node3D

const Actors = preload("res://scripts/metro_city_actors.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Scenery = preload("res://scripts/metro_city_scenery.gd")
const Parts = preload("res://assets/cars/rally_bodywork.gd")
const SAIL_COLORS := [Color("ef6044"), Color("13b9b6"), Color("ffba32")]
const LANTERN_COLORS := [Color("ff4b36"), Color("ffad28"), Color("ed4672")]


class StreetEvent extends Node3D:
	var radius: float
	var duration: float
	var elapsed := 0.0

	func _init(title: String, center: Vector2, radius_m: float, seconds: float) -> void:
		name = title
		position = Vector3(center.x, 0, center.y)
		radius = radius_m
		duration = seconds
		hide()

	func reset() -> void:
		elapsed = 0.0
		hide()

	func advance(player_pos: Vector3, delta: float) -> bool:
		var distance := player_pos.distance_to(position)
		if distance > radius + 20.0:
			reset()
		elif elapsed > 0.0 or distance <= radius:
			elapsed = minf(duration, elapsed + delta)
			visible = elapsed > 0.0 and elapsed < duration
		return visible


var _regatta := StreetEvent.new("HarborRegatta", Roads.NODE_POSITIONS.harbor_pier, 90.0, 24.0)
var _festival := StreetEvent.new("LanternFestival", Roads.CIVIC_CENTER, 82.0, 22.0)
var _boats: Array[Node3D] = []
var _dancers: Array[Dictionary] = []
var _lanterns: Array[Node3D] = []


func _init(actors: Actors) -> void:
	name = "MetroCityEvents"
	add_child(_regatta)
	_regatta.rotation.y = Roads.COAST_TANGENTS[2].angle_to(Vector2.DOWN)
	for color: Color in SAIL_COLORS:
		_build_boat(color)
	add_child(_festival)
	_build_festival(actors)


func reset() -> void:
	_regatta.reset()
	_festival.reset()


func advance(player_pos: Vector3, delta: float) -> void:
	if _regatta.advance(player_pos, delta):
		_sail(_regatta.elapsed)
	if _festival.advance(player_pos, delta):
		_release_lanterns(_festival.elapsed)


func _build_boat(color: Color) -> void:
	var boat := Node3D.new()
	boat.name = "Sailboat%d" % (_boats.size() + 1)
	_regatta.add_child(boat)
	_boats.append(boat)
	for side: float in [-1.0, 1.0]:
		var wake := Parts.block(boat, Vector3(side * 3.4, 0.08, 7.4), Vector3(0.6, 0.06, 16), Color("c6f6ee"))
		wake.rotation.y = side * 0.32
	var hull := CylinderMesh.new()
	hull.bottom_radius = 0.54
	hull.top_radius = 1.0
	hull.height = 2.1
	hull.radial_segments = 12
	hull.rings = 0
	var yacht := Parts.part(boat, Vector3.UP * 0.45, hull, Parts.material(color))
	yacht.scale = Vector3(2.7, 1, 7.8)
	Parts.cylinder(boat, Vector3.UP * 1.52, 1.0, 0.22, Scenery.CREAM, 12).scale = Vector3(2.8, 1, 7.9)
	Parts.block(boat, Vector3(0, 2.0, 2.4), Vector3(3.15, 1.0, 4.4), Scenery.CREAM)
	Parts.block(boat, Vector3(0, 2.13, 2.4), Vector3(3.2, 0.44, 4.45), Scenery.GLASS)
	Parts.cylinder(boat, Vector3(0, 9.6, -1), 0.12, 16.0, Scenery.CREAM, 8)
	var silk := Parts.material(color)
	var stripe := Parts.material(Scenery.CREAM)
	for fabric: StandardMaterial3D in [silk, stripe]:
		fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side: float in [-1.0, 1.0]:
		var tack := Vector3(0, 3.1, -1.0 + side * 0.28)
		var clew := tack + Vector3(-1.3, 0, 7.5) if side > 0 else tack + Vector3(-0.8, 0, -5.6)
		var head := tack + Vector3.UP * (13.2 if side > 0 else 10.7)
		for band in 4:
			var a := band * 0.24
			var b := a + 0.24
			var white := band == 1 if side > 0 else band != 2
			Parts.panel(boat, tack.lerp(head, a), clew.lerp(head, a), clew.lerp(head, b),
				tack.lerp(head, b), Vector3.LEFT, stripe if white else silk)
	Parts.block(boat, Vector3(0, 17.0, 0.42), Vector3(0.08, 1.1, 2.8), color)


func _sail(time: float) -> void:
	for i in _boats.size():
		var boat := _boats[i]
		var swell := sin(time * 1.7 + i * 2.1)
		boat.position = Vector3(86.0 + 11.0 * i + 1.5 * swell, 0, 75 + i * 29 - time * 13.0)
		boat.rotation.z = 0.01 * swell


func _build_festival(actors: Actors) -> void:
	var trousers := Parts.material(Scenery.INK)
	var hair := Parts.material(Scenery.CHARCOAL)
	for i in 12:
		var color: Color = LANTERN_COLORS[i % LANTERN_COLORS.size()]
		var skin := Parts.material(Actors.SKIN_COLORS[i % Actors.SKIN_COLORS.size()])
		var dancer := actors.make_pedestrian_figure(_festival, "Dancer%d" % i, trousers, Parts.material(color), skin, hair)
		_dancers.append(dancer)
		var lantern := Node3D.new()
		lantern.name = "SkyLantern%d" % i
		_festival.add_child(lantern)
		_lanterns.append(lantern)
		var paper := Parts.cylinder(lantern, Vector3.ZERO, 0.78, 1.6, color, 8)
		var glow := paper.material_override as StandardMaterial3D
		glow.emission_enabled = true
		glow.emission = color
		glow.emission_energy_multiplier = 0.6
		for y: float in [-0.76, 0.76]:
			Parts.cylinder(lantern, Vector3.UP * y, 0.81, 0.11, Color("ffe295"), 8)
		Parts.cylinder(lantern, Vector3.DOWN * 0.93, 0.36, 0.22, Color("ffd359"), 8)


func _release_lanterns(time: float) -> void:
	for i in _dancers.size():
		var dancer := _dancers[i]
		var angle := TAU * i / _dancers.size() + time * 0.085
		var step := sin(7.0 * time + i)
		dancer.node.position = Vector3(cos(angle) * 28.5, 0.13 + absf(step) * 0.08, sin(angle) * 28.5)
		dancer.node.rotation.y = PI - angle
		dancer.left_leg.rotation.x = step * 0.55
		dancer.right_leg.rotation.x = -step * 0.55
		var flight := maxf(0.0, time - 1.5 - i % 4 * 1.6)
		dancer.right_arm.rotation.z = 2.64 + 0.39 * sin(4.0 * flight)
		dancer.left_arm.rotation.z = -dancer.right_arm.rotation.z
		var lantern := _lanterns[i]
		var launch := angle - flight * 0.085
		var wind := sin(flight * 0.8 + i) * minf(2.0, flight)
		lantern.position = Vector3(cos(launch) * 28.5 + wind, 2.65 + flight * 2.4, sin(launch) * 28.5 - flight * 0.6)
		lantern.rotation.z = step * 0.06
		lantern.scale = Vector3.ONE * maxf(0.01, 1.0 - smoothstep(10.0, 15.0, flight))
