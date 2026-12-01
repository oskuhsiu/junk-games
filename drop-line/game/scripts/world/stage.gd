extends Node3D

signal continue_build

const Course := preload("res://scripts/world/course.gd")
const Landscape := preload("res://scripts/world/landscape.gd")
const Roadside := preload("res://scripts/world/roadside.gd")
const SLICE_USEC := 4000

var course := Course.new()
var landscape := Landscape.new()
var _roadside := Roadside.new()
var built := false
var _deadline := 0

func _init() -> void:
	name = "World"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	course.name = "Course"
	landscape.name = "Landscape"
	_roadside.name = "Roadside"
	add_child(course)
	add_child(landscape)
	add_child(_roadside)

func build(stage_num: int, incremental: bool) -> void:
	_deadline = Time.get_ticks_usec() + SLICE_USEC if incremental else 0
	var checkpoint := _checkpoint if incremental else Callable()
	await course.build(stage_num, checkpoint)
	await landscape.build(course, checkpoint)
	await _roadside.build(course, landscape, checkpoint)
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
