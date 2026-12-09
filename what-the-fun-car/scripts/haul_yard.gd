extends RefCounted

const Parts = preload("res://assets/cars/rally_bodywork.gd")
const DOCK_CENTER := Vector3(3.6, 0.40, 0.0)
const DOCK_SIZE := Vector3(2.3, 0.80, 5.4)
const DOCK_HALF_SIZE := Vector2(DOCK_SIZE.x, DOCK_SIZE.z) * 0.5
const DOCK_FOOTPRINT := Rect2(Vector2(DOCK_CENTER.x, DOCK_CENTER.z) - DOCK_HALF_SIZE, DOCK_HALF_SIZE * 2.0)
const INK := Color("243b44")
const IVORY := Color("ffebca")
const RED := Color("db6748")
const TEAL := Color("438f96")
const GOLD := Color("e6af58")
const STEEL := Color("849da0")
const MARKS := ["SUN", "WAVE", "PEAK"]
const COLORS := [GOLD, TEAL, RED]


static func group(parent: Node3D, pos: Vector3) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = pos
	return node


static func mark(parent: Node3D, index: int, pos: Vector3, size: float) -> void:
	var badge := group(parent, pos)
	badge.scale = Vector3.ONE * size
	Parts.block(badge, Vector3.ZERO, Vector3(0.96, 0.68, 0.045), INK)
	var ink: Color = COLORS[index]
	match index:
		0:
			Parts.cylinder(badge, Vector3(0, 0, 0.048), 0.21, 0.06, ink, 12).rotation.x = PI / 2
		1:
			for i in 4:
				var wave := Parts.block(badge, Vector3((i - 1.5) * 0.16, 0, 0.052), Vector3(0.22, 0.09, 0.07), ink)
				wave.rotation.z = 0.54 if i % 2 == 0 else -0.54
		2:
			for side: float in [-1.0, 1.0]:
				var slope := Parts.block(badge, Vector3(side * 0.13, 0, 0.052), Vector3(0.11, 0.44, 0.07), ink)
				slope.rotation.z = side * 0.68


static func passenger(parent: Node3D, pos: Vector3, coat: Color) -> Node3D:
	var person := group(parent, pos)
	for side: float in [-1.0, 1.0]:
		Parts.block(person, Vector3(side * 0.12, 0.28, 0), Vector3(0.14, 0.56, 0.17), INK)
	Parts.block(person, Vector3(0, 0.82, 0), Vector3(0.48, 0.59, 0.27), coat)
	Parts.cylinder(person, Vector3(0, 1.30, 0), 0.17, 0.31, IVORY, 12)
	Parts.cylinder(person, Vector3(0, 1.47, 0), 0.19, 0.09, INK, 12)
	return person


static func platform(bay: Node3D) -> void:
	Parts.block(bay, Vector3(3.15, 0.11, 0), Vector3(2.5, 0.22, 8), STEEL)
	Parts.block(bay, Vector3(2.03, 0.23, 0), Vector3(0.18, 0.035, 7.9), GOLD)
	for z: float in [-2.4, 2.4]:
		Parts.block(bay, Vector3(3.9, 1.35, z), Vector3(0.12, 2.4, 0.12), TEAL)
	Parts.block(bay, Vector3(3.3, 2.58, 0), Vector3(2.1, 0.15, 5.6), TEAL)
	Parts.block(bay, Vector3(3.8, 0.65, 0), Vector3(0.65, 0.17, 2.9), IVORY)


static func dock(bay: Node3D, index: int) -> void:
	Parts.block(bay, DOCK_CENTER, DOCK_SIZE, STEEL)
	Parts.block(bay, Vector3(4.65, 1.52, -1.2), Vector3(0.17, 2.2, 0.17), INK)
	if index >= 0:
		mark(bay, index, Vector3(4.64, 2.65, -1.2), 1.8)


static func parcel(parent: Node3D, pos: Vector3, index: int) -> Node3D:
	var item := group(parent, pos)
	Parts.block(item, Vector3(0, 0.49, 0), Vector3(1.03, 0.92, 0.91), COLORS[index])
	for x: float in [-0.42, 0.42]:
		Parts.block(item, Vector3(x, 0.51, 0), Vector3(0.055, 0.97, 0.96), IVORY)
	mark(item, index, Vector3(0, 0.50, 0.47), 0.63)
	return item


static func mailbox(bay: Node3D, index: int) -> Node3D:
	var box := group(bay, Vector3(2.35, 0, 0))
	Parts.block(box, Vector3(0, 0.54, 0), Vector3(0.22, 1.08, 0.20), INK)
	Parts.block(box, Vector3(0, 1.32, 0), Vector3(0.87, 0.88, 0.63), COLORS[index])
	Parts.block(box, Vector3(-0.447, 1.48, 0), Vector3(0.045, 0.13, 0.47), INK)
	Parts.block(box, Vector3(0, 1.81, 0), Vector3(0.99, 0.14, 0.74), INK)
	mark(box, index, Vector3(0, 1.34, 0.33), 0.70)
	return box


static func postcard(parent: Node3D, index: int) -> Node3D:
	var item := group(parent, Vector3.ZERO)
	Parts.block(item, Vector3.ZERO, Vector3(0.59, 0.36, 0.05), IVORY)
	mark(item, index, Vector3(0, 0, 0.035), 0.47)
	item.hide()
	return item


static func cart(parent: Node3D, pos: Vector3, number: int = -1) -> Node3D:
	var wagon := group(parent, pos)
	Parts.block(wagon, Vector3(0, 0.38, 0), Vector3(1.55, 0.22, 2.25), TEAL)
	Parts.block(wagon, Vector3(0, 0.35, -1.46), Vector3(0.15, 0.14, 0.72), INK)
	for x: float in [-0.75, 0.75]:
		for z: float in [-0.73, 0.73]:
			Parts.cylinder(wagon, Vector3(x, 0.24, z), 0.24, 0.18, INK, 12).rotation.z = PI / 2
	if number < 0:
		return wagon
	for z: float in [-0.58, 0.42]:
		Parts.block(wagon, Vector3(-0.14, 0.80, z), Vector3(0.97, 0.64, 0.69), COLORS[number])
		Parts.block(wagon, Vector3(-0.14, 1.14, z), Vector3(0.31, 0.07, 0.12), IVORY)
	return wagon


static func refuse_bin(bay: Node3D, index: int) -> Node3D:
	var bin := group(bay, Vector3(1.50, 0, 2.9))
	var body := Parts.block(bin, Vector3(0, 0.65, 0), Vector3(0.78, 0.95, 0.68), COLORS[index])
	body.rotation.x = -0.05
	Parts.block(bin, Vector3(0, 1.15, 0), Vector3(0.88, 0.12, 0.80), INK)
	for x: float in [-0.31, 0.31]:
		Parts.cylinder(bin, Vector3(x, 0.18, 0.24), 0.17, 0.12, INK, 12).rotation.z = PI / 2
	return bin


static func hopper(bay: Node3D) -> void:
	Parts.block(bay, Vector3(3.4, 0.34, 2.2), Vector3(2.9, 0.67, 3.5), INK)
	for side: float in [-1.0, 1.0]:
		Parts.block(bay, Vector3(3.4, 1.11, 2.2 + side * 1.65), Vector3(2.9, 1.23, 0.14), TEAL)
	Parts.block(bay, Vector3(4.78, 1.1, 2.2), Vector3(0.15, 1.2, 3.4), TEAL)
