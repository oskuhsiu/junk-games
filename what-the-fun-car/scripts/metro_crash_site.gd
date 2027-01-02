extends Node3D

const City = preload("res://scripts/metro_city.gd")
const Parts = preload("res://assets/cars/rally_bodywork.gd")
const Yard = preload("res://scripts/haul_yard.gd")
const Tow = preload("res://scripts/metro_tow_duty.gd")
const SITES := City.CityLayout.CRASH_SITES
const CAPTION := "Crash scene"
const BAY_SIZE := Vector2(11.0, 11.0)

var coupe := Parts.comet(Yard.RED)
var roadside: StaticBody3D
var _lamps := Parts.material(Color("ffab27"))
var _city: City
var _clock := 0.0


func _init(city: City, bay: Node3D, behind := -11.0) -> void:
	name = "CrashSite"
	_city = city
	transform = bay.transform.translated_local(Vector3.BACK * behind)
	position.y = city.ground_height(Vector2(position.x, position.z)) + 0.04
	add_child(coupe)
	coupe.rotation.y = PI
	coupe.get_node("wheel-front-left").rotation.y = 0.72
	Parts.block(coupe, Vector3(0.0, 0.68, 1.05), Vector3(1.23, 0.075, 0.84), Yard.RED).rotation.x = -0.51
	Parts.block(coupe, Vector3(0.13, 0.20, 1.61), Vector3(1.35, 0.12, 0.13), Parts.METAL).rotation.z = -0.19
	roadside = obstacle(coupe, Tow.COUPE_SIZE)
	var pickup := Parts.pickup(Color("207780"))
	add_child(pickup)
	pickup.position = Vector3(2.38, 0.0, 0.73)
	pickup.rotation.y = -1.93
	obstacle(pickup, Vector3(1.32, 1.1, 2.85))
	_lamps.emission_enabled = true
	_lamps.emission = _lamps.albedo_color
	var lens := CylinderMesh.new()
	lens.top_radius = 0.085
	lens.bottom_radius = 0.12
	lens.height = 0.18
	lens.radial_segments = 8
	for point: Vector3 in [Vector3(-1.7, 0, 1.9), Vector3(-1.7, 0, -0.4), Vector3(-1.7, 0, -2.7), Vector3(2.1, 0, 2.4)]:
		Parts.part(self, point, City._prop_meshes["cone"], null)
		Parts.part(self, point + Vector3.UP * 1.05, lens, _lamps)
	var frame := Parts.material(Color("f44228"))
	var triangle := Vector3(0.0, 0.15, 2.35)
	Parts.block(self, triangle, Vector3(1.12, 0.09, 0.35), Parts.PETROL)
	for side: float in [-1.0, 1.0]:
		var corner := triangle + Vector3.RIGHT * side * 0.49
		Parts.rail(self, corner, triangle + Vector3.UP * 0.88, 0.105, frame)
		Parts.rail(self, corner, triangle, 0.105, frame)


static func obstacle(vehicle: Node3D, dimensions: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_mask = 0
	vehicle.add_child(body)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collider.shape = shape
	collider.position.y = dimensions.y * 0.5
	body.add_child(collider)
	return body


func _enter_tree() -> void:
	_city.actors.reserve_crash_site(self)


func _process(delta: float) -> void:
	_clock += delta
	_lamps.emission_energy_multiplier = 0.35 if _city.crash_effect_intensity <= 0.0 else 1.7 + sin(_clock * 8.0) * 1.5
