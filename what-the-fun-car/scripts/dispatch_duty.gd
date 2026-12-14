@abstract
class_name DispatchDuty
extends Node3D

const SCENERY = preload("res://scripts/dispatch_scenery.gd")

var stage := 0
var shift_seed := -1
var completed := false
var work_done := 0
var work_text := ""
var metric_seconds := false
var quality := 0.0
var pump_on := false
var wants_siren := false
var objective := ""
var detail := ""
var action_label := ""
var target_position := Vector3.ZERO
var park_lock := false
var drive_factor := 1.0
var throttle_input := 0.0
var locked: bool:
	get:
		return pump_on or park_lock

var work_label: String:
	get:
		return describe_work()

var quality_label: String:
	get:
		return describe_quality(quality)

var _track: RacingTrack
var _world: SCENERY


@abstract func setup(vehicle_id: String, track: RacingTrack) -> void
@abstract func advance(delta: float, car: ArcadeCar, brake_input: float) -> void
@abstract func operate(car: ArcadeCar) -> void
@abstract func describe_quality(value: float) -> String


func describe_work() -> String:
	return work_text


func quality_scale() -> float:
	return 10.0 if metric_seconds else 1.0


func describe_detail() -> String:
	return detail


func register_impact(_impact: float) -> void:
	pass
