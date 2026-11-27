extends RefCounted

const BOUNDS := Rect2(-600, -450, 1200, 900)
const SPAWN := Vector3(3, 0.76, 65)
const AIRFIELD_SPAWN := Vector3(-199, 0.76, -339)
const RUNWAY := Rect2(-232, -357, 512, 36)
const FLIGHT_SURFACE_MASK := 2
const AIRFIELD_APRON := Rect2(-9, -311, 108, 33)
const MARKET_SIGN := Vector3(12.8, 0, 12.4)
const REPAIR_BAY := Rect2(14.0, -24.0, 7.0, 10.0)
const CRASHABLE_FARMHOUSE_POINT := Vector2(-279, 33)
const AIRFIELD_ACCESS := [Vector2(0, -339), Vector2(0, -265)]
const AIRFIELD_MAP_LINES := [
	[Vector2(-232, -339), Vector2(280, -339)],
	AIRFIELD_ACCESS,
	[Vector2(0, -295), Vector2(66, -295)]
]
const SHORE := [
	Vector2(-600, 48), Vector2(-582, -152), Vector2(-537, -277), Vector2(-433, -354),
	Vector2(-338, -407), Vector2(-209, -391), Vector2(-67, -445), Vector2(77, -450),
	Vector2(207, -390), Vector2(317, -371), Vector2(456, -323), Vector2(505, -253),
	Vector2(513, -148), Vector2(556, -78), Vector2(600, -47), Vector2(557, 35),
	Vector2(496, 91), Vector2(472, 161), Vector2(399, 224), Vector2(327, 259),
	Vector2(258, 267), Vector2(180, 314), Vector2(104, 356), Vector2(16, 417),
	Vector2(-62, 450), Vector2(-142, 388), Vector2(-251, 354), Vector2(-379, 345),
	Vector2(-484, 306), Vector2(-553, 219)
]
const STREETS := [
	[Vector2(0, 305), Vector2(0, 160), Vector2(0, 88), Vector2(0, 0), Vector2(0, -87), Vector2(0, -178), Vector2(0, -265)],
	[Vector2(-452, 54), Vector2(-388, 28), Vector2(-304, 0), Vector2(-222, 0), Vector2(-140, 0), Vector2(-74, 0), Vector2(0, 0), Vector2(76, 0), Vector2(154, 0), Vector2(239, 0), Vector2(327, 0), Vector2(420, 0), Vector2(480, -32)],
	[Vector2(-304, 100), Vector2(-222, 88), Vector2(-140, 88), Vector2(-74, 88), Vector2(0, 88), Vector2(76, 88), Vector2(154, 88), Vector2(239, 118), Vector2(327, 118), Vector2(420, 109)],
	[Vector2(-304, -145), Vector2(-222, -119), Vector2(-140, -87), Vector2(-74, -87), Vector2(0, -87), Vector2(76, -87), Vector2(154, -87), Vector2(239, -108), Vector2(327, -108), Vector2(420, -108)],
	[Vector2(-74, 160), Vector2(-74, 88), Vector2(-74, 0), Vector2(-74, -87), Vector2(-74, -178)],
	[Vector2(76, 160), Vector2(76, 88), Vector2(76, 0), Vector2(76, -87), Vector2(76, -178)],
	[Vector2(-140, 160), Vector2(-140, 88), Vector2(-140, 0), Vector2(-140, -87), Vector2(-140, -178)],
	[Vector2(154, 160), Vector2(154, 88), Vector2(154, 0), Vector2(154, -87), Vector2(154, -178)],
	[Vector2(239, 210), Vector2(239, 118), Vector2(239, 0), Vector2(239, -108), Vector2(239, -178)],
	[Vector2(327, 200), Vector2(327, 118), Vector2(327, 0), Vector2(327, -108), Vector2(327, -213), Vector2(327, -265)],
	[Vector2(0, 305), Vector2(90, 290), Vector2(154, 245), Vector2(239, 210), Vector2(327, 200), Vector2(388, 163), Vector2(420, 109), Vector2(446, 62), Vector2(480, -32), Vector2(472, -94), Vector2(420, -108), Vector2(420, -202), Vector2(375, -251), Vector2(327, -265), Vector2(239, -263), Vector2(154, -265), Vector2(76, -265), Vector2(0, -265)],
	[Vector2(-410, -235), Vector2(-304, -220), Vector2(-222, -193), Vector2(-140, -178), Vector2(-74, -178), Vector2(0, -178), Vector2(76, -178), Vector2(154, -178), Vector2(239, -178), Vector2(327, -213), Vector2(420, -202)],
	[Vector2(-304, 213), Vector2(-222, 180), Vector2(-140, 160), Vector2(-74, 160), Vector2(0, 160), Vector2(76, 160), Vector2(154, 160), Vector2(239, 210)],
	[Vector2(-304, -220), Vector2(-304, -145), Vector2(-304, 0), Vector2(-304, 100), Vector2(-304, 213), Vector2(-337, 257), Vector2(-401, 274), Vector2(-466, 227), Vector2(-490, 148), Vector2(-452, 54), Vector2(-480, -31), Vector2(-493, -128), Vector2(-467, -192), Vector2(-410, -235), Vector2(-363, -285), Vector2(-300, -303), Vector2(-185, -292), Vector2(-85, -265), Vector2(0, -265)],
	[Vector2(-222, -193), Vector2(-222, -119), Vector2(-222, 0), Vector2(-222, 88), Vector2(-222, 180)],
	[Vector2(-304, 213), Vector2(-248, 264), Vector2(-177, 290), Vector2(-80, 315), Vector2(0, 305)],
	[Vector2(420, 109), Vector2(420, 0), Vector2(420, -108)]
]
const STREET_WIDTHS := [18.0, 19.0, 14.0, 14.0, 11.0, 11.0, 12.0, 12.0, 15.0, 15.0, 14.0, 12.0, 12.0, 10.0, 10.0, 10.0, 13.0]
const LANE_OFFSETS := [0.47, 0.66, 0.55, 0.80, 0.60]
const STREET_CARGO := {
	"Market Square": ["sign", "crate", "cone", "crate", "tire", "sign", "drum", "cone", "crate"],
	"Orchard Lane": ["crate", "cone", "crate", "tire", "sign", "crate", "drum", "tire", "crate"],
	"Cannery Row": ["drum", "crate", "drum", "tire", "cone", "drum", "crate", "cone", "sign"]
}


static func street_width(index: int) -> float:
	return STREET_WIDTHS[index]


static func district(point: Vector2) -> String:
	if RUNWAY.grow(5.0).has_point(point) or AIRFIELD_APRON.grow(3.0).has_point(point) or Rect2(-11, -321, 22, 46).has_point(point):
		return "Alder Airfield"
	if point.x < -164:
		return "Orchard Lane"
	if point.x > 172:
		return "Cannery Row"
	return "Market Square"


static func _lot(kind: String, x: float, z: float, size: Vector3, yaw: float, variant: int) -> Dictionary:
	return {"kind": kind, "point": Vector2(x, z), "size": size, "yaw": yaw, "variant": variant}


static func lots() -> Array[Dictionary]:
	var buildings: Array[Dictionary] = [
		_lot("market_hall", -31, -31, Vector3(27, 11, 18), 0, 0),
		_lot("water_tower", 277, -55, Vector3(20, 26, 20), 0, 0),
		_lot("grain_silo", -347, 78, Vector3(16, 17, 11), PI * 0.5, 0),
		_lot("barn", -340, 112, Vector3(23, 8, 14), PI * 0.5, 1),
		_lot("barn", -363, -176, Vector3(25, 8, 17), 0.25, 2),
		_lot("barn", -183, 218, Vector3(19, 8, 14), PI, 3)
	]
	var serial := 0
	var market_street := {-19: [-148, -62, 21, 42, 64, 114, 137], 19: [-148, -126, -62, -40, 21, 42, 64, 114]}
	for x: int in market_street:
		for z: int in market_street[x]:
			var kind := "home" if absi(z) > 100 else "shop"
			var size := Vector3(11 + serial % 4, 5.5 + (serial % 3) * 1.8, 9 + serial % 3)
			buildings.append(_lot(kind, x, z, size, -signf(x) * PI * 0.5, serial))
			serial += 1
	var cross_streets := {-112: [-69, -18, 18, 69, 105], -46: [-105, -69, 18, 105], 47: [-105, -69, -18, 18, 69, 105], 110: [-105, -69, -18, 69]}
	for x: int in cross_streets:
		for z: int in cross_streets[x]:
			var yaw := PI if z == -69 or z == 18 or z == 105 else 0.0
			var kind := "home" if absi(x) > 100 and absi(z) > 60 else "shop"
			buildings.append(_lot(kind, x, z, Vector3(14 + serial % 5, 6 + serial % 4, 10 + serial % 4), yaw, serial))
			serial += 1
	var cottages := {-111: [139, 189], -44: [-153, 189], 46: [-153, 139], 110: [-153, 189]}
	for x: int in cottages:
		for z: int in cottages[x]:
			buildings.append(_lot("home", x, z, Vector3(11, 5 + serial % 3, 9), 0.0 if z < 160 else PI, serial))
			serial += 1
	var sheds := {195: [-148, -25, 26, 76, 151], 280: [-148, 26, 151], 372: [-73, -25, 26, 76]}
	for x: int in sheds:
		for z: int in sheds[x]:
			var size := Vector3(29 + serial % 9, 7 + serial % 5, 17 + serial % 5)
			buildings.append(_lot("cannery", x, z, size, 0.0 if z == -148 or z == -25 or z == 76 else PI, serial))
			serial += 1
	for point: Vector2 in [Vector2(288, -237), Vector2(382, -174), Vector2(366, 145), Vector2(201, -226), Vector2(515, -55)]:
		buildings.append(_lot("cannery", point.x, point.y, Vector3(28, 8, 17), PI * 0.5, serial))
		serial += 1
	var farmhouses := {-279: [-58, -24, 33, 139], -247: [-160, -24, 33, 139], -196: [-58, -24, 33, 64]}
	for x: int in farmhouses:
		for z: int in farmhouses[x]:
			var yaw := (1.0 if x == -247 else -1.0) * PI * 0.5
			buildings.append(_lot("home", x, z, Vector3(10 + serial % 4, 4.5 + serial % 3, 9), yaw, serial))
			serial += 1
	return buildings


static func orchard_trees() -> PackedVector2Array:
	var trees := PackedVector2Array()
	for origin: Vector2 in [Vector2(-423, -155), Vector2(-415, -54), Vector2(-433, 96), Vector2(-410, 166), Vector2(-276, -265), Vector2(-172, 220)]:
		var rows := 4 if origin.y == 96 or origin.y == 166 else 3
		for row in rows:
			for column in 4:
				trees.append(origin + Vector2(column * 10 + (row % 2) * 2, row * 13))
	return trees


static func props() -> Array[Dictionary]:
	var objects: Array[Dictionary] = []
	var positions := {
		"cone": [Vector2(3.15, 43), Vector2(5.9, 34), Vector2(3.35, 25), Vector2(-5.2, -11), Vector2(68, -3.1), Vector2(58, -4), Vector2(49, -3), Vector2(156, 67), Vector2(157, 60), Vector2(-298, 17), Vector2(-299, 29), Vector2(319, 96), Vector2(318, 88), Vector2(318, 80)],
		"crate": [Vector2(-8.6, 50), Vector2(-9, 47.8), Vector2(30, 6.1), Vector2(32.4, 6.4), Vector2(211, 4.7), Vector2(214, 6.1), Vector2(323, 32), Vector2(322, 29.5), Vector2(399, -2.5), Vector2(400.8, -4.2), Vector2(-301, 74), Vector2(-299, 73), Vector2(-225, -48), Vector2(-226, -46)],
		"drum": [Vector2(83, 4.8), Vector2(87, 5.8), Vector2(243, -23), Vector2(244, -20.5), Vector2(371, -102.8), Vector2(373.2, -102), Vector2(423.8, 44), Vector2(425, 41.3), Vector2(-220, 129)],
		"sign": [Vector2(3, 53), Vector2(-8, 20), Vector2(64, 83)],
		"tire": [Vector2(241.4, 51), Vector2(-300, -18), Vector2(80, -129)]
	}
	for kind: String in positions:
		for point: Vector2 in positions[kind]:
			objects.append({"kind": kind, "point": point, "yaw": sin(point.x + point.y) * 0.35})
	for street_index in STREETS.size():
		var street: Array = STREETS[street_index]
		var half_width := street_width(street_index) * 0.5
		var station := street_index * 19
		for index in range(1, street.size()):
			var a: Vector2 = street[index - 1]
			var b: Vector2 = street[index]
			var forward := a.direction_to(b)
			var right := Vector2(-forward.y, forward.x)
			var count := ceili(a.distance_to(b) / 40.0)
			for step in count:
				var fraction := (step + 0.5) / count
				var centre := a.lerp(b, fraction)
				var side := -1.0 if (station * 7) % 11 < 5 else 1.0
				var lane := right * side
				var offset := half_width * float(LANE_OFFSETS[station % LANE_OFFSETS.size()])
				var cargo: Array = STREET_CARGO[district(centre)]
				var pick := (station * 5 + index) % cargo.size()
				var yaw := atan2(-forward.x, -forward.y) + sin(station * 1.8) * 0.27
				_add_prop(objects, cargo[pick], centre + lane * offset, yaw)
				if station % 4 != 1:
					_add_prop(objects, cargo[(pick + 2) % cargo.size()], centre + forward * 2.4 + lane * minf(half_width - 0.7, offset + 1.35), yaw + 0.26)
				if station % 5 == 2 or station % 9 == 0:
					_add_prop(objects, cargo[(pick + 4) % cargo.size()], centre - forward * 2.6 + lane * (half_width - 0.8), yaw - 0.20)
				station += 1
	for yard: Vector2 in [Vector2(-52, 36), Vector2(112, 42), Vector2(43, -42), Vector2(-334, 48), Vector2(-380, 129), Vector2(-350, -113), Vector2(-247, -84), Vector2(-181, 254), Vector2(282, 50), Vector2(400, 85), Vector2(298, -82), Vector2(494, -43)]:
		var cargo: Array = STREET_CARGO[district(yard)]
		for index in 6:
			var point := yard + Vector2((index % 3) * 2.5, floorf(index / 3.0) * 3.3 + sin(index * 2.0))
			_add_prop(objects, cargo[(index + 2) % cargo.size()], point, cos(yard.x + index) * 0.8)
	for pad: Vector2 in [Vector2(195, -73), Vector2(280, 76), Vector2(46, 189)]:
		for row in 3:
			for pin in row + 1:
				_add_prop(objects, "drum", pad + Vector2((pin - row * 0.5) * 3.1, row * 2.8), 0.0)
	for pad: Vector2 in [Vector2(-247, -58), Vector2(-196, 139), Vector2(-44, 139)]:
		for gate in 6:
			var offset := Vector2(2.5 if gate % 2 == 0 else -2.5, (gate - 2.5) * 4.4)
			_add_prop(objects, "tire" if gate % 3 == 0 else "cone", pad + offset, gate * 0.3)
	return objects


static func _add_prop(objects: Array[Dictionary], kind: String, point: Vector2, yaw: float) -> void:
	if point.distance_squared_to(Vector2(SPAWN.x, SPAWN.z)) < 49.0:
		return
	for existing in objects:
		var other: Vector2 = existing.point
		if point.distance_squared_to(other) < 3.24:
			return
	objects.append({"kind": kind, "point": point, "yaw": yaw})
