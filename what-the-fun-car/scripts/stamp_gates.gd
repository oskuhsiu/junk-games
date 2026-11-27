extends Node3D

const HALF_WIDTH := 2.4
const FRACTIONS := [0.20, 0.52, 0.77]
const LANES := [-3.2, 3.2, -3.2]
const IVORY := Color("ffe9b7")
const PETROL := Color("19353d")
const TURQUOISE := Color("43e0c6")
const VERMILION := Color("e8674e")
const STAMP_HEIGHT := 5.02
const SIGN_FONT := preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")

var offsets: PackedFloat32Array
var lane_centres: PackedFloat32Array
var centres: PackedVector3Array

var _accent: Array[StandardMaterial3D] = []
var _postmarks: Array[Node3D] = []


func setup(track: RacingTrack, placements := PackedVector2Array()) -> void:
	var ivory := _material(IVORY)
	var petrol := _material(PETROL)
	var vermilion := _material(VERMILION)
	for index in range(FRACTIONS.size()):
		var distance: float = track.track_length * FRACTIONS[index] if placements.is_empty() else placements[index].x
		var lane: float = LANES[index] if placements.is_empty() else placements[index].y
		var frame := track.sample_transform(distance)
		frame.origin += frame.basis.x * lane
		offsets.append(distance)
		lane_centres.append(lane)
		centres.append(frame.origin)

		var gate := Node3D.new()
		gate.name = "StampGate%d" % (index + 1)
		add_child(gate)
		gate.global_transform = frame

		var accent := _material(Color("42b9b3"))
		_accent.append(accent)
		for side: float in [-1.0, 1.0]:
			var x := side * (HALF_WIDTH + 0.19)
			_box(gate, Vector3(0.62, 0.24, 0.76), Vector3(x, 0.12, 0), petrol)
			_box(gate, Vector3(0.38, 6.08, 0.43), Vector3(x, 3.09, 0), ivory)
			for stripe in range(7):
				var y := 0.63 + stripe * 0.84
				_box(gate, Vector3(0.40, 0.48, 0.47), Vector3(x, y, 0), accent)
			_box(gate, Vector3(0.51, 0.35, 0.58), Vector3(x, 6.12, 0), vermilion)
			_box(gate, Vector3(0.12, 0.23, 0.13), Vector3(side * 1.45, 6.01, 0), petrol)
		_box(gate, Vector3(5.48, 0.21, 0.36), Vector3(0, 6.14, 0), petrol)
		_box(gate, Vector3(3.86, 1.79, 0.20), Vector3(0, STAMP_HEIGHT, 0), accent)
		_stamp_edge(gate, ivory)
		_label(gate, "STAMP", Vector3(-0.58, 5.72, 0.158), 44, 0.0078, PETROL)
		_label(gate, str(index + 1), Vector3(-0.60, 4.92, 0.158), 110, 0.0150, PETROL)

		var seal := TorusMesh.new()
		seal.inner_radius = 0.351
		seal.outer_radius = 0.407
		seal.rings = 16
		seal.ring_segments = 6
		var seal_instance := MeshInstance3D.new()
		seal_instance.mesh = seal
		seal_instance.material_override = petrol
		seal_instance.position = Vector3(1.13, STAMP_HEIGHT, 0.175)
		seal_instance.rotation.x = PI / 2.0
		gate.add_child(seal_instance)
		for stripe in range(3):
			_box(gate, Vector3(0.39, 0.041, 0.02), Vector3(0.71, STAMP_HEIGHT - 0.145 + stripe * 0.145, 0.16), petrol)

		var tick := Node3D.new()
		tick.visible = false
		gate.add_child(tick)
		tick.position = Vector3(1.13, STAMP_HEIGHT - 0.02, 0.19)
		_box(tick, Vector3(0.20, 0.083, 0.02), Vector3(-0.115, -0.019, 0), petrol).rotation.z = -PI / 4
		_box(tick, Vector3(0.35, 0.083, 0.02), Vector3(0.073, 0.035, 0), petrol).rotation.z = PI / 4
		_postmarks.append(tick)

		for approach in [0.0, 3.6, 7.0, 11.0]:
			var paint_frame := track.sample_transform(distance - approach)
			paint_frame.origin += paint_frame.basis.x * lane
			var paint := Node3D.new()
			gate.add_child(paint)
			paint.global_transform = paint_frame
			if approach == 0.0:
				for tile in range(8):
					var color := accent if tile % 2 == 0 else ivory
					_box(paint, Vector3(0.56, 0.012, 0.39), Vector3(-2.1 + tile * 0.60, 0.051, 0), color)
			else:
				for side: float in [-1.0, 1.0]:
					_box(paint, Vector3(1.15, 0.012, 0.22), Vector3(side * 0.5, 0.051, 0), accent).rotation.y = -side * 0.39


func mark(index: int, collected: bool) -> void:
	_accent[index].albedo_color = TURQUOISE if collected else Color("728b84")
	_postmarks[index].visible = collected


func _stamp_edge(gate: Node3D, material: Material) -> void:
	var perimeter := PackedVector2Array()
	var corners := [Vector2(-2.03, -1.0), Vector2(2.03, -1.0), Vector2(2.03, 1.0), Vector2(-2.03, 1.0)]
	for side in range(4):
		var start: Vector2 = corners[side]
		var end: Vector2 = corners[(side + 1) % 4]
		var axis := (end - start).normalized()
		var inward := Vector2(-axis.y, axis.x) * 0.077
		var teeth := 12 if side % 2 == 0 else 5
		for tooth in range(teeth):
			var edge := start.lerp(end, float(tooth) / teeth)
			var step := start.distance_to(end) / teeth
			perimeter.append(edge)
			perimeter.append(edge + axis * step * 0.34)
			perimeter.append(edge + axis * step * 0.50 + inward)
			perimeter.append(edge + axis * step * 0.66)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var triangles := Geometry2D.triangulate_polygon(perimeter)
	for index in triangles:
		surface.add_vertex(Vector3(perimeter[index].x, perimeter[index].y + STAMP_HEIGHT, 0.091))
	var edge_instance := MeshInstance3D.new()
	edge_instance.mesh = surface.commit()
	edge_instance.material_override = material
	gate.add_child(edge_instance)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	material.distance_fade_min_distance = 0.8
	material.distance_fade_max_distance = 2.0
	material.albedo_color = color
	return material


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = at
	parent.add_child(instance)
	return instance


func _label(parent: Node3D, value: String, at: Vector3, font_size: int, pixel_size: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = value
	label.font = SIGN_FONT
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.position = at
	label.modulate = color
	label.outline_size = 0
	parent.add_child(label)
