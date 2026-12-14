extends RefCounted

const GOLD := Color("f4b94e")
const LAPIS := Color("315b88")

var _track: Node3D
var _batches: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _part(kind: int, tint: Color, center: Vector3, size: Vector3, orientation := Basis.IDENTITY) -> void:
	var key := Vector2i(kind, tint.to_rgba32())
	if not _batches.has(key):
		var transforms: Array[Transform3D] = []
		_batches[key] = {
			"transforms": transforms,
			"mesh": BoxMesh.new(),
			"material": _track._material(tint.to_html(), tint)
		}
	_batches[key].transforms.append(Transform3D(orientation * Basis.from_scale(size), center))


func _beam(tint: Color, start: Vector3, end: Vector3, width: float, depth: float) -> void:
	var direction := end - start
	var orientation := Basis(Quaternion(Vector3.UP, direction.normalized()))
	_part(0, tint, (start + end) * 0.5, Vector3(width, direction.length(), depth), orientation)


func _clear_of_road(point: Vector3, margin: float) -> bool:
	return point.distance_squared_to(_track.curve.get_closest_point(point)) > margin * margin


func _label(caption: String, center: Vector3, orientation: Basis, pixel_size: float, tint: Color) -> void:
	var label := Label3D.new()
	label.text = caption
	label.font_size = 29
	label.pixel_size = pixel_size
	label.modulate = tint
	label.outline_size = 0
	label.transform = Transform3D(orientation, center)
	_track.add_child(label)
