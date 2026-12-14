extends Node3D

enum Phase { CHOOSING, PLAYING, PAUSED, WON, RETRY, HELP }
const Guide := preload("res://guide.gd")
var guide := Guide.new()
var challenge := MazeChallenge.new()
var selected_mode := MazeChallenge.Mode.NONE
var picker := preload("res://theme_picker.gd").new()

@onready var board := $Board
@onready var mouse: CharacterBody3D = $Mouse
@onready var start := mouse.transform
@onready var eye: Camera3D = $Mouse/EyeCamera
@onready var paper: Camera3D = $PaperCamera
@onready var hud := $Hud
@onready var sounds := $Sounds

var controls := preload("res://controls.gd").new()
var record := preload("res://player_record.gd").new()
var phase := Phase.CHOOSING
var choosing_view := false
var pending_tier := MazeLayout.Tier.TUTORIAL
var pending_overhead := true

func _ready() -> void:
	record.read()
	var body := board.sticker(mouse, preload("res://art/mouse.svg"), 0.72, board.PAPER) as Sprite3D
	body.position = Vector3(0, 0.12, 0.10)
	body.rotate_y(PI / 2)
	if OS.has_feature("ios") or DisplayServer.is_touchscreen_available():
		controls.enable_touch(hud, mouse, paper)
		controls.touch.height = record.height
		hud.settings.text = "操作與畫質"
		hud.pause_settings.text = "操作與畫質"
	get_viewport().size_changed.connect(_fit_paper)
	_fit_paper()
	$Goal.body_entered.connect(_finish)
	add_child(guide)
	add_child(challenge)
	hud.adventure.connect(_choose_special)
	add_child(picker)
	picker.closed.connect(_close_picker)
	hud.customize.connect(_open_picker)
	board.quality.changed.connect(_quality_changed)
	_quality_changed()
	guide.arrived.connect(hud.flash_ring)
	guide.arrived.connect(sounds.ring.play)
	hud.help_requested.connect(_help)
	hud.hint_selected.connect(_select_hint)
	hud.start.connect(_start)
	hud.switch_view.connect(_switch_view)
	hud.pause.connect(_pause)
	hud.replay.connect(_choose.bind(true))
	hud.home.connect(_choose)
	hud.shuffle.connect(_shuffle)
	hud.retry.connect(_retry)
	for panel in [hud.levels, hud.options, hud.specials, picker]:
		for button: Button in panel.find_children("*", "Button", true, false):
			button.pressed.connect(sounds.tab.play)
	hud.pause_settings.pressed.connect(sounds.tab.play)
	hud.home.connect(sounds.tab.play)
	hud.replay.connect(sounds.tab.play)
	_choose()

func _quality_changed() -> void:
	hud.set_quality(board.quality.levels.x)

func _process(_delta: float) -> void:
	board.quality.update(phase == Phase.PLAYING)

func _open_picker() -> void:
	hud.hide()
	picker.open(board, controls.touch, record)

func _close_picker() -> void:
	if controls.touch:
		controls.touch.height = record.height
		_fit_paper()
	hud.show()
	(hud.resume if phase == Phase.PAUSED else hud.settings).grab_focus()

func _fit_paper() -> void:
	if controls.touch:
		controls.touch.fit_paper(board.layout.size)
		return
	var size := get_viewport().get_visible_rect().size
	var grid: Vector2i = board.layout.size
	paper.size = maxf(grid.y + 1.4, (grid.x + 1.4) * size.y / (size.x - 152))

func _choose(view_only := false) -> void:
	phase = Phase.CHOOSING
	selected_mode = challenge.mode if view_only else MazeChallenge.Mode.NONE
	challenge.clear()
	guide.clear()
	choosing_view = view_only
	mouse.transform = start
	board.cookie.mesh = board.whole
	sounds.silence()
	hud.choose(paper.current, board.layout.tier, view_only, selected_mode, record.cleared)

func _choose_special(mode: MazeChallenge.Mode) -> void:
	selected_mode = mode
	choosing_view = true
	hud.choose(paper.current, MazeLayout.Tier.TUTORIAL, true, mode, record.cleared)

func _start(overhead: bool) -> void:
	if selected_mode != MazeChallenge.Mode.NONE:
		new_challenge(selected_mode, overhead)
	else:
		new_game(hud.tier(), overhead)

func _shuffle() -> void:
	new_game(board.layout.tier, paper.current)

func _retry() -> void:
	if selected_mode != MazeChallenge.Mode.NONE:
		new_challenge(selected_mode, pending_overhead)
	else:
		new_game(pending_tier, pending_overhead)

func new_challenge(mode: MazeChallenge.Mode, overhead: bool, initial_seed := randi()) -> void:
	selected_mode = mode
	var slot := "special_%d" % mode
	var layout := MazeLayout.variant(initial_seed, record.recent(slot))
	_enter(layout, overhead, slot)

func new_game(tier: MazeLayout.Tier, overhead: bool, initial_seed := randi()) -> void:
	selected_mode = MazeChallenge.Mode.NONE
	pending_tier = tier
	var slot := "tier_%d" % tier
	var layout := MazeLayout.generate(tier, initial_seed, record.recent(slot), record.cleared)
	_enter(layout, overhead, slot)

func _enter(layout: MazeLayout, overhead: bool, slot: String) -> void:
	if not layout:
		phase = Phase.RETRY
		pending_overhead = overhead
		hud.failed()
		return
	record.remember(slot, layout.walls.hash())
	print("Maze v%d %s cleared %d size %s seed %d attempt %d L/T/B %s" % [MazeLayout.VERSION, slot,
		record.cleared, layout.size, layout.puzzle_seed, layout.attempt, layout.score])
	_begin(layout, overhead)

func _begin(layout: MazeLayout, overhead: bool) -> void:
	_stop()
	hud.clear_crumbs()
	challenge.clear()
	board.set_layout(layout)
	board.quality.new_game()
	_fit_paper()
	start.origin = layout.world(layout.start)
	start.basis = Basis(Vector3.UP, -PI / 2 if layout.east else 0.0)
	mouse.transform = start
	$Goal.position = layout.world(layout.goal) + Vector3.UP * 0.25
	board.cookie.mesh = board.whole
	if selected_mode != MazeChallenge.Mode.NONE:
		challenge.setup(selected_mode, board, mouse)
	hud.nose.visible = selected_mode != MazeChallenge.Mode.PEEK
	if controls.touch:
		controls.touch.begin_round(selected_mode == MazeChallenge.Mode.NONE and layout.tier == MazeLayout.Tier.TUTORIAL)
	guide.prepare(board.layout)
	phase = Phase.PLAYING
	_set_view(overhead)
	sounds.unfold.play()

func _set_view(overhead: bool) -> void:
	controls.switch_view()
	if overhead:
		paper.make_current()
		board.cookie.rotation = Vector3(-PI / 2, 0, 0)
		board.cookie.scale = Vector3.ONE * 0.37
	else:
		eye.make_current()
		board.cookie.scale = Vector3.ONE * 0.18
		if board.cookie.visible:
			board.cookie.look_at(eye.global_position, Vector3.UP, true)
	hud.playing(overhead)
	_update_hint()

func _help() -> void:
	if phase == Phase.PLAYING and challenge.mode != MazeChallenge.Mode.PEEK:
		_stop()
		phase = Phase.HELP
		hud.show_hints(guide.mode)
		sounds.sniff.play()

func _select_hint(mode: int) -> void:
	if mode >= 0:
		guide.select(mode as Guide.Mode, mouse.position)
	phase = Phase.PAUSED
	_pause()
	_update_hint()

func _update_hint() -> void:
	hud.show_direction(guide.mode != Guide.Mode.OFF, guide.turn(eye) if eye.current else Guide.Turn.NONE)

func _switch_view() -> void:
	_set_view(not paper.current)
	(sounds.flip if paper.current else sounds.tunnel).play()

func _stop() -> void:
	controls.clear()
	sounds.silence()
	mouse.velocity = Vector3.ZERO

func _pause(audible := true) -> void:
	if phase == Phase.PLAYING:
		_stop()
		phase = Phase.PAUSED
		hud.actions(true, board.layout.tier != MazeLayout.Tier.TUTORIAL)
		if audible:
			sounds.tab.play()
	elif phase == Phase.PAUSED:
		phase = Phase.PLAYING
		sounds.tab.play()
		hud.playing(paper.current)
		if $Goal.overlaps_body(mouse):
			_finish(mouse)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and phase == Phase.PLAYING:
		_stop()
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if phase == Phase.PLAYING:
			_pause(false)

func _finish(body: Node3D) -> void:
	if phase == Phase.PLAYING and body == mouse:
		if not challenge.take_cookie(mouse):
			if guide.destination != board.layout.start:
				var full := guide.mode == Guide.Mode.FULL
				guide.prepare(board.layout, true)
				if full:
					guide.select(Guide.Mode.FULL, mouse.position)
			return
		_stop()
		guide.clear()
		phase = Phase.WON
		if board.layout.tier != MazeLayout.Tier.TUTORIAL:
			record.complete()
		if challenge.delivered:
			sounds.depart.play()
			hud.actions(false, false)
			return
		board.cookie.mesh = board.bitten
		if eye.current:
			board.cookie.scale = Vector3.ONE * 0.094
		sounds.crunch.play()
		hud.actions(false, board.layout.tier != MazeLayout.Tier.TUTORIAL)
		var camera: Camera3D = get_viewport().get_camera_3d()
		var bite: Vector3 = board.cookie.to_global(Vector3(0.5, 0.5, 0))
		hud.scatter(camera.unproject_position(bite))

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo:
		return
	if picker.visible:
		if event.pressed and event.keycode == KEY_ESCAPE:
			picker.cancel()
		return
	if event.pressed and event.keycode == KEY_ESCAPE:
		if phase == Phase.HELP:
			_select_hint(-1)
		elif phase == Phase.RETRY or (phase == Phase.CHOOSING and (choosing_view or hud.specials.visible)):
			_choose()
		else:
			_pause()
	elif phase == Phase.PLAYING:
		if event.pressed and event.keycode == KEY_H:
			_help()
		elif event.pressed and event.keycode == KEY_C:
			_switch_view()
		else:
			controls.key(event.keycode, event.pressed, paper.current, mouse)

func _physics_process(delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	var before := mouse.position
	controls.move(mouse, delta)
	if challenge.step(delta, mouse):
		_finish(mouse)
		return
	guide.update_cell(mouse.position)
	_update_hint()
	sounds.travel(before.distance_to(mouse.position), mouse.get_slide_collision_count() > 0, eye.current)
	if eye.current and board.cookie.visible:
		board.cookie.look_at(eye.global_position, Vector3.UP, true)
