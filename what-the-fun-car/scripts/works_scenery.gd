extends "res://scripts/dispatch_scenery.gd"

const SOIL := Color("#88553d")
const SEED := Color("#e6bf65")
const LIME := Color("#7daf53")
const STEEL := Color("#46737b")
const WOOD := Color("#b98656")
const PALLET_HALF_DEPTH := 0.74
const PALLET_DECK_BOTTOM := 0.225
const RACK_DECKS := [Vector3(0, 0.65, -2.1), Vector3(0, 2.20, -2.1)]


func drain(bay: Node3D) -> Array[Node3D]:
	_part(bay, "box", Vector3(0, 0.065, -2.0), Vector3(6.0, 0.06, 2.4), TEAL)
	for z: float in [-3.25, -0.75]:
		_part(bay, "box", Vector3(0, 0.17, z), Vector3(6.2, 0.25, 0.21), STEEL)
	var mound := _part(bay, "sphere", Vector3(0.45, 0.36, -2.0), Vector3(2.4, 1.2, 2.2), SOIL)
	var bin := _node(bay, Vector3(2.55, 0.0, 0.2))
	_part(bin, "box", Vector3(0, 0.25, 0), Vector3(2.1, 0.4, 2.1), INK)
	for s: float in [-1.0, 1.0]:
		_part(bin, "box", Vector3(s, 0.73, 0), Vector3(0.16, 0.84, 2.14), GOLD)
		_part(bin, "box", Vector3(0, 0.73, s), Vector3(1.9, 0.84, 0.16), GOLD)
	var fill := _part(bin, "sphere", Vector3(0, 0.88, 0), Vector3(1.8, 1.0, 1.8), SOIL)
	fill.hide()
	return [mound, fill]


func bucket_load(parent: Node3D) -> Node3D:
	return _part(parent, "sphere", Vector3.ZERO, Vector3(0.65, 0.43, 0.6), SOIL)


func pallet(bay: Node3D, index: int) -> Node3D:
	var load_node := _node(bay, Vector3(0, 0.05, -2.0))
	for x: float in [-0.66, 0.0, 0.66]:
		_part(load_node, "box", Vector3(x, 0.12, 0), Vector3(0.18, 0.23, PALLET_HALF_DEPTH * 2.0), WOOD)
	for z in 5:
		_part(load_node, "box", Vector3(0, PALLET_DECK_BOTTOM + 0.045, z * 0.32 - 0.64), Vector3(1.84, 0.09, 0.23), WOOD)
	_part(load_node, "box", Vector3(0, 0.75, 0), Vector3(1.62, 0.86, 1.33), [CORAL, TEAL][index])
	for x: float in [-0.53, 0.53]:
		_part(load_node, "box", Vector3(x, 0.76, 0), Vector3(0.1, 0.89, 1.35), IVORY)
	var tag := _label(load_node, ["A","B"][index], Vector3(0, 0.77, 0.68), 0.009)
	tag.modulate = IVORY
	return load_node


func rack(bay: Node3D, index: int, selected_level := -1) -> Label3D:
	if selected_level < 0:
		selected_level = index
	for x: float in [-1.4, 1.4]:
		for z: float in [-3.1, -1.2]:
			_part(bay, "box", Vector3(x, 1.9, z), Vector3(0.13, 3.8, 0.15), STEEL)
	for level in 2:
		_part(bay, "box", RACK_DECKS[level] - Vector3.UP * 0.075, Vector3(2.9, 0.15, 2.0), [CORAL, TEAL][index] if selected_level == level else STEEL)
	_part(bay, "box", Vector3(0, 3.55, -2.85), Vector3(3.2, 0.67, 0.16), INK)
	return _label(bay, ["A  /  LOW", "B  /  HIGH"][index], Vector3(0, 3.55, -2.74), 0.0065)


func field(plot: Node3D, furrows: PackedInt32Array, length: int) -> void:
	_part(plot, "box", Vector3(0, 0.058, -5), Vector3(14.5, 0.075, 24.0), SOIL)
	for row in furrows:
		for col in length:
			var x := (row - 1) * 4.0
			var z := -col * 2.0
			_part(plot, "box", Vector3(x, 0.13, z), Vector3(2.35, 0.11, 1.98), WOOD)
		var number := str(row + 1)
		for end: float in [-2.0 * length, 2.0]:
			_part(plot, "box", Vector3((row - 1) * 4.0 + 1.33, 0.52, end), Vector3(0.11, 1.0, 0.12), IVORY)
			_label(plot, number, Vector3((row - 1) * 4.0 + 1.33, 1.15, end), 0.009).billboard = BaseMaterial3D.BILLBOARD_ENABLED


func seed_mark(plot: Node3D, at: Vector3, outside: bool) -> void:
	for x: float in [-0.58, 0.0, 0.58]:
		_part(plot, "sphere", Vector3(at.x + x, 0.22, at.z), Vector3(0.27, 0.31, 0.54), SEED if outside else LIME)


func relay(bay: Node3D, index: int) -> void:
	var tower := _node(bay, Vector3(-5.7, 0, -4.0))
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.6, 0.6]:
			_part(tower, "box", Vector3(x, 3.45, z), Vector3(0.14, 6.9, 0.14), IVORY)
	for level in 4:
		for side: float in [-1, 1]:
			var brace := _part(tower, "box", Vector3(0, 0.85 + level * 1.68, side * 0.6), Vector3(0.1, 2.12, 0.11), CORAL)
			brace.rotation.z = side * 0.61
	for mast in 3:
		_part(tower, "box", Vector3(0, 6.8 + 0.36 * mast, 0), Vector3(2.9 - mast * 0.55, 0.1, 0.23), STEEL)
	_part(tower, "cylinder", Vector3(0, 7.3, 0), Vector3(0.13, 1.3, 0.13), INK)
	_part(tower, "sphere", Vector3(0, 8.0, 0), Vector3.ONE * 0.36, CORAL, true)
	_label(tower, ["LINK 01", "LINK 02"][index], Vector3(0, 3.2, 0.72), 0.007)


func display_bay(bay: Node3D) -> Node3D:
	for s: float in [-1.0, 1.0]:
		_part(bay, "box", Vector3(0, 0.09, s * 3.9), Vector3(5.2, 0.035, 0.12), GOLD)
		_part(bay, "box", Vector3(s * 2.55, 0.09, 0), Vector3(0.12, 0.035, 7.9), GOLD)
		var arrow := _part(bay, "box", Vector3(s * 0.45, 0.1, -2.85), Vector3(0.18, 0.04, 1.4), IVORY)
		arrow.rotation.y = s * 0.74
	for s: float in [-1.0, 1.0]:
		var stand := _node(bay, Vector3(s * 6.2, 0, 0))
		_part(stand, "box", Vector3(0, 0.6, 0), Vector3(2.0, 1.2, 5.7), STEEL)
		_part(stand, "box", Vector3(0, 1.24, 0), Vector3(2.18, 0.12, 5.82), IVORY)
		for seat in 5:
			var z := (seat - 2) * 1.03
			_part(stand, "box", Vector3(0, 1.68, z), Vector3(0.6, 0.87, 0.52), [CORAL, TEAL, GOLD][seat % 3])
			_part(stand, "sphere", Vector3(0, 2.27, z), Vector3.ONE * 0.44, WOOD)
			_part(stand, "box", Vector3(-s * 0.34, 2.15, z), Vector3(0.34, 0.28, 0.38), INK)
	var flash := _part(bay, "sphere", Vector3(5.72, 2.2, 0), Vector3.ONE * 0.65, IVORY, true)
	flash.hide()
	return flash


func bunting(bay: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		_part(bay, "box", Vector3(side * 7.65, 0.91, 0), Vector3(0.18, 1.8, 0.18), STEEL)
		_part(bay, "box", Vector3(side * 7.65, 1.56, 0), Vector3(0.08, 0.07, 14.0), IVORY)
		for flag in 6:
			var z := -6.2 + flag * 2.1
			_pennant(bay, Vector3(side * 7.65, 1.55, z), Vector3(side * 7.65, 1.55, z + 1.1), Vector3(side * 7.65, 0.79, z + 0.55), [GOLD, TEAL, CORAL][flag % 3])


func exhibition_fence(frame: Transform3D) -> void:
	var fence := StaticBody3D.new()
	add_child(fence)
	fence.global_transform = frame
	for i in 7:
		var x := (i - 3) * 2.15
		_part(fence, "box", Vector3(x, 0.67, 0), Vector3(2.14, 0.22, 0.28), GOLD if i % 2 == 0 else IVORY)
		_part(fence, "box", Vector3(x, 1.18, 0), Vector3(2.14, 0.20, 0.28), IVORY if i % 2 == 0 else GOLD)
		_part(fence, "box", Vector3(x - 1.0, 0.63, 0), Vector3(0.16, 1.26, 0.24), INK)
	var shape := BoxShape3D.new()
	shape.size = Vector3(17.4, 1.4, 0.35)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.7
	fence.add_child(collider)
