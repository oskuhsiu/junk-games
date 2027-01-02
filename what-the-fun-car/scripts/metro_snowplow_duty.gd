extends "res://scripts/metro_surface_duty.gd"

const TITLE := "Snow Shuttle"
const VARIANTS := [
	["core_e_s__south_mid", 107.0, 4],
	["core_w_s__south_w", 61.0, 3],
	["core_e_s__mid_e", 50.0, 5],
	["south_mid__ring_s_e", 75.0, 4],
]
const SHUTTLE_SECONDS := 2.4
const BANK_SECONDS := 0.35
const SNOW := Color("e9f6ff")

var _lane: Node3D
var _shuttle: Node3D
var _elapsed := 0.0


static func spawn_transform() -> Transform3D:
	return street_pose(VARIANTS[0][0], 67.0, 0.0).translated(Vector3.UP * 0.75)


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	var route: Array = VARIANTS[shift_seed % VARIANTS.size()]
	var pose := street_pose(route[0], route[1], 0.0) if district.is_empty() else district_lane()
	_lane = add_strip(pose, route[2] * 3)
	start_work(TITLE, "LOWER PLOW", "LIFT PLOW", "Push the snow off the shuttle lane")


func _build_patch(patch: Node3D) -> void:
	var ice := SphereMesh.new()
	ice.radial_segments = 10
	ice.rings = 4
	var snow := BAY_PARTS.material(SNOW)
	for side: float in [-1, 1]:
		var drift := Yard.group(patch, Vector3.ZERO)
		for i in 3:
			var lump := BAY_PARTS.part(drift, Vector3(side * (0.6 + i * 1.45), 0.1, 0), ice, snow)
			lump.scale = Vector3(2.7, 1.3 + 0.45 * sin(i + _pending.size() * 2.0), 4.6)


func _work_patch(patch: Node3D, _car: ArcadeCar) -> void:
	var bank := 5.5 if district.is_empty() else 5.2
	var width := 0.48 if district.is_empty() else 0.2
	for i in 2:
		var drift := patch.get_child(i) as Node3D
		var slide := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		slide.tween_property(drift, "position:x", -bank if i == 0 else bank, BANK_SECONDS)
		slide.tween_property(drift, "scale", Vector3(width, 1.9, 1.0), BANK_SECONDS)
	play_tool("blade_scrape")


func _finish_surface(_car: ArcadeCar) -> void:
	stop_tool()
	stage += 1
	action_label = "LIFT / TEST"
	detail = "Lift the blade to send the shuttle"
	(_track as MetroMap).clear_activity_destination(false)


func operate(car: ArcadeCar) -> void:
	if _shuttle != null:
		return
	super.operate(car)
	play_tool("blade_lower" if _deployed else "blade_lift")
	if not _pending.is_empty():
		return
	action_label = ""
	detail = "TESTING THE LANE"
	var offset := 2.3 if district.is_empty() else 3.95
	_shuttle = Yard.group(_lane, Vector3(-offset if _lane.to_local(car.global_position).x > 0 else offset, 0, 32))
	BAY_PARTS.block(_shuttle, Vector3(0, 0.69, 0), Vector3(1.78, 0.72, 3.14), Color("5bd9af"))
	BAY_PARTS.block(_shuttle, Vector3(0, 1.33, 0.15), Vector3(1.62, 0.73, 2.20), Yard.INK)
	BAY_PARTS.block(_shuttle, Vector3(0, 1.73, 0.15), Vector3(1.77, 0.13, 2.31), SNOW)
	for side: float in [-1, 1]:
		for z: float in [-0.95, 0.93]:
			BAY_PARTS.cylinder(_shuttle, Vector3(side * 0.84, 0.35, z), 0.35, 0.22, Yard.INK, 12).rotation.z = PI / 2
		BAY_PARTS.block(_shuttle, Vector3(side * 0.64, 0.78, -1.58), Vector3(0.30, 0.17, 0.06), SNOW)


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	if _shuttle == null:
		super.advance(delta, car, brake_input)
		return
	_elapsed = minf(_elapsed + delta, SHUTTLE_SECONDS)
	_shuttle.position.z = remap(maxf(_elapsed, BANK_SECONDS), BANK_SECONDS, SHUTTLE_SECONDS, 32.0, -32.0)
	completed = _elapsed >= SHUTTLE_SECONDS


func describe_work() -> String:
	return AppLocale.t("%d/%d cleared") % [work_done, work_done + _pending.size()]
