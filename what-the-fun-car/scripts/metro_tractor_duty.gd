extends "res://scripts/metro_surface_duty.gd"

const TITLE := "Bloom Festival"
const VARIANTS := [
	[Vector2(9.5, -16), 0.0],
	[Vector2(19.5, 3), PI],
	[Vector2(-23, 15), -PI * 0.5],
	[Vector2(-7, -29), PI * 0.5],
]
const FLOWERS := [Color("f66172"), Color("ffbe40"), Color("c492ff"), Color("ff93d2")]

var _petals: int


static func spawn_transform() -> Transform3D:
	var center := MetroCityRoads.PARK_CENTER
	return Transform3D(Basis.IDENTITY, Vector3(center.x + 9.5, 0.85, center.y + 1))


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	_petals = shift_seed % VARIANTS.size()
	if district.is_empty():
		var plot: Array = VARIANTS[_petals]
		var point: Vector2 = MetroCityRoads.PARK_CENTER + plot[0]
		var pose := Transform3D(Basis(Vector3.UP, plot[1]), Vector3(point.x, 0.1, point.y))
		add_strip(pose, 4)
		add_strip(pose.translated_local(Vector3.RIGHT * 10.0), 4)
		_navigation_area = Rect2(MetroCityRoads.PARK_CENTER - MetroCityRoads.PARK_RADII, MetroCityRoads.PARK_RADII * 2)
	else:
		var lane := district_lane()
		add_strip(lane.translated_local(Vector3.BACK * 14.0), 4)
		add_strip(lane.translated_local(Vector3.FORWARD * 14.0), 4)
	start_work(TITLE, "LOWER DRILL", "LIFT DRILL", "Sow both beds · Lift to change color")


func operate(car: ArcadeCar) -> void:
	super.operate(car)
	if not _deployed:
		_petals = (_petals + 1) % FLOWERS.size()


func _build_patch(patch: Node3D) -> void:
	BAY_PARTS.block(patch, Vector3(0, 0.015, 0), Vector3(8.6, 0.03, PATCH_LENGTH), Color("81513c"))
	for side: float in [-1, 1]:
		BAY_PARTS.block(patch, Vector3(side * 2.2, 0.055, 0), Vector3(1.05, 0.05, PATCH_LENGTH), Color("ad7347"))


func _work_patch(patch: Node3D, _car: ArcadeCar) -> void:
	for side: float in [-1, 1]:
		for i in 3:
			var flower := Yard.group(patch, Vector3(side * (2.2 + 0.28 * sin(i * 2.3)), 0.07, (i - 1) * 1.28))
			BAY_PARTS.cylinder(flower, Vector3(0, 0.48, 0), 0.08, 0.96, Color("3f9254"), 6)
			for sign_x: float in [-1, 1]:
				BAY_PARTS.block(flower, Vector3(sign_x * 0.26, 0.47, 0), Vector3(0.56, 0.12, 0.24), Color("8fce55")).rotation.z = sign_x * 0.38
			BAY_PARTS.cylinder(flower, Vector3(0, 1.0, 0), 0.58, 0.32, FLOWERS[_petals], 8)
			BAY_PARTS.cylinder(flower, Vector3(0, 1.2, 0), 0.26, 0.13, Color("fff2a1"), 8)
	play_tool("seed_meter")


func describe_work() -> String:
	return AppLocale.t("%d/%d planted") % [work_done, work_done + _pending.size()]
