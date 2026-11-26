class_name OffroadBodywork
extends RefCounted

const PICKUP: PackedScene = preload("res://assets/cars/offroad/pickup.glb")
const FINISH: Shader = preload("res://assets/cars/offroad/finish.gdshader")
const GLASS: Shader = preload("res://assets/cars/offroad/glass.gdshader")
const FACTOR: Texture2D = preload("res://assets/cars/offroad/factor.png")
const RESIDUAL: Texture2D = preload("res://assets/cars/offroad/residual.png")

var model: Node3D
var brake := StandardMaterial3D.new()
var _finish := ShaderMaterial.new()

func _init(color: Color) -> void:
	model = PICKUP.instantiate() as Node3D
	_finish.shader = FINISH
	_finish.set_shader_parameter("finish_factor", FACTOR)
	_finish.set_shader_parameter("finish_residual", RESIDUAL)
	var glass := ShaderMaterial.new()
	glass.shader = GLASS
	glass.set_shader_parameter("finish_factor", FACTOR)
	glass.set_shader_parameter("finish_residual", RESIDUAL)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface: int in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(surface)
			part.set_surface_override_material(surface, glass if source.resource_name == "OffroadGlass" else _finish)
	set_paint(color)
	brake.albedo_color = Color("a62e21")
	brake.roughness = 0.25
	brake.emission_enabled = true
	brake.emission = Color("ff1705")
	brake.emission_energy_multiplier = 0.0
	var lens := BoxMesh.new()
	lens.size = Vector3(0.051, 0.105, 0.004)
	var body := model.get_node("body") as MeshInstance3D
	for side: float in [-1.0, 1.0]:
		var lamp := MeshInstance3D.new()
		lamp.mesh = lens
		lamp.material_override = brake
		lamp.position = Vector3(side * 0.415, 0.518, -1.329)
		body.add_child(lamp)

func set_paint(color: Color) -> void:
	_finish.set_shader_parameter("paint_color", color)
