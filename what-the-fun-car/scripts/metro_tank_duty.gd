extends "res://scripts/fleet_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Building = preload("res://scripts/breakable_building.gd")
const Weapons = preload("res://scripts/flight_weapons.gd")
const CALL := ["north_ring_range_v1", "North Ring Range", "Damage two vacant buildings. Hand over."]
const RANGE_START := Vector3(122.4, 0.76, -444.0)
const HANDOVER := Vector3(160.4, 0.0, -437.5)
const HANDOVER_SIZE := Vector2(5.6, 5.6)
const TARGETS := [
	{"center": Vector2(122.4, -411.6), "caption": "Vacant Building A"},
	{"center": Vector2(160.4, -410.10), "caption": "Vacant Building B"},
]
const HITS_PER_TARGET := 2
const TARGET_ASSIGNMENTS := [[0], [1], [0, 1], [1, 0]]

var _targets: Array[Building] = []
var _signs: Array[Label3D] = []
var _hits := PackedInt32Array()
var _handover_bay: Node3D
var _weapons: Weapons
var _target_order: Array = [0, 1]


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), RANGE_START)


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	var buildings := track.get_node("CityBuildings").get_children()
	var available: Array[Building] = []
	for target: Dictionary in TARGETS:
		var center: Vector2 = target.center
		for building: Building in buildings:
			if Vector2(building.position.x, building.position.z).distance_squared_to(center) < 0.01:
				available.append(building)
				if shift_seed >= 0:
					building.reset()
				break
	assert(available.size() == TARGETS.size())
	if shift_seed >= 0:
		_target_order = TARGET_ASSIGNMENTS[shift_seed % TARGET_ASSIGNMENTS.size()]
	for index: int in _target_order:
		_targets.append(available[index])
	_hits.resize(_targets.size())
	for index in _targets.size():
		var building := _targets[index]
		var sign := Label3D.new()
		sign.text = AppLocale.t(TARGETS[_target_order[index]].caption)
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.pixel_size = 0.031
		sign.modulate = LINE_COLOR
		sign.outline_modulate = Color("163842")
		add_child(sign)
		sign.global_position = building.to_global(Vector3(0.0, 4.2, -building.size.z * 0.5 - 1.0))
		_signs.append(sign)
	_handover_bay = make_bay_at(Transform3D(Basis(Vector3.UP, PI), HANDOVER), "", HANDOVER_SIZE)
	_handover_bay.hide()
	_weapons = Weapons.new()
	_weapons.world = track
	_weapons.cannon_target_filter = _can_damage
	_weapons.cannon_resolved.connect(_on_cannon_resolved)
	add_child(_weapons)
	_show_work()


func connect_audio(audio: RaceAudio) -> void:
	_weapons.cannon_fired.connect(audio.play_cannon)
	_weapons.impact.connect(audio.play_impact)


func describe_quality(value: float) -> String:
	return "Misses  ·  %d" % value


func advance(delta: float, _car: ArcadeCar, _brake_input: float) -> void:
	var intensity := (_track as City).crash_effect_intensity
	if _weapons.effect_intensity != intensity:
		_weapons.effect_intensity = intensity
	_weapons.advance(delta)


func operate(car: ArcadeCar) -> void:
	if work_done == _targets.size():
		var offset := _handover_bay.to_local(car.global_position)
		var marked_bay := Rect2(-HANDOVER_SIZE * 0.5, HANDOVER_SIZE)
		if car.grounded and car.speed_kph < 1.0 and marked_bay.has_point(Vector2(offset.x, offset.z)):
			completed = true
			objective = "Shift complete"
			action_label = ""
			_weapons.clear()
		else:
			detail = "Stop in the marked bay"
		return
	if not car.grounded:
		detail = "Fire from the ground"
		return
	var basis := car.global_basis.orthonormalized()
	var pose := Transform3D(basis, car.work_tip_world() - basis * Weapons.CANNON_SOURCE_OFFSET)
	_weapons.collision_mask = car.collision_mask
	_weapons.exclusions = [car.get_rid()]
	_weapons.muzzle_anchor = car
	if _weapons.fire(pose, car.linear_velocity, false):
		detail = "Shot in flight"


func _can_damage(target: PhysicsBody3D) -> bool:
	var index := _targets.find(target)
	return index >= 0 and (shift_seed < 0 or index == work_done) and _hits[index] < HITS_PER_TARGET


func _on_cannon_resolved(target: PhysicsBody3D) -> void:
	if target == null:
		quality += 1.0
		detail = "Missed target · Try again"
		return
	var index := _targets.find(target)
	_hits[index] += 1
	if _hits[index] == HITS_PER_TARGET:
		work_done += 1
		stage = work_done
		_signs[index].hide()
		_show_work()
	else:
		detail = "Direct hit  ·  %d / %d" % [_hits[index], HITS_PER_TARGET]


func _show_work() -> void:
	work_text = "Targets damaged  ·  %d / %d" % [work_done, _targets.size()]
	var city := _track as City
	for index in _targets.size():
		if _hits[index] < HITS_PER_TARGET:
			set_target(_signs[index], "Aim at a vacant building", "FIRE")
			detail = "Two hits per building"
			city.set_activity_destination(Vector2(target_position.x, target_position.z), TARGETS[_target_order[index]].caption, LINE_COLOR)
			return
	_handover_bay.show()
	set_target(_handover_bay, "Hand over at the marked bay", "HAND OVER")
	detail = "Both targets damaged" if _targets.size() == 2 else "Hand over at the marked bay"
	city.set_activity_destination(Vector2(HANDOVER.x, HANDOVER.z), "Range Handover", LINE_COLOR)
