extends RefCounted


static func next_order(game: RacingGame) -> bool:
	var previous := game.duty
	if not previous.completed or game.finished or not game.running or game._shift_wait <= 0.0:
		return false
	var car := game.car
	var city := game.track
	var job: GDScript = previous.get_script()
	var count: int = job.VARIANTS.size()
	var variant := previous.shift_seed % count
	var completed := game._shift_jobs_completed
	for frame in 380:
		await game.get_tree().process_frame
		if game.duty != previous:
			return game.running and not game.finished and game.car == car and game.track == city \
				and game.duty.get_script() == job and game.duty.shift_seed % count != variant \
				and game._shift_jobs_completed == completed and game._shift_wait == 0.0 and game.lap_time < 1.0 \
				and game.duty.work_done == 0 and game.duty.quality == 0.0 and not game.duty.completed \
				and game.hud._duty_panel.is_visible_in_tree() and not city.nav_target_name.is_empty()
	return false
