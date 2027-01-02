extends RefCounted

const GOLD := Color("f4b84c")
const IVORY := Color("fff0cd")
const LAMP_HEIGHTS := [3.25, 4.65]

var bays: Array[Node3D] = []
var lamps: Array[MeshInstance3D] = []
var glows: Array[OmniLight3D] = []


func group(parent: Node3D, point := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = point
	return node


func evening_environment(daylight: Environment) -> Environment:
	var evening := daylight.duplicate() as Environment
	var sky_color := ProceduralSkyMaterial.new()
	sky_color.sky_top_color = Color("18233f")
	sky_color.sky_horizon_color = Color("bd8181")
	sky_color.ground_horizon_color = sky_color.sky_horizon_color
	sky_color.ground_bottom_color = Color("363c51")
	sky_color.sun_angle_max = 0
	evening.sky = Sky.new()
	evening.sky.sky_material = sky_color
	evening.ambient_light_color = Color("8ea5c8")
	evening.ambient_light_energy = 0.30
	evening.fog_light_color = Color("947d90")
	evening.tonemap_exposure = 0.54
	return evening


func add_faulty_lamp(lens: MeshInstance3D, glow: OmniLight3D) -> void:
	var material := lens.material_override as StandardMaterial3D
	material.albedo_color = Color("5a625b")
	material.emission_enabled = false
	lamps.append(lens)
	glow.hide()
	glows.append(glow)


static func lamp_glow(lens: MeshInstance3D, light_parent: Node3D) -> OmniLight3D:
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	light_parent.add_child(glow)
	glow.global_position = lens.global_position - Vector3.UP * 0.09
	glow.light_color = GOLD
	glow.light_energy = 1.4
	glow.omni_range = 8.0
	return glow


func light_lamp(index: int) -> void:
	illuminate(lamps[index])
	glows[index].show()


static func illuminate(lens: MeshInstance3D) -> void:
	var material := lens.material_override as StandardMaterial3D
	material.albedo_color = IVORY
	material.emission_enabled = true
	material.emission = GOLD
	material.emission_energy_multiplier = 2.2
