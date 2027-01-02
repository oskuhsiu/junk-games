extends "res://scripts/metro_surface_duty.gd"

const TITLE := "Rainbow Raceway"
const VARIANTS := [
	["core_e_s__south_mid", 50.0, 3],
	["south_w__south_mid", 35.0, 2],
	["core_w_s__south_w", 95.0, 3],
	["core_e_s__mid_e", 72.0, 2],
]
const PAINT := [Color("ff745c"), Color("ffbf40"), Color("fff176"), Color("72d5ac"), Color("6ec1ff"), Color("cb94ff")]
const SMOOTH_SPEED := 35


static func spawn_transform() -> Transform3D:
	return street_pose(VARIANTS[0][0], 25.0, -2.0).translated(Vector3.UP * 0.75)


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	var route: Array = VARIANTS[shift_seed % VARIANTS.size()]
	var count: int = route[2]
	for i in count:
		var pose: Transform3D
		if district.is_empty():
			pose = street_pose(route[0], route[1] + i * 25.0, -2.0 if i % 2 == 0 else 2.0)
		else:
			pose = district_lane().translated_local(Vector3(-1.3 if i % 2 == 0 else 1.3, 0, ((count - 1) * 0.5 - i) * 25.0))
		var strip := add_strip(pose, 4)
		BAY_PARTS.block(strip, Vector3(0, 0.02, 0), Vector3(8.7, 0.04, 4 * PATCH_LENGTH), Color("283241"))
		for side: float in [-1.0, 1.0]:
			for stripe in PAINT.size():
				BAY_PARTS.block(strip, Vector3(side * (2.3 + stripe * 0.33), 0.05, 0), Vector3(0.33, 0.01, 4 * PATCH_LENGTH), PAINT[stripe])
	start_work(TITLE, "DRUM ON", "DRUM OFF", "Roll at 35 km/h or less for white dashes")


func _build_patch(patch: Node3D) -> void:
	BAY_PARTS.block(patch, Vector3(0, 0.06, 0), Vector3(8.7, 0.03, PATCH_LENGTH), Color("615353"))
	for i in 5:
		var ridge := BAY_PARTS.block(patch, Vector3((i - 2) * 1.75, 0.10, 0), Vector3(0.42, 0.08, 2.5), Color("ad8572"))
		ridge.rotation.y = 0.28


func _work_patch(patch: Node3D, car: ArcadeCar) -> void:
	patch.hide()
	if car.speed_kph > SMOOTH_SPEED:
		quality += 1
	else:
		BAY_PARTS.block(patch.get_parent_node_3d(), patch.position + Vector3.UP * 0.05, Vector3(0.32, 0.01, 2.3), Color.WHITE)
	play_tool("asphalt_drum")


func describe_work() -> String:
	return AppLocale.t("%d/%d paved") % [work_done, work_done + _pending.size()]
