extends "res://scripts/road_trial.gd"

const CENTER := Vector3(224, 4, -16)
const HALF := Vector2(31, 25)

var perimeter := Curve3D.new()


func build_yard() -> void:
	var pad := Parts.block(self, CENTER - Vector3.UP * 0.25, Vector3(HALF.x * 2, 0.5, HALF.y * 2), Color("55666b"))
	pad.create_trimesh_collision()
	for side: float in [-1, 1]:
		Parts.block(self, CENTER + Vector3(side * HALF.x, 0.7, 0), Vector3(0.6, 1.4, HALF.y * 2), TEAL).create_trimesh_collision()
		Parts.block(self, CENTER + Vector3(0, 0.7, side * HALF.y), Vector3(HALF.x * 2, 1.4, 0.6), TEAL).create_trimesh_collision()
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		perimeter.add_point(CENTER + Vector3(corner.x * HALF.x, 0, corner.y * HALF.y))
	perimeter.closed = true
