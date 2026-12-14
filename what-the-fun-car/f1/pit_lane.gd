extends RefCounted

const ENTRY := -395.0
const EXIT := 390.0
const LIMIT_IN := -190.0
const LIMIT_OUT := 170.0
const LIMIT := 80.0 / 3.6
const LANE := 12.3
const BOX := 16.4
const DIVIDER := 9.3
const STALLS := [-96.0, -38.0, 33.0, 91.0]


static func offset(metres: float, length: float) -> float:
	return wrapf(metres, -length * 0.5, length * 0.5)


static func contains(at: float, lateral: float) -> bool:
	return at > ENTRY and at < EXIT and lateral > DIVIDER and lateral < 19.0


static func route(at: float, id: int) -> float:
	var branch := smoothstep(ENTRY, LIMIT_IN - 30, at) * (1.0 - smoothstep(LIMIT_OUT + 30, EXIT, at))
	var stop := 1.0 - smoothstep(4.0, 29.0, absf(at - STALLS[id]))
	return lerpf(LANE * branch, BOX, stop)


static func build(track: RacingTrack) -> void:
	var yellow := track._material("pit", Color("ffbf25"))
	var white := track._material("paint", Color("fff9e7"))
	var wall := track._material("wall", Color("192f42"))
	var divider := track._box("PitWall", Vector3(0.42, 1.18, LIMIT_OUT - LIMIT_IN),
		Vector3(DIVIDER, 0.57, -(LIMIT_OUT + LIMIT_IN) * 0.5), wall)
	divider.create_trimesh_collision()
	track._box("Cap", Vector3(0.48, 0.09, LIMIT_OUT - LIMIT_IN), divider.position + Vector3.UP * 0.6, yellow)
	for at in [LIMIT_IN, LIMIT_OUT]:
		track._box("Limit", Vector3(9.4, 0.02, 0.42), Vector3(14.2, 0, -at), yellow)
		var marker := Vector3(14.3, 4.5, -at)
		track._box("PitBridge", Vector3(12.0, 1.5, 0.22), marker, wall)
		track._box("Post", Vector3(0.36, 4.5, 0.36), Vector3(20, 2.25, -at), wall)
		track._sign(Transform3D(Basis.IDENTITY, marker), "PIT   /   80" if at < 0 else "EXIT", 0.012, Color.WHITE)
	for i in STALLS.size():
		var center := Vector3(BOX, 0, -STALLS[i])
		for side in [-1, 1]:
			track._box("Bay", Vector3(0.15, 0.02, 7.5), center + Vector3.RIGHT * 1.55 * side, white)
		track._box("Stop", Vector3(3.1, 0.02, 0.35), center + Vector3.FORWARD * 3.0, yellow)
		var sign_pos := center + Vector3(0, 3.5, -4)
		track._box("Crew", Vector3(8, 1.4, 0.25), sign_pos + Vector3.RIGHT * 2, wall)
		track._box("Post", Vector3(0.4, 3.5, 0.4), sign_pos + Vector3(3.6, -1.75, 0), wall)
		track._sign(Transform3D(Basis.IDENTITY, sign_pos), "0%d" % (i + 1), 0.012, Color.WHITE)
	track._box("Timing", Vector3(9.0, 0.02, 0.33), Vector3(14.0, 0, 0), white)
