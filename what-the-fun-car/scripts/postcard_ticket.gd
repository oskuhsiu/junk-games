extends Control

const PAPER := Color("faedce")
const INK := Color("152d35")
const TEAL := Color("368d8a")
const CORAL := Color("d54f2d")
const GOLD := Color("dfa041")

var mesa := false
var pine := false
var service := ""
var town := false
static var _paper_grain: ImageTexture

func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	if _paper_grain == null:
		var tile := Image.create_empty(192, 192, false, Image.FORMAT_RGBA8)
		tile.fill(Color.TRANSPARENT)
		var fleck := RandomNumberGenerator.new()
		fleck.seed = 134
		for index in range(810):
			tile.set_pixel(fleck.randi_range(0, 191), fleck.randi_range(0, 191), Color(0.29, 0.23, 0.12, fleck.randf_range(0.06, 0.18)))
		_paper_grain = ImageTexture.create_from_image(tile)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	draw_texture_rect(_paper_grain, Rect2(Vector2.ZERO, size), true)
	_stripes(size.y - 14.0)
	_polygon([Vector2(size.x - 115, 0), Vector2(size.x - 42, 0), Vector2(size.x - 161, 116), Vector2(size.x - 176, 116)], CORAL)
	_polygon([Vector2(size.x - 31, 0), Vector2(size.x, 0), Vector2(size.x, 37), Vector2(size.x - 162, 127)], TEAL)
	draw_rect(Rect2(39, 29, 188, 113), INK, false, 2)
	for x in range(45, 224, 10):
		draw_circle(Vector2(x, 29), 3.4, PAPER)
		draw_circle(Vector2(x, 142), 3.4, PAPER)
	for y in range(36, 142, 10):
		draw_circle(Vector2(39, y), 3.4, PAPER)
		draw_circle(Vector2(227, y), 3.4, PAPER)
	draw_rect(Rect2(48, 37, 170, 96), Color("ecc775") if mesa else Color("76b9bc"))
	if town:
		_draw_town_stamp()
	elif pine:
		_polygon([Vector2(48, 110), Vector2(93, 65), Vector2(112, 82), Vector2(144, 48), Vector2(207, 100), Vector2(218, 99), Vector2(218, 133), Vector2(48, 133)], Color("647d7a"))
		_polygon([Vector2(123, 71), Vector2(144, 48), Vector2(166, 67), Vector2(150, 62), Vector2(142, 68), Vector2(137, 62)], PAPER)
		_polygon([Vector2(48, 103), Vector2(87, 91), Vector2(125, 106), Vector2(163, 95), Vector2(218, 84), Vector2(218, 133), Vector2(48, 133)], Color("51785e"))
		draw_polyline(PackedVector2Array([Vector2(94, 131), Vector2(128, 118), Vector2(114, 111), Vector2(147, 101)]), GOLD, 3.0, true)
		for tree: Vector2 in [Vector2(65, 116), Vector2(79, 108), Vector2(194, 111), Vector2(207, 117)]:
			_polygon([tree + Vector2(-7, 0), tree + Vector2(0, -23), tree + Vector2(7, 0)], INK)
	elif not service.is_empty():
		_draw_service_stamp()
	elif mesa:
		draw_circle(Vector2(186, 63), 20, Color("fae6a8"))
		_polygon([Vector2(48, 106), Vector2(81, 84), Vector2(95, 60), Vector2(146, 59), Vector2(162, 76), Vector2(183, 117), Vector2(218, 121), Vector2(218, 133), Vector2(48, 133)], Color("b65339"))
		_polygon([Vector2(48, 116), Vector2(88, 91), Vector2(131, 103), Vector2(151, 117), Vector2(218, 107), Vector2(218, 133), Vector2(48, 133)], Color("e09b52"))
		draw_line(Vector2(188, 124), Vector2(188, 88), INK, 5, true)
		draw_polyline(PackedVector2Array([Vector2(176, 95), Vector2(176, 105), Vector2(188, 111), Vector2(198, 103), Vector2(198, 93)]), INK, 4, true)
	else:
		draw_circle(Vector2(185, 60), 15, Color("fff2bd"))
		draw_rect(Rect2(48, 90, 170, 43), Color("237f89"))
		for index in range(5):
			var wave := Vector2(102 + index * 18, 105 + index % 2 * 13)
			draw_line(wave, wave + Vector2(12, -2), Color("c8e0d0"), 2.0, true)
		_polygon([Vector2(48, 60), Vector2(96, 63), Vector2(119, 78), Vector2(147, 92), Vector2(124, 107), Vector2(75, 112), Vector2(48, 130)], Color("e3a051"))
		_polygon([Vector2(48, 60), Vector2(98, 63), Vector2(121, 78), Vector2(82, 74), Vector2(48, 80)], Color("376a5d"))
		_polygon([Vector2(61, 105), Vector2(83, 99), Vector2(125, 102), Vector2(118, 115), Vector2(90, 116), Vector2(48, 132)], Color("9c6548"))
		_polygon([Vector2(146, 123), Vector2(171, 109), Vector2(192, 109), Vector2(206, 124)], Color("615f58"))
		_polygon([Vector2(174, 111), Vector2(177, 69), Vector2(187, 69), Vector2(191, 111)], Color("f8ead3"))
		draw_rect(Rect2(176, 78, 13, 10), CORAL)
		draw_rect(Rect2(175, 98, 15, 8), CORAL)
		_polygon([Vector2(174, 70), Vector2(183, 62), Vector2(191, 70)], INK)
	for row in range(4):
		var wave := PackedVector2Array()
		for index in range(54):
			var x := float(index) * 1.5
			wave.append(Vector2(239.0 + x, 62.0 + row * 12.0 + sin(x * 0.10) * 4.0))
		draw_polyline(wave, INK, 2.0, true)

func _stripes(y: float) -> void:
	for index in range(6):
		var x := index * size.x / 6.0
		_polygon([Vector2(x, y + 14), Vector2(x + 35, y + 14), Vector2(x + 55, y), Vector2(x + 20, y)], TEAL if index % 2 == 0 else GOLD)

func _draw_town_stamp() -> void:
	draw_rect(Rect2(48, 37, 170, 96), Color("83b9ad"))
	draw_circle(Vector2(189, 57), 13, Color("ffdfa0"))
	draw_rect(Rect2(48, 111, 170, 22), Color("406f61"))
	_polygon([Vector2(81, 133), Vector2(119, 84), Vector2(132, 84), Vector2(169, 133)], INK)
	draw_line(Vector2(124, 92), Vector2(125, 100), PAPER, 2.5)
	draw_line(Vector2(125, 108), Vector2(127, 122), PAPER, 2.5)
	for index in range(3):
		var x := 53.0 + index * 21.0
		var y := 87.0 - index * 3.0
		draw_rect(Rect2(x, y, 18, 31), PAPER if index % 2 == 0 else GOLD)
		draw_rect(Rect2(x, y - 5, 18, 6), CORAL)
		draw_rect(Rect2(x + 5, y + 7, 5, 7), INK)
		draw_rect(Rect2(x + 3, y + 21, 13, 5), TEAL)
	draw_rect(Rect2(158, 81, 43, 35), CORAL)
	_polygon([Vector2(154, 83), Vector2(179, 66), Vector2(205, 83)], INK)
	draw_rect(Rect2(171, 94, 16, 22), PAPER)
	draw_rect(Rect2(135, 57, 10, 45), GOLD)
	draw_rect(Rect2(131, 52, 18, 8), INK)
	draw_circle(Vector2(140, 66), 4, PAPER)

func _draw_service_stamp() -> void:
	var field := Color("244557")
	var stamp_ink := Color("f9d781")
	if service == "fire_engine":
		field = Color("aa422b")
		stamp_ink = Color("ffdf98")
	elif service == "ambulance":
		field = Color("277778")
		stamp_ink = Color("d0efdc")
	draw_rect(Rect2(48, 37, 170, 96), field)
	for i in range(4):
		var y := 68.0 + i * 8.0
		draw_line(Vector2(52, y), Vector2(91 - i * 3, y), stamp_ink.darkened(0.25), 2)
		draw_line(Vector2(175 + i * 3, y), Vector2(214, y), stamp_ink.darkened(0.25), 2)
	match service:
		"patrol_car":
			_polygon([Vector2(99, 57), Vector2(133, 48), Vector2(167, 57), Vector2(163, 88), Vector2(153, 104), Vector2(133, 121), Vector2(113, 104), Vector2(103, 88)], stamp_ink)
			var star := PackedVector2Array()
			for i in range(10):
				star.append(Vector2(133, 82) + Vector2.UP.rotated(i * PI / 5.0) * (23.0 if i % 2 == 0 else 10.0))
			draw_colored_polygon(star, field)
		"fire_engine":
			_polygon([Vector2(104, 104), Vector2(99, 91), Vector2(102, 78), Vector2(117, 62), Vector2(117, 78), Vector2(130, 65), Vector2(138, 45), Vector2(146, 59), Vector2(150, 80), Vector2(160, 68), Vector2(168, 85), Vector2(165, 103), Vector2(153, 115), Vector2(123, 119)], stamp_ink)
			_polygon([Vector2(121, 104), Vector2(124, 90), Vector2(136, 76), Vector2(138, 92), Vector2(147, 87), Vector2(151, 98), Vector2(142, 109), Vector2(130, 111)], CORAL)
		"ambulance":
			draw_rect(Rect2(119, 51, 29, 67), stamp_ink)
			draw_rect(Rect2(100, 71, 67, 27), stamp_ink)
			draw_polyline(PackedVector2Array([Vector2(104, 85), Vector2(122, 85), Vector2(129, 75), Vector2(137, 96), Vector2(144, 85), Vector2(163, 85)]), field, 4, true)
		_:
			draw_rect(Rect2(110, 53, 46, 65), stamp_ink)
			draw_rect(Rect2(122, 49, 22, 9), CORAL)
			for row in 3:
				var y := 70.0 + row * 15
				draw_polyline(PackedVector2Array([Vector2(115, y), Vector2(118, y + 3), Vector2(124, y - 3)]), field, 2, true)
				draw_line(Vector2(130, y), Vector2(149, y), field, 2)

func _polygon(points: Array[Vector2], color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)
