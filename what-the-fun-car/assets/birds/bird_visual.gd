extends Node3D

enum Species { SEAGULL, PIGEON, EAGLE }

const NAMES := ["Seagull", "Pigeon", "Eagle"]
const MODELS := [
	preload("res://assets/birds/seagull.glb"),
	preload("res://assets/birds/pigeon.glb"),
	preload("res://assets/birds/eagle.glb"),
]
const OPEN_SPANS := [1.35, 0.68, 2.05]
const BEATS_PER_SECOND := [1.65, 3.6, 1.05]

var species: Species
var wingspan: float
var _animation: AnimationTree
var _flap_length: float
var _effort := 0.0


func _ready() -> void:
	wingspan = OPEN_SPANS[species]
	var model := MODELS[species].instantiate() as Node3D
	add_child(model)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			if part.mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR:
				var plumage := part.get_active_material(surface) as StandardMaterial3D
				plumage.vertex_color_use_as_albedo = true
	var clips := model.get_node("AnimationPlayer") as AnimationPlayer
	var flap := clips.get_animation(&"Flap")
	flap.loop_mode = Animation.LOOP_LINEAR
	_flap_length = flap.length
	var glide_node := AnimationNodeAnimation.new()
	glide_node.animation = &"Glide"
	var flap_node := AnimationNodeAnimation.new()
	flap_node.animation = &"Flap"
	var blend := AnimationNodeBlendTree.new()
	blend.add_node(&"Glide", glide_node, Vector2.ZERO)
	blend.add_node(&"Flap", flap_node, Vector2(0.0, 140.0))
	blend.add_node(&"Effort", AnimationNodeBlend2.new(), Vector2(190.0, 70.0))
	blend.connect_node(&"Effort", 0, &"Glide")
	blend.connect_node(&"Effort", 1, &"Flap")
	blend.connect_node(&"output", 0, &"Effort")
	_animation = AnimationTree.new()
	_animation.tree_root = blend
	_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	model.add_child(_animation)
	_animation.anim_player = _animation.get_path_to(clips)
	_animation.active = true
	reset_pose()


func advance_flight(delta: float, climb: float) -> void:
	var drive := smoothstep(0.03, 0.49, climb)
	_effort = move_toward(_effort, drive, delta * (4.0 if drive > _effort else 2.7))
	_animation.set("parameters/Effort/blend_amount", _effort)
	_animation.advance(delta * BEATS_PER_SECOND[species] * _flap_length)


func reset_pose() -> void:
	_effort = 0.0
	_animation.set("parameters/Effort/blend_amount", 0.0)
	_animation.active = false
	_animation.active = true
	_animation.advance(0.0)
