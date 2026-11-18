extends Node3D

const BODYWORK = preload("res://assets/cars/rally_bodywork.gd")
const SMOKE = preload("res://assets/cars/smoke.png")

var _flash: MeshInstance3D
var _fire: Array[MeshInstance3D] = []
var _smoke: Array[MeshInstance3D] = []
var _embers: Array[MeshInstance3D] = []
var _flash_finish: StandardMaterial3D
var _fire_finish: StandardMaterial3D
var _smoke_finish: StandardMaterial3D
var _ember_finish: StandardMaterial3D


func _ready() -> void:
	hide()
	_flash_finish = BODYWORK.material(Color("fff1a3"))
	_fire_finish = BODYWORK.material(Color.WHITE)
	_smoke_finish = BODYWORK.material(Color("50494a"))
	_ember_finish = BODYWORK.material(Color("ff861c"))
	for finish: StandardMaterial3D in [_flash_finish, _fire_finish, _smoke_finish, _ember_finish]:
		finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fire_finish.render_priority = 1
	_flash_finish.render_priority = 2
	_ember_finish.render_priority = 3
	_smoke_finish.albedo_texture = SMOKE
	_smoke_finish.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_smoke_finish.billboard_keep_scale = true
	var flame := SphereMesh.new()
	flame.radial_segments = 9
	flame.rings = 4
	var puff := QuadMesh.new()
	var ember := BoxMesh.new()
	ember.size = Vector3(0.43, 0.115, 0.12)
	_flash = _burst_part(flame, _flash_finish)
	_flash.position.y = 0.68
	for i: int in 5:
		_fire.append(_burst_part(flame, _fire_finish))
	for i: int in 8:
		_smoke.append(_burst_part(puff, _smoke_finish))
	for i: int in 12:
		_embers.append(_burst_part(ember, _ember_finish))


func _burst_part(mesh: Mesh, finish: StandardMaterial3D) -> MeshInstance3D:
	var part := BODYWORK.part(self, Vector3.ZERO, mesh, finish)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


func set_progress(fraction: float) -> void:
	show()
	global_basis = Basis.IDENTITY
	var flash_alpha := 1.0 - smoothstep(0.05, 0.29, fraction)
	_flash_finish.albedo_color.a = flash_alpha
	_flash.visible = flash_alpha > 0.0
	_flash.scale = Vector3.ONE * lerpf(2.7, 5.4, fraction)
	var fire_alpha := 1.0 - smoothstep(0.12, 0.46, fraction)
	_fire_finish.albedo_color = Color(1.0, lerpf(0.28, 0.62, fire_alpha), lerpf(0.09, 0.22, fire_alpha), fire_alpha)
	_smoke_finish.albedo_color.a = (0.26 + 0.40 * smoothstep(0.0, 0.38, fraction)) * (1.0 - smoothstep(0.64, 1.0, fraction))
	var ember_alpha := smoothstep(0.03, 0.13, fraction) * (1.0 - smoothstep(0.34, 0.81, fraction))
	_ember_finish.albedo_color.a = ember_alpha
	for i: int in _fire.size():
		var angle := TAU * i / _fire.size()
		var radius := lerpf(0.52, 3.6, fraction)
		_fire[i].position = Vector3(cos(angle) * radius, 0.48 + (1 + i % 3) * fraction * 1.8, sin(angle) * radius)
		_fire[i].scale = Vector3.ONE * ((2.05 + 5.0 * fraction) * (1.0 - 0.09 * i))
		_fire[i].visible = fire_alpha > 0.0
	for i: int in _smoke.size():
		var angle := TAU * i / _smoke.size() + 0.35
		var radius := lerpf(0.65, 4.8, fraction) * (0.72 + (i % 3) * 0.14)
		_smoke[i].position = Vector3(cos(angle) * radius + fraction, 0.6 + (1 + i % 4) * fraction * 1.4, sin(angle) * radius)
		_smoke[i].scale = Vector3.ONE * (lerpf(2.0, 6.5, fraction) * (0.72 + (i % 4) * 0.1))
	for i: int in _embers.size():
		var angle := TAU * i / _embers.size() + 0.22
		var radius := lerpf(0.6, 10.5, fraction) * (0.68 + (i % 4) * 0.10)
		var height := 0.32 + (8.0 + 1.8 * (i % 3)) * fraction * (1.0 - fraction)
		_embers[i].position = Vector3(cos(angle) * radius, height, sin(angle) * radius)
		_embers[i].scale = Vector3.ONE * lerpf(1.0, 0.37, fraction)
		_embers[i].rotation.z = angle + fraction * (7.0 + i)
		_embers[i].visible = ember_alpha > 0.0
