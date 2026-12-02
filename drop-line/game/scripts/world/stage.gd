extends Node3D

signal continue_build

const Course := preload("res://scripts/world/course.gd")
const Landscape := preload("res://scripts/world/landscape.gd")
const Roadside := preload("res://scripts/world/roadside.gd")
const SLICE_USEC := 4000

var built := false
var _deadline := 0

func build(section: int, course: Course, landscape: Landscape, incremental: bool) -> void:
	name = "Section%d" % section
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_deadline = Time.get_ticks_usec() + SLICE_USEC if incremental else 0
	var checkpoint := _checkpoint if incremental else Callable()
	await course.build_section(section, self, checkpoint)
	await landscape.build_section(section, self, checkpoint)
	var roadside := Roadside.new()
	roadside.name = "Roadside"
	add_child(roadside)
	await roadside.build(course, landscape, section, checkpoint)
	built = true

func advance_build(frame_delta_s: float) -> void:
	var budget_usec := clampi(roundi(frame_delta_s * 250000.0), 2800, 12000)
	_deadline = Time.get_ticks_usec() + budget_usec
	continue_build.emit()

func finish_build() -> void:
	_deadline = 0
	continue_build.emit()

func _checkpoint() -> Variant:
	if _deadline > 0 and Time.get_ticks_usec() >= _deadline:
		return continue_build
	return null
