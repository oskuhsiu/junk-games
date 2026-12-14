extends "res://scripts/dispatch_scenery.gd"

const SOIL := Color("#88553d")
const STEEL := Color("#46737b")
const WOOD := Color("#b98656")
const PALLET_HALF_DEPTH := 0.74
const PALLET_DECK_BOTTOM := 0.225
const RACK_DECKS := [Vector3(0, 0.65, -2.1), Vector3(0, 2.20, -2.1)]


func drain(bay: Node3D, side: float) -> Array[Node3D]:
	_part(bay, "box", Vector3(0, 0.065, -2.0), Vector3(6.0, 0.06, 2.4), TEAL)
	for z: float in [-3.25, -0.75]:
		_part(bay, "box", Vector3(0, 0.17, z), Vector3(6.2, 0.25, 0.21), STEEL)
	var mound := _part(bay, "sphere", Vector3(0.0, 0.36, -2.55), Vector3(2.4, 1.2, 2.2), SOIL)
	var bin := _node(bay, Vector3(side * 3.55, 0.0, 0.1))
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


func rack(bay: Node3D, index: int, selected_level: int) -> Label3D:
	for x: float in [-1.4, 1.4]:
		for z: float in [-3.1, -1.2]:
			_part(bay, "box", Vector3(x, 1.9, z), Vector3(0.13, 3.8, 0.15), STEEL)
	for level in 2:
		_part(bay, "box", RACK_DECKS[level] - Vector3.UP * 0.075, Vector3(2.9, 0.15, 2.0), [CORAL, TEAL][index] if selected_level == level else STEEL)
	_part(bay, "box", Vector3(0, 3.55, -2.85), Vector3(3.2, 0.67, 0.16), INK)
	return _label(bay, ["A  /  LOW", "B  /  HIGH"][index], Vector3(0, 3.55, -2.74), 0.0065)
