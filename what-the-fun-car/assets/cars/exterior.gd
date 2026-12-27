extends RefCounted

const PARTS = preload("res://assets/cars/rally_bodywork.gd")
const STEEL := Color("92a7a6")
const DARK := Color("283a40")
const CREAM := Color("ffe4a1")
const ORANGE := Color("e88839")


static func build(vehicle: int, block_taxi := false) -> Node3D:
	var kit := Node3D.new()
	kit.name = "ExteriorKit"
	match vehicle:
		0, 2, 3, 6, 9, 31:
			var width := 0.79
			match vehicle:
				0:
					kit.position = Vector3(0, 0.915, -0.02)
				31:
					kit.position = Vector3(0, 1.125, 0.08)
					width = 0.75
				2:
					kit.position = Vector3(0, 0.70, 1.67)
					width = 1.08
				3:
					kit.position = Vector3(0, 2.24, 1.10)
					width = 1.24
				6:
					kit.position = Vector3(0, 2.59, -0.22)
					width = 1.17
				9:
					kit.position = Vector3(0, 3.60, -4.30)
					width = 1.95
			var facing := -1.0 if vehicle == 9 else 1.0
			for side: float in [-1.0, 1.0]:
				PARTS.block(kit, Vector3(side * width * 0.35, 0.085, 0), Vector3(0.08, 0.17, 0.14), DARK)
			PARTS.block(kit, Vector3(0, 0.18, 0), Vector3(width, 0.08, 0.14), STEEL)
			var radius := width * 0.107
			for lamp: int in 4:
				var x := width * (lamp - 1.5) * 0.24
				PARTS.cylinder(kit, Vector3(x, 0.22 + radius, 0), radius, 0.15, DARK, 12).rotation.x = PI * 0.5
				PARTS.cylinder(kit, Vector3(x, 0.22 + radius, facing * 0.08), radius * 0.79, 0.024, CREAM, 12).rotation.x = PI * 0.5
		1:
			kit.position = Vector3(0, 0.48, -1.27)
			for side: float in [-1.0, 1.0]:
				PARTS.block(kit, Vector3(side * 0.43, 0.13, 0), Vector3(0.078, 0.29, 0.13), STEEL).rotation.x = -0.18
				PARTS.block(kit, Vector3(side * 0.70, 0.28, 0), Vector3(0.045, 0.16, 0.31), DARK)
			PARTS.block(kit, Vector3(0, 0.27, 0), Vector3(1.43, 0.075, 0.30), DARK).rotation.x = 0.12
		4, 5, 7:
			match vehicle:
				4:
					kit.position = Vector3(0, 2.345, -0.95)
				5:
					kit.position = Vector3(0, 2.55, -0.72)
				7:
					kit.position = Vector3(0, 2.55, -0.56)
			for side: float in [-1.0, 1.0]:
				PARTS.block(kit, Vector3(0, 0.07, side * 0.48), Vector3(1.52, 0.14, 0.12), DARK)
			PARTS.block(kit, Vector3(0, 0.29, 0), Vector3(1.23, 0.34, 1.52), STEEL)
			PARTS.block(kit, Vector3(0, 0.47, 0), Vector3(1.29, 0.075, 1.58), DARK)
			for side: float in [-1.0, 1.0]:
				PARTS.block(kit, Vector3(0, 0.508, side * 0.45), Vector3(1.31, 0.036, 0.12), ORANGE)
				for face: float in [-1.0, 1.0]:
					PARTS.block(kit, Vector3(face * 0.623, 0.30, side * 0.45), Vector3(0.034, 0.37, 0.12), ORANGE)
		8:
			kit.position = Vector3(0.45, 1.72, -0.72)
			PARTS.cylinder(kit, Vector3(0, 0.56, 0), 0.035, 1.18, STEEL, 10)
			var cloth := PARTS.material(ORANGE)
			cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
			var flag := SurfaceTool.new()
			flag.begin(Mesh.PRIMITIVE_TRIANGLES)
			flag.set_normal(Vector3.RIGHT)
			flag.add_vertex(Vector3(0, 1.13, 0))
			flag.add_vertex(Vector3(0.10, 0.92, -0.65))
			flag.add_vertex(Vector3(0, 0.69, 0))
			PARTS.part(kit, Vector3.ZERO, flag.commit(), cloth)
		10, 11, 12, 13:
			var mount := Vector3(2.50, -0.125, -0.23)
			match vehicle:
				11:
					mount = Vector3(2.05, -0.36, 0.05)
				12:
					mount = Vector3(3.62, 0.66, 0.02)
				13:
					mount = Vector3(3.55, 0.13, 1.07)
			for side: float in [-1.0, 1.0]:
				var anchor := Vector3(side * mount.x, mount.y, mount.z)
				PARTS.block(kit, anchor + Vector3.DOWN * 0.125, Vector3(0.13, 0.25, 0.6), DARK)
				var pod_center := anchor + Vector3(0, -0.355, 0.01)
				var pod := SphereMesh.new()
				pod.radius = 0.22
				pod.height = 1.66
				pod.radial_segments = 12
				pod.rings = 6
				PARTS.part(kit, pod_center, pod, PARTS.material(CREAM)).rotation.x = PI * 0.5
				PARTS.cylinder(kit, pod_center, 0.225, 0.105, ORANGE, 12).rotation.x = PI * 0.5
		32:
			var dark := PARTS.material(DARK)
			var orange := PARTS.material(ORANGE)
			var fog := PARTS.material(CREAM)
			fog.emission_enabled = true
			fog.emission = CREAM
			fog.emission_energy_multiplier = 0.36
			var lens := CylinderMesh.new()
			lens.top_radius = 0.068
			lens.bottom_radius = 0.068
			lens.height = 0.023
			lens.radial_segments = 16
			var lip := Vector3(0, 0.97, -2.16)
			for side: float in [-1.0, 1.0]:
				var crest := Vector3(side * 0.56, 0.966, -2.145)
				var tip := Vector3(side * 0.78, 0.93, -2.08)
				PARTS.block(kit, Vector3(side * 0.51, 0.931, -2.10), Vector3(0.16, 0.066, 0.16), DARK)
				PARTS.rail(kit, lip, crest, 0.085, dark)
				PARTS.rail(kit, crest, tip, 0.085, dark)
				var edge := Vector3(0, 0.028, -0.035)
				PARTS.rail(kit, lip + edge, crest + edge, 0.024, orange)
				PARTS.rail(kit, crest + edge, tip + edge, 0.024, orange)
				var mount := Vector3(side * 0.36, 0.443, 2.265)
				PARTS.block(kit, mount + Vector3(0, -0.054, -0.024), Vector3(0.096, 0.076, 0.17), DARK)
				PARTS.cylinder(kit, mount, 0.095, 0.15, DARK, 16).rotation.x = PI * 0.5
				PARTS.cylinder(kit, mount + Vector3.BACK * 0.072, 0.082, 0.028, STEEL, 16).rotation.x = PI * 0.5
				PARTS.part(kit, mount + Vector3.BACK * 0.085, lens, fog).rotation.x = PI * 0.5
			var antenna := Vector3(0, 1.42 if block_taxi else 1.51, -0.78)
			PARTS.cylinder(kit, antenna, 0.05, 0.047, DARK, 12)
			PARTS.rail(kit, antenna, antenna + Vector3(0, 0.38, -0.14), 0.014, dark)
		33:
			var dark := PARTS.material(DARK)
			var chrome := PARTS.material(Color("bdcccb"))
			chrome.metallic = 0.7
			chrome.roughness = 0.26
			var pod_center := Vector3(0, 2.77, 0)
			var fairing := SphereMesh.new()
			fairing.radius = 0.5
			fairing.height = 1.0
			fairing.radial_segments = 24
			fairing.rings = 8
			PARTS.part(kit, pod_center, fairing, dark).scale = Vector3(1.45, 0.19, 2.24)
			PARTS.part(kit, pod_center + Vector3.UP * 0.075, fairing, PARTS.material(STEEL)).scale = Vector3(1.37, 0.23, 2.18)
			for side: float in [-1.0, 1.0]:
				PARTS.block(kit, Vector3(side * 0.45, 2.711, 0), Vector3(0.16, 0.13, 1.43), DARK)
				PARTS.rail(kit, Vector3(side * 0.42, 0.53, 4.07), Vector3(side * 0.42, 0.48, 4.32), 0.10, dark)
				var lower := Vector3(side * 0.70, 0.45, 4.32)
				var upper := Vector3(side * 0.63, 0.72, 4.24)
				PARTS.rail(kit, lower, upper, 0.044, chrome)
				PARTS.rail(kit, Vector3(side * 0.23, 0.47, 4.32), Vector3(side * 0.23, 0.65, 4.27), 0.035, chrome)
			PARTS.rail(kit, Vector3(-0.70, 0.45, 4.32), Vector3(0.70, 0.45, 4.32), 0.048, chrome)
			PARTS.rail(kit, Vector3(-0.63, 0.72, 4.24), Vector3(0.63, 0.72, 4.24), 0.044, chrome)
		_:
			var specs := preload("res://assets/cars/vehicle_bodywork.gd")
			var chassis: Dictionary = specs.CHASSIS[vehicle]
			var size: Vector3 = chassis.size
			if vehicle <= specs.Kind.FAMILY_SEDAN:
				kit.position = Vector3(0, size.y + 0.028, -size.z * 0.06)
				for side: float in [-1.0, 1.0]:
					for end: float in [-1.0, 1.0]:
						PARTS.block(kit, Vector3(side * size.x * 0.31, 0.035, end * 0.28), Vector3(0.076, 0.12, 0.11), DARK)
					PARTS.block(kit, Vector3(0, 0.11, side * 0.28), Vector3(size.x * 0.70, 0.065, 0.08), STEEL)
				PARTS.block(kit, Vector3(0, 0.22, 0), Vector3(size.x * 0.48, 0.16, 0.82), CREAM)
				PARTS.block(kit, Vector3(0, 0.32, 0), Vector3(size.x * 0.49, 0.065, 0.83), ORANGE)
			else:
				kit.position = Vector3(size.x * 0.32, 0.81, -size.z * 0.477)
				for side: float in [-1.0, 1.0]:
					PARTS.block(kit, Vector3(side * 0.11, 0.27, 0), Vector3(0.05, 0.55, 0.06), STEEL)
				PARTS.block(kit, Vector3(0, 0.56, 0), Vector3(0.48, 0.25, 0.11), ORANGE)
				for stripe: int in 3:
					PARTS.block(kit, Vector3(-0.15 + stripe * 0.14, 0.56, -0.063), Vector3(0.062, 0.25, 0.02), CREAM).rotation.z = -0.24
	return kit
