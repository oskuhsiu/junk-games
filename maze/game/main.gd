extends Node3D

enum Phase { CHOOSING, PLAYING, PAUSED, WON }

@onready var board := $Board
@onready var mouse: CharacterBody3D = $Mouse
@onready var start := mouse.transform
@onready var eye: Camera3D = $Mouse/EyeCamera
@onready var paper: Camera3D = $PaperCamera
@onready var hud := $Hud

var controls := preload("res://controls.gd").new()
var phase := Phase.CHOOSING
var stride := 0.0

func _ready() -> void:
	var body := board.sticker(mouse, preload("res://art/mouse.svg"), 0.72, board.PAPER) as Sprite3D
	body.position = Vector3(0, 0.12, 0.10)
	body.rotate_y(PI / 2)
	get_viewport().size_changed.connect(_fit_paper)
	_fit_paper()
	$Goal.body_entered.connect(_finish)
	hud.start.connect(_start)
	hud.switch_view.connect(_switch_view)
	hud.pause.connect(_pause)
	hud.replay.connect(_choose)
	_choose()

func _fit_paper() -> void:
	var size := get_viewport().get_visible_rect().size
	paper.size = maxf(10.4, 14.4 * size.y / (size.x - 152))

func _choose() -> void:
	phase = Phase.CHOOSING
	mouse.transform = start
	board.cookie.mesh = board.whole
	hud.choose(paper.current)

func _start(overhead: bool) -> void:
	phase = Phase.PLAYING
	_set_view(overhead)

func _set_view(overhead: bool) -> void:
	controls.turning.clear()
	if overhead:
		paper.make_current()
		board.cookie.rotation = Vector3(-PI / 2, 0, 0)
		board.cookie.scale = Vector3.ONE * 0.37
	else:
		eye.make_current()
		board.cookie.scale = Vector3.ONE * 0.18
		board.cookie.look_at(eye.global_position, Vector3.UP, true)
	hud.playing(overhead)

func _switch_view() -> void:
	_set_view(not paper.current)
	$Sounds.flip.play()

func _stop() -> void:
	controls.clear()
	mouse.velocity = Vector3.ZERO
	stride = 0.0

func _pause() -> void:
	if phase == Phase.PLAYING:
		_stop()
		phase = Phase.PAUSED
		hud.paused()
	elif phase == Phase.PAUSED:
		phase = Phase.PLAYING
		hud.playing(paper.current)
		if $Goal.overlaps_body(mouse):
			_finish(mouse)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if phase == Phase.PLAYING:
			_pause()

func _finish(body: Node3D) -> void:
	if phase == Phase.PLAYING and body == mouse:
		_stop()
		phase = Phase.WON
		board.cookie.mesh = board.bitten
		if eye.current:
			board.cookie.scale = Vector3.ONE * 0.094
		$Sounds.crunch.play()
		hud.won()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo:
		return
	if event.pressed and event.keycode == KEY_ESCAPE:
		_pause()
	elif phase == Phase.PLAYING:
		if event.pressed and event.keycode == KEY_C:
			_switch_view()
		else:
			controls.key(event.keycode, event.pressed, paper.current, mouse)

func _physics_process(delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	var before := mouse.position
	controls.move(mouse, delta)
	stride += before.distance_to(mouse.position)
	if stride >= 0.32:
		stride -= 0.32
		$Sounds.step.play()
	if eye.current:
		board.cookie.look_at(eye.global_position, Vector3.UP, true)
