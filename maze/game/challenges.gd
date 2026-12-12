class_name MazeChallenge
extends Node3D

enum Mode { NONE, PEEK, DELIVERY, INK, CHIPS, TEAR, TIMED }
const TITLES := ["", "洞裡的餅乾", "餅乾快遞", "印泥腳印", "多繞一口", "撕線閘", "週期閘"]
const Board := preload("res://board.gd")
const STRIPES := preload("res://art/challenges/stripes.svg")
const BEAN := preload("res://art/challenges/bean.svg")
const ENGINE := preload("res://art/challenges/engine.svg")
const RING := preload("res://art/hints/ring.svg")
const SEAM := preload("res://art/challenges/seam.svg")
const PAD := Vector2i(-1, 3)
const STATION := Vector3(-6, 0, 4)
const GATE := Vector3(0, 0, -1.5)

var mode := Mode.NONE
var carrying := false
var delivered := false
var board: Board
var gate: int
var gate_open := false
var _timer := 0.0
var _side := 0
var _bars: Array[Node3D] = []
var _open_marks: Array[Sprite3D] = []
var _notice: Node3D
var _train: Node3D
var _parcel: Node3D
var _opened: Array[int] = []
var _cell: Vector2i
var prints: Node3D
var ink := 0
var _beans: Array[Node3D] = []
var toppings: Array[Sprite3D] = []

func setup(choice: Mode, maze: Board, mouse: CharacterBody3D) -> void:
	board = maze
	mode = choice
	match mode:
		Mode.PEEK:
			gate = board.layout.walls.keys().find(Vector4i(12, 0, 12, 1))
			board.set_peephole(gate, true)
			for i in 5:
				var tooth := Board.sticker(self, preload("res://art/hints/crumb.svg"), 0.10, Board.PAPER)
				tooth.position = Vector3(5.44, 1.01, -4.2 + i * 0.1)
		Mode.INK:
			_move_wall(Vector4i(4, 8, 5, 8), Vector4i(4, 8, 4, 9))
			for edge in [Vector4i(5, 8, 6, 8), Vector4i(6, 7, 6, 8), Vector4i(4, 7, 5, 7)]:
				var index := board.layout.walls.keys().find(edge)
				_opened.append(index)
				_open(index, true)
				var a := Vector2i(edge.x, edge.y)
				var b := a + (Vector2i.LEFT if edge.x == edge.z else Vector2i.UP)
				board.layout.openings[a].append(b)
				board.layout.openings[b].append(a)
			var posts := StaticBody3D.new()
			add_child(posts)
			var post := BoxMesh.new()
			post.size = Vector3(0.32, 1, 0.32)
			post.material = board.segments[0].material_override
			var shape := BoxShape3D.new()
			shape.size = post.size
			for offset in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5)]:
				var column := MeshInstance3D.new()
				column.mesh = post
				column.position = Vector3(PAD.x + offset.x, 0.5, PAD.y + offset.y)
				posts.add_child(column)
				var collision := CollisionShape3D.new()
				collision.shape = shape
				collision.position = column.position
				posts.add_child(collision)
			var pad := Board.sticker(self, preload("res://art/challenges/pad.svg"), 0.77, 1)
			pad.position = Vector3(PAD.x, 0.01, PAD.y)
			_cell = Vector2i(mouse.position.x, mouse.position.z)
			prints = Node3D.new()
			add_child(prints)
		Mode.CHIPS:
			for spot in [Vector3(-1, 0, 4), Vector3(5, 0, -2)]:
				var bean := Node3D.new()
				add_child(bean)
				_beans.append(bean)
				bean.position = spot
				Board.sticker(bean, BEAN, 0.56, Board.PAPER).position.y = 0.02
				var standing := Board.sticker(bean, BEAN, 0.34, Board.EYE)
				standing.rotation = Vector3.ZERO
				standing.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				standing.position.y = 0.30
		Mode.DELIVERY, Mode.TEAR, Mode.TIMED:
			_build_gate()
			if mode != Mode.TIMED:
				_build_station()

func clear() -> void:
	if mode == Mode.NONE:
		return
	match mode:
		Mode.PEEK:
			board.set_peephole(gate, false)
		Mode.INK:
			for index in _opened:
				_open(index, false)
			_opened.clear()
			ink = 0
		Mode.CHIPS:
			for topping in toppings:
				topping.free()
			toppings.clear()
			_beans.clear()
		Mode.DELIVERY, Mode.TEAR, Mode.TIMED:
			if mode != Mode.TIMED:
				board.quality.changed.disconnect(_sync_parcel)
			_open(gate, false)
			_bars.clear()
			_open_marks.clear()
			board.cookie.show()
			delivered = false
			carrying = false
			gate_open = false
			_timer = 0.0
			_side = 0
	for item in get_children():
		item.free()
	mode = Mode.NONE

func _open(index: int, opened: bool) -> void:
	board.segments[index].visible = not opened
	board.shades[index].visible = not opened
	board.collisions[index].set_deferred("disabled", opened)

func _move_wall(original: Vector4i, replacement: Vector4i) -> void:
	var layout := MazeLayout.new()
	layout.walls = board.layout.walls.duplicate()
	layout.walls.erase(original)
	layout.walls[replacement] = true
	layout.marks = board.layout.marks
	if not layout._measure():
		push_error("Disconnected maze after moving wall %s to %s" % [original, replacement])
		return
	board.set_layout(layout)

func _build_gate() -> void:
	_move_wall(Vector4i(6, 4, 7, 4), Vector4i(6, 3, 6, 4))
	gate = board.layout.walls.keys().find(Vector4i(6, 3, 7, 3))
	for i in 3:
		var bar := Node3D.new()
		add_child(bar)
		bar.position = GATE + Vector3.UP * (0.28 + 0.18 * i)
		_bars.append(bar)
		var stripe := Board.sticker(bar, STRIPES, 0.88, Board.EYE)
		stripe.rotation = Vector3.ZERO
		stripe.position.z = 0.06
		var back := stripe.duplicate() as Sprite3D
		bar.add_child(back)
		back.position.z = -0.06
		var tile := Board.sticker(bar, STRIPES, 0.28, Board.PAPER)
		tile.position = Vector3(0.29 * (i - 1), 1.01 - bar.position.y, 0)
		tile.scale.y = 3
	for side: int in [-1, 1]:
		var rim := Board.sticker(self, RING, 0.25, Board.EYE)
		rim.position = GATE + Vector3(side * 0.34, 0.49, 0)
		rim.rotation = Vector3.ZERO
		var paper := Board.sticker(self, RING, 0.23, Board.PAPER)
		paper.position = GATE + Vector3(side * 0.36, 1.02, 0)
		_open_marks.append(rim)
		_open_marks.append(paper)
	if mode in [Mode.TEAR, Mode.TIMED]:
		_notice = Node3D.new()
		_notice.hide()
		add_child(_notice)
		var texture := preload("res://art/challenges/torn.svg") if mode == Mode.TEAR else preload("res://art/challenges/flaps.svg")
		for side: int in [-1, 1] if mode == Mode.TEAR else [0]:
			var badge := Board.sticker(_notice, texture, 0.88, Board.EYE)
			badge.rotation = Vector3.ZERO
			badge.position = GATE + Vector3(0, 0.46, side * 0.065)
		Board.sticker(_notice, texture, 0.88, Board.PAPER).position = GATE + Vector3.UP * 1.03
	if mode == Mode.TEAR:
		var seam := Board.sticker(self, SEAM, 0.77, Board.EYE)
		seam.rotation = Vector3.ZERO
		seam.position = GATE + Vector3.UP * 0.49
		_open_marks.append(seam)
		var top := Board.sticker(self, SEAM, 0.76, Board.PAPER)
		top.position = GATE + Vector3.UP * 1.01
		_open_marks.append(top)
	_set_gate(mode == Mode.TEAR)

func _set_gate(opened: bool) -> void:
	gate_open = opened
	_open(gate, opened)
	if mode != Mode.DELIVERY:
		_notice.visible = mode == Mode.TEAR and not opened
	for bar in _bars:
		bar.visible = not opened
	for mark in _open_marks:
		mark.visible = opened

func _build_station() -> void:
	for x in [0.0, 0.88]:
		for z in [-0.29, 0.29]:
			Board.sticker(self, STRIPES, 0.87, 1).position = STATION + Vector3(x, 0.01, z)
	_train = Node3D.new()
	add_child(_train)
	_train.position = STATION
	var train := Board.sticker(_train, ENGINE, 0.8, Board.EYE)
	train.position = Vector3(-0.38, 0.39, 0)
	train.rotation = Vector3(0, PI / 2, 0)
	Board.sticker(_train, ENGINE, 0.68, Board.PAPER).position = Vector3(-0.13, 0.08, 0)
	_parcel = Node3D.new()
	add_child(_parcel)
	_parcel.hide()
	for layer in [Board.PAPER, Board.EYE]:
		var cookie := MeshInstance3D.new()
		cookie.layers = layer
		_parcel.add_child(cookie)
		if layer == Board.PAPER:
			cookie.position = Vector3(0, 0.18, -0.24)
			cookie.rotation.x = -PI / 2
			cookie.scale = Vector3.ONE * 0.15
		else:
			cookie.position = Vector3(0, 0.41, -0.11)
			cookie.scale = Vector3.ONE * 0.02

	_sync_parcel()
	board.quality.changed.connect(_sync_parcel)

func _sync_parcel() -> void:
	for cookie: MeshInstance3D in _parcel.get_children():
		cookie.mesh = board.whole

func take_cookie(mouse: CharacterBody3D) -> bool:
	if mode not in [Mode.DELIVERY, Mode.TEAR]:
		return true
	if not carrying:
		carrying = true
		board.cookie.hide()
		_parcel.transform = mouse.transform
		_parcel.show()
		if mode == Mode.DELIVERY:
			_set_gate(true)
	return delivered

func step(delta: float, mouse: CharacterBody3D) -> bool:
	match mode:
		Mode.INK:
			_stamp(mouse.position)
		Mode.CHIPS:
			for bean in _beans:
				if bean.visible and mouse.position.distance_to(bean.position) <= 0.35:
					bean.hide()
					var chip := Board.sticker(board.cookie, BEAN, 0.58, 1)
					chip.rotation = Vector3.ZERO
					chip.position = Vector3(-0.45, 0.02, 0.01) if toppings.is_empty() else Vector3(0.34, -0.36, 0.01)
					toppings.append(chip)
		Mode.DELIVERY, Mode.TEAR, Mode.TIMED:
			if mode != Mode.DELIVERY:
				_update_gate(delta, mouse.position - GATE)
			if carrying:
				_parcel.transform = mouse.transform
				if not delivered and mouse.position.distance_to(STATION) <= 0.35:
					delivered = true
					_depart()
					return true
	return false

func _stamp(point: Vector3) -> void:
	var current := Vector2(point.x, point.z)
	var offset := current - Vector2(_cell)
	if absf(offset.x) <= 0.5 and absf(offset.y) <= 0.5:
		return
	var previous := _cell
	_cell = Vector2i(current.round())
	if _cell == PAD:
		for mark in prints.get_children():
			mark.free()
		ink = 6
	elif ink > 0:
		ink -= 1
		var step_dir := _cell - previous
		var paw := Board.sticker(prints, preload("res://art/challenges/print.svg"), 0.36, 1)
		paw.position = Vector3(_cell.x, 0.012, _cell.y)
		paw.rotate_y(atan2(-step_dir.x, -step_dir.y))

func _update_gate(delta: float, offset: Vector3) -> void:
	var gap := Vector2(absf(offset.x) - 0.5, absf(offset.z) - 0.05).max(Vector2.ZERO)
	var inside := gap.length_squared() <= 0.2 * 0.2
	if mode == Mode.TEAR:
		if not gate_open:
			return
		if inside and _side == 0:
			_side = int(signf(offset.z))
			for mark in _open_marks:
				mark.scale.x = 0.45
		elif not inside and _side != 0:
			if signf(offset.z) != _side:
				_set_gate(false)
				$"../Sounds".tear.play()
			else:
				for mark in _open_marks:
					mark.scale.x = 1
			_side = 0
		return
	_timer += delta
	if _timer >= 5.25:
		if inside:
			return
		_set_gate(false)
		_timer = 0
	elif _timer >= 4.5:
		if not _notice.visible:
			$"../Sounds".flip.play()
			for mark in _open_marks:
				mark.hide()
			_notice.show()
	elif _timer >= 3.0:
		if not gate_open:
			_set_gate(true)
	else:
		for i in 3:
			_bars[i].visible = i >= int(_timer)

func _depart() -> void:
	_parcel.hide()
	var cargo := _parcel.get_child(0).duplicate() as MeshInstance3D
	_train.add_child(cargo)
	cargo.position = Vector3(0, 0.20, -0.18)
	var load_eye := cargo.duplicate() as MeshInstance3D
	_train.add_child(load_eye)
	load_eye.layers = Board.EYE
	load_eye.position = Vector3(-0.36, 0.6, 0)
	load_eye.rotation = Vector3(0, PI / 2, 0)
	var departure := _train.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for piece: GeometryInstance3D in _train.get_children():
		var offset := Vector3.RIGHT * 1.45 if piece.layers == Board.PAPER else Vector3.FORWARD * 0.95
		departure.tween_property(piece, "position", piece.position + offset, 1.0)
	var whistle := AudioStreamPlayer.new()
	add_child(whistle)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var samples := PackedByteArray()
	samples.resize(22050)
	for i in 11025:
		var t := float(i) / stream.mix_rate
		var tone := sin(TAU * 740 * t) + 0.4 * sin(TAU * 980 * t)
		var volume := sin(TAU * t) * sin(TAU * t)
		samples.encode_s16(i * 2, int(6000 * tone * volume))
	stream.data = samples
	whistle.stream = stream
	whistle.play()
