extends ArcadeCar

var lane := 0.0
var pace := 1.0
var completed_laps := 0
var checkpoint := 0
var progress := 0.0
var finish_time := -1.0

var _think_in := 0.0
var _corner_speed := 0.0
var _avoid_lane := 0.0
var _avoid_seconds := 0.0
var _stalled_seconds := 0.0
var _reverse_seconds := 0.0
var _reverse_steer := 0.0
var _recovery_anchor := 0.0
var _saved_velocity := Vector3.ZERO
var _saved_spin := Vector3.ZERO


static func corner_speed(track: RacingTrack, offset: float) -> float:
	var tightest := 0.001
	for distance in range(0, 81, 4):
		var before := -track.sample_transform(offset + distance - 1.0).basis.z
		var after := -track.sample_transform(offset + distance + 1.0).basis.z
		tightest = maxf(tightest, before.angle_to(after) * 0.5)
	return clampf(sqrt(7.0 / tightest), 7.5, 29.0)


static func pursuit_steering(car: ArcadeCar, target: Vector3, speed: float) -> float:
	var displacement := target - car.global_position
	displacement.y = 0.0
	var curvature := 2.0 * displacement.dot(car.global_basis.x) / maxf(displacement.length_squared(), 1.0)
	return clampf(curvature * maxf(speed, 4.0) / 1.05, -1.0, 1.0)


func set_grid_progress(offset: float) -> void:
	progress = offset
	_recovery_anchor = offset


func set_racing(active: bool) -> void:
	if active == (not freeze):
		return
	if not active:
		_saved_velocity = linear_velocity
		_saved_spin = angular_velocity
	freeze = not active
	set_physics_process(active)
	if active:
		linear_velocity = _saved_velocity
		angular_velocity = _saved_spin


func advance_checkpoint(track: RacingTrack, delta: float, elapsed: float, laps_required: int) -> void:
	if finish_time >= 0.0:
		return
	var previous := progress
	progress = track.progress_at(global_position)
	var step := fposmod(progress - previous, track.track_length)
	var frame := track.sample_transform(progress)
	var lateral := (global_position - frame.origin).dot(frame.basis.x)
	if not reverse_gear and step > 0.0 and step < 25.0 and absf(lateral) < track.road_width * 0.5 + 2.0:
		if checkpoint < track.checkpoint_offsets.size():
			if fposmod(track.checkpoint_offsets[checkpoint] - previous, track.track_length) <= step:
				checkpoint += 1
			elif laps_required > 1 and progress < previous:
				checkpoint = 0
		elif progress < previous:
			completed_laps += 1
			if completed_laps == laps_required:
				finish_time = elapsed - delta * progress / step
				set_controls(0.0, 0.0, 0.7)
				return
			checkpoint = 0


func advance(track: RacingTrack, delta: float, elapsed: float, laps_required: int) -> void:
	advance_checkpoint(track, delta, elapsed, laps_required)
	if finish_time >= 0.0:
		return
	var speed := speed_kph / 3.6
	_avoid_seconds -= delta
	_think_in -= delta
	if _think_in <= 0.0:
		_think_in = 0.14
		_corner_speed = corner_speed(track, progress) * pace
		var sight := clampf(8.0 + speed * 1.15, 8.0, 34.0)
		for side: float in [0.0, -0.75, 0.75]:
			var origin := global_position + global_basis.x * side
			var ray := PhysicsRayQueryParameters3D.create(origin, origin - global_basis.z * sight, 1, [get_rid()])
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty():
				var obstacle: Vector3 = hit.position
				var obstacle_frame := track.sample_transform(track.progress_at(obstacle))
				var obstacle_lane := (obstacle - obstacle_frame.origin).dot(obstacle_frame.basis.x)
				_avoid_lane = -3.6 if obstacle_lane >= 0.0 else 3.6
				_avoid_seconds = 1.55
				break

	if _reverse_seconds > 0.0:
		_reverse_seconds -= delta
		set_controls(_reverse_steer, -1.0, 0.0)
		return
	var change := fposmod(progress - _recovery_anchor + track.track_length * 0.5, track.track_length) - track.track_length * 0.5
	if change > 1.8:
		_recovery_anchor = progress
		_stalled_seconds = 0.0
	else:
		_stalled_seconds += delta
	var target := track.sample_transform(progress + 7.0 + speed * 0.48)
	var target_lane := _avoid_lane if _avoid_seconds > 0.0 else lane
	var aim := target.origin + target.basis.x * target_lane
	if _stalled_seconds > 1.8:
		_reverse_seconds = 1.7
		_reverse_steer = -1.0 if (aim - global_position).dot(global_basis.x) >= 0.0 else 1.0
		_recovery_anchor = progress
		_stalled_seconds = 0.0
		return
	var target_speed := minf(_corner_speed, 12.0) if _avoid_seconds > 0.0 else _corner_speed
	var steering := pursuit_steering(self, aim, speed)
	set_controls(steering, clampf((target_speed - speed) * 0.6, 0.0, 1.0), clampf((speed - target_speed) * 0.25, 0.0, 0.7))


func wants_tailwind(track: RacingTrack) -> bool:
	if _throttle < 0.1 or braking or reverse_gear or _avoid_seconds > 0.0 or absf(_steering) > 0.26:
		return false
	var ahead := -track.sample_transform(progress + 18.0).basis.z
	return (-global_basis.z).angle_to(ahead) < 0.18
