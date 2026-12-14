extends SceneTree

var game
var pad: Control
var change: Vector2

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool) -> void:
	if not ok:
		push_error("Touch check failed at line %s" % get_stack()[1].line)
		quit(1)

func finger(index: int, position: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = down
	event.canceled = canceled
	root.push_input(event, true)

func drag(index: int, position: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	root.push_input(event, true)

func tap(button: Button) -> void:
	await process_frame
	await process_frame
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = root.get_screen_transform() * button.get_global_rect().get_center()
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await physics_frame

func toggle() -> void:
	var before: Transform3D = game.mouse.transform
	var overhead: bool = game.paper.current
	finger(2, change, true)
	finger(2, change, false)
	check(game.paper.current != overhead and game.mouse.transform == before)

func run() -> void:
	game = load("res://main.tscn").instantiate()
	game.record.path = OS.get_temp_dir().path_join("maze-touch-%d.cfg" % OS.get_process_id())
	root.add_child(game)
	if not game.controls.touch:
		game.controls.enable_touch(game.hud, game.mouse, game.paper)
		game._fit_paper()
	pad = game.controls.touch
	await placement()
	await tap(game.hud.paper_button)
	change = game.hud.change.get_global_rect().get_center()
	check(game.phase == game.Phase.PLAYING and game.paper.current)
	await gestures()
	for tier in MazeLayout.Tier.size():
		if tier != MazeLayout.Tier.TUTORIAL:
			game.new_game(tier, true, 1)
		var layout: MazeLayout = game.board.layout
		for option in [0, 1, 2, 3]:
			await tap(game.hud.nose)
			check(game.phase == game.Phase.HELP and not pad.visible)
			await tap(game.hud.hints.get_child(option))
			check(game.phase == game.Phase.PLAYING and game.guide.mode == (option + 1) % 4)
		for mode in ["paper", "eye", "both"]:
			if mode != "paper":
				await tap(game.hud.again)
				await tap(game.hud.eye_button if mode == "eye" else game.hud.paper_button)
			check(game.phase == game.Phase.PLAYING and game.mouse.transform == game.start)
			if mode != "paper":
				check(game.board.layout.walls != layout.walls)
			layout = game.board.layout
			check(game.paper.current == (mode != "eye") and layout.size == MazeLayout.dimensions(tier, game.record.cleared))
			var heading := 1 if layout.east else 0
			var switches := 0
			for i in layout.score.x:
				var step := layout.route[i + 1] - layout.route[i]
				var next := MazeLayout.DIRECTIONS.find(step)
				if game.eye.current and heading != next:
					var direction := 1 if (next - heading + 4) % 4 == 1 else -1
					var start: Vector2 = pad.safe.get_center() + Vector2(160, 0)
					finger(1, start, true)
					drag(1, start + Vector2(direction * 150, 0))
					finger(1, start, false)
				heading = next
				var push: Vector2 = pad.center + 48 * (Vector2(step) if game.paper.current else Vector2.UP)
				finger(0, push, true)
				for tick in 30:
					if mode == "both" and ((i == 0 and tick == 15) or (i == 2 and tick == 29) or (i == layout.score.x - 1 and tick == 15)):
						toggle()
						switches += 1
					await physics_frame
				finger(0, push, false)
			check(game.phase == game.Phase.WON and game.board.cookie.mesh == game.board.bitten)
			check(game.controls.intent == Vector3.ZERO and pad.driver == -1)
			check(switches == (3 if mode == "both" else 0))
			print("PASS touch tier ", tier, " seed ", layout.puzzle_seed, " ", mode, " switches=", switches)
	if game.get_node("Sounds").crunch.playing:
		await game.get_node("Sounds").crunch.finished
	await tap(game.hud.back)
	check(game.phase == game.Phase.CHOOSING)
	check(DirAccess.remove_absolute(game.record.path) == OK)
	if game.sounds.tab.playing:
		await game.sounds.tab.finished
	quit()

func placement() -> void:
	check(pad.center.is_equal_approx(pad.pad_center(58)))
	await tap(game.hud.settings)
	check(game.picker.visible)
	await tap(game.picker._height_row.get_child(1))
	check(game.picker._height.value == 56 and game.record.height == 58)
	game.picker.cancel()
	check(pad.center.is_equal_approx(pad.pad_center(58)))
	await tap(game.hud.settings)
	game.picker._height.value = 42
	game.picker._apply(0)
	check(pad.center.is_equal_approx(pad.pad_center(42)))
	var saved := preload("res://player_record.gd").new()
	saved.path = game.record.path
	saved.read()
	check(saved.height == 42)
	print("PASS joystick preview, cancel, apply and restore")

func gestures() -> void:
	game._begin(MazeLayout.tutorial(), true)
	var mouse: CharacterBody3D = game.mouse
	var swipe: Vector2 = pad.safe.get_center() - Vector2(200, 0)
	finger(4, swipe, true)
	drag(4, swipe + Vector2.RIGHT * 48)
	check(game.controls.intent.is_equal_approx(Vector3.RIGHT))
	finger(4, swipe, false)
	toggle()
	finger(1, swipe, true)
	drag(1, swipe + Vector2(150, 0))
	finger(1, swipe, false)
	check((-mouse.basis.z).is_equal_approx(Vector3.BACK))
	toggle()
	mouse.transform = game.start
	var forward: Vector2 = pad.center + Vector2.UP * 48
	var east: Vector2 = pad.center + Vector2.RIGHT * 48
	var turn: Vector2 = pad.safe.get_center() + Vector2(160, 0)
	finger(3, east, true)
	finger(7, change, true)
	drag(7, turn)
	drag(3, east + Vector2(1, 2))
	check(game.eye.current and game.controls.intent.is_equal_approx(Vector3.RIGHT))
	check((-mouse.basis.z).is_equal_approx(Vector3.RIGHT))
	finger(7, turn, false)
	finger(1, turn, true)
	drag(1, turn + Vector2(-150, 70))
	check(game.controls.intent.is_equal_approx(Vector3.FORWARD))
	toggle()
	toggle()
	drag(1, turn)
	check((-mouse.basis.z).is_equal_approx(Vector3.FORWARD))
	finger(3, east, false, true)
	check(game.controls.intent == Vector3.ZERO)
	finger(1, turn, false)
	mouse.transform = game.start
	finger(4, forward, true)
	toggle()
	drag(4, forward + Vector2(2, 1))
	check(game.controls.intent.is_equal_approx(Vector3.RIGHT))
	drag(4, pad.center)
	check(game.controls.intent == Vector3.ZERO)
	drag(4, forward)
	check(game.controls.intent.is_equal_approx(Vector3.FORWARD))
	drag(4, east)
	toggle()
	drag(4, pad.center + Vector2(0, 60))
	check(game.controls.intent.is_equal_approx(Vector3.LEFT))
	finger(6, turn, true)
	drag(6, turn + Vector2(-150, 0))
	check(game.controls.intent.is_equal_approx(Vector3.BACK))
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(game.phase == game.Phase.PAUSED and pad.driver == -1 and pad.turner == -1)
	var before := mouse.transform
	await tap(game.hud.resume)
	drag(6, turn)
	drag(4, forward)
	await physics_frame
	check(game.phase == game.Phase.PLAYING and mouse.transform == before)
	await tap(game.hud.tools.get_child(1))
	check(game.phase == game.Phase.PAUSED)
	await tap(game.hud.again)
	await tap(game.hud.paper_button)
	print("PASS multi-touch ownership, jitter, turning, backing up, cancel, pause, background and replay")
