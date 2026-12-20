extends Control

const PAPER := Color("faedce")
const INK := Color("152d35")
const TEAL := Color("368d8a")
const CORAL := Color("d54f2d")
const GOLD := Color("dfa041")

var mesa := false
var pine := false
var room := false
var city := false
var zhushan := false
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
	draw_rect(Rect2(12, 12, size.x - 24, size.y - 34), Color(INK, 0.22), false, 1.5)
	draw_rect(Rect2(16, 16, size.x - 32, size.y - 42), Color(INK, 0.11), false, 1.0)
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
	draw_rect(Rect2(48, 37, 170, 96), Color("9ac2d1") if city else (Color("f1d596") if room else (Color("ecc775") if mesa else Color("76b9bc"))))
	if town:
		_draw_town_stamp()
	elif room:
		_draw_room_stamp()
	elif city:
		_draw_city_stamp()
	elif zhushan:
		_draw_zhushan_stamp()
	elif pine:
		draw_circle(Vector2(188, 55), 11, Color("fff3c8"))
		_polygon([Vector2(48, 98), Vector2(74, 71), Vector2(98, 83), Vector2(124, 58), Vector2(156, 77), Vector2(184, 54), Vector2(218, 82), Vector2(218, 133), Vector2(48, 133)], Color("88a6a3"))
		_polygon([Vector2(48, 110), Vector2(93, 65), Vector2(112, 82), Vector2(144, 48), Vector2(207, 100), Vector2(218, 99), Vector2(218, 133), Vector2(48, 133)], Color("647d7a"))
		_polygon([Vector2(144, 48), Vector2(207, 100), Vector2(218, 99), Vector2(218, 133), Vector2(152, 133), Vector2(138, 78)], Color("4f6664"))
		_polygon([Vector2(123, 71), Vector2(144, 48), Vector2(166, 67), Vector2(150, 62), Vector2(142, 68), Vector2(137, 62)], PAPER)
		_polygon([Vector2(82, 76), Vector2(93, 65), Vector2(105, 76), Vector2(96, 73), Vector2(90, 77)], PAPER)
		_polygon([Vector2(48, 103), Vector2(87, 91), Vector2(125, 106), Vector2(163, 95), Vector2(218, 84), Vector2(218, 133), Vector2(48, 133)], Color("51785e"))
		draw_polyline(PackedVector2Array([Vector2(94, 131), Vector2(128, 118), Vector2(114, 111), Vector2(147, 101)]), GOLD, 3.0, true)
		for tree: Vector2 in [Vector2(65, 116), Vector2(79, 108), Vector2(178, 104), Vector2(194, 111), Vector2(207, 117)]:
			_polygon([tree + Vector2(-7, 0), tree + Vector2(0, -16), tree + Vector2(7, 0)], INK)
			_polygon([tree + Vector2(-5.5, -9), tree + Vector2(0, -24), tree + Vector2(5.5, -9)], INK)
	elif not service.is_empty():
		_draw_service_stamp()
	elif mesa:
		draw_arc(Vector2(186, 63), 24.5, 0.0, TAU, 32, Color(1.0, 0.93, 0.72, 0.55), 1.6, true)
		draw_circle(Vector2(186, 63), 20, Color("fae6a8"))
		_polygon([Vector2(48, 96), Vector2(64, 74), Vector2(88, 74), Vector2(98, 96)], Color("cf794e"))
		_polygon([Vector2(48, 106), Vector2(81, 84), Vector2(95, 60), Vector2(146, 59), Vector2(162, 76), Vector2(183, 117), Vector2(218, 121), Vector2(218, 133), Vector2(48, 133)], Color("b65339"))
		draw_line(Vector2(92, 69), Vector2(153, 69), Color("8d3825"), 2.0)
		draw_line(Vector2(84, 79), Vector2(163, 79), Color("df8b4e"), 1.8)
		draw_line(Vector2(68, 90), Vector2(170, 90), Color("8d3825"), 2.0)
		_polygon([Vector2(48, 116), Vector2(88, 91), Vector2(131, 103), Vector2(151, 117), Vector2(218, 107), Vector2(218, 133), Vector2(48, 133)], Color("e09b52"))
		draw_polyline(PackedVector2Array([Vector2(72, 131), Vector2(108, 118), Vector2(137, 112), Vector2(164, 121)]), Color("fae6a8"), 2.2, true)
		draw_line(Vector2(188, 124), Vector2(188, 88), INK, 5, true)
		draw_polyline(PackedVector2Array([Vector2(176, 95), Vector2(176, 105), Vector2(188, 111), Vector2(198, 103), Vector2(198, 93)]), INK, 4, true)
	else:
		draw_circle(Vector2(185, 60), 19.5, Color(1.0, 0.96, 0.78, 0.34))
		draw_circle(Vector2(185, 60), 15, Color("fff2bd"))
		_polygon([Vector2(182, 68), Vector2(136, 56), Vector2(136, 74)], Color(1.0, 0.96, 0.78, 0.24))
		_polygon([Vector2(184, 68), Vector2(218, 60), Vector2(218, 74)], Color(1.0, 0.96, 0.78, 0.22))
		for gull: Vector2 in [Vector2(128, 51), Vector2(147, 45), Vector2(159, 54)]:
			draw_polyline(PackedVector2Array([gull + Vector2(-6, 1), gull + Vector2(-2, -2), gull, gull + Vector2(2, -2), gull + Vector2(6, 1)]), INK, 1.5, true)
		draw_rect(Rect2(48, 90, 170, 43), Color("237f89"))
		for index in range(5):
			var wave := Vector2(102 + index * 18, 105 + index % 2 * 13)
			draw_line(wave, wave + Vector2(12, -2), Color("c8e0d0"), 2.0, true)
		_polygon([Vector2(48, 60), Vector2(96, 63), Vector2(119, 78), Vector2(147, 92), Vector2(124, 107), Vector2(75, 112), Vector2(48, 130)], Color("e3a051"))
		_polygon([Vector2(48, 60), Vector2(98, 63), Vector2(121, 78), Vector2(82, 74), Vector2(48, 80)], Color("376a5d"))
		_polygon([Vector2(61, 105), Vector2(83, 99), Vector2(125, 102), Vector2(118, 115), Vector2(90, 116), Vector2(48, 132)], Color("9c6548"))
		draw_polyline(PackedVector2Array([Vector2(56, 129), Vector2(93, 116), Vector2(122, 115), Vector2(148, 93)]), Color("e8f4ec"), 1.8, true)
		_polygon([Vector2(146, 123), Vector2(171, 109), Vector2(192, 109), Vector2(206, 124)], Color("615f58"))
		_polygon([Vector2(174, 111), Vector2(177, 69), Vector2(187, 69), Vector2(191, 111)], Color("f8ead3"))
		draw_rect(Rect2(176, 78, 13, 10), CORAL)
		draw_rect(Rect2(175, 98, 15, 8), CORAL)
		draw_rect(Rect2(179, 64, 7, 5), Color("fff2bd"))
		_polygon([Vector2(174, 70), Vector2(183, 60), Vector2(191, 70)], INK)
	draw_rect(Rect2(48, 37, 170, 96), Color(INK, 0.35), false, 1.0)
	_draw_postmark(Vector2(218.0, 80.0))
	for row in range(4):
		var wave := PackedVector2Array()
		for index in range(54):
			var x := float(index) * 1.5
			wave.append(Vector2(241.0 + x, 62.0 + row * 12.0 + sin(x * 0.10) * 4.0))
		draw_polyline(wave, INK, 2.0, true)

func _draw_postmark(center: Vector2) -> void:
	var stamp_ink := Color(INK, 0.88)
	draw_circle(center, 21.5, Color(PAPER, 0.32))
	draw_arc(center, 20.5, 0.0, TAU, 40, stamp_ink, 2.0, true)
	draw_arc(center, 13.5, 0.0, TAU, 32, stamp_ink, 1.4, true)
	draw_line(center + Vector2(-12.5, -3.8), center + Vector2(12.5, -3.8), stamp_ink, 1.4, true)
	draw_line(center + Vector2(-12.5, 3.8), center + Vector2(12.5, 3.8), stamp_ink, 1.4, true)
	for tick in range(5):
		var tx := -8.0 + float(tick) * 4.0
		draw_line(center + Vector2(tx, -1.6), center + Vector2(tx + 1.2, 1.6), stamp_ink, 1.3, true)
	for index in range(16):
		var angle := float(index) * TAU / 16.0
		if absf(sin(angle)) < 0.32:
			continue
		var dir := Vector2.RIGHT.rotated(angle)
		draw_line(center + dir * 15.2, center + dir * 18.6, stamp_ink, 1.4, true)

func _stripes(y: float) -> void:
	for index in range(6):
		var x := index * size.x / 6.0
		_polygon([Vector2(x, y + 14), Vector2(x + 35, y + 14), Vector2(x + 55, y), Vector2(x + 20, y)], TEAL if index % 2 == 0 else GOLD)

func _draw_town_stamp() -> void:
	draw_rect(Rect2(48, 37, 170, 96), Color("83b9ad"))
	draw_circle(Vector2(189, 57), 16.5, Color(1.0, 0.92, 0.70, 0.32))
	draw_circle(Vector2(189, 57), 13, Color("ffdfa0"))
	for gull: Vector2 in [Vector2(108, 49), Vector2(122, 44)]:
		draw_polyline(PackedVector2Array([gull + Vector2(-5, 1), gull + Vector2(-2, -2), gull, gull + Vector2(2, -2), gull + Vector2(5, 1)]), INK, 1.4, true)
	draw_rect(Rect2(48, 111, 170, 22), Color("406f61"))
	for ripple in range(3):
		var rx := 54.0 + ripple * 48.0
		draw_line(Vector2(rx, 121 + (ripple % 2) * 4), Vector2(rx + 16, 121 + (ripple % 2) * 4), Color(PAPER, 0.45), 1.5)
	_polygon([Vector2(81, 133), Vector2(119, 84), Vector2(132, 84), Vector2(169, 133)], INK)
	draw_line(Vector2(124, 92), Vector2(125, 100), PAPER, 2.5)
	draw_line(Vector2(125, 108), Vector2(127, 122), PAPER, 2.5)
	for index in range(3):
		var x := 53.0 + index * 21.0
		var y := 87.0 - index * 3.0
		draw_rect(Rect2(x, y, 18, 31), PAPER if index % 2 == 0 else GOLD)
		_polygon([Vector2(x - 1, y - 4), Vector2(x + 9, y - 11), Vector2(x + 19, y - 4)], CORAL)
		draw_rect(Rect2(x, y - 5, 18, 4), CORAL)
		draw_rect(Rect2(x + 3, y + 5, 4, 6), INK)
		draw_rect(Rect2(x + 11, y + 5, 4, 6), INK)
		draw_rect(Rect2(x + 3, y + 13, 4, 5), INK)
		draw_rect(Rect2(x + 11, y + 13, 4, 5), INK)
		draw_rect(Rect2(x + 3, y + 21, 13, 5), TEAL)
	draw_rect(Rect2(158, 81, 43, 35), CORAL)
	_polygon([Vector2(154, 83), Vector2(179, 66), Vector2(205, 83)], INK)
	draw_circle(Vector2(179, 76), 3.0, GOLD)
	draw_rect(Rect2(162, 86, 6, 8), INK)
	draw_rect(Rect2(191, 86, 6, 8), INK)
	draw_rect(Rect2(171, 94, 16, 22), PAPER)
	draw_line(Vector2(179, 94), Vector2(179, 116), INK, 1.4)
	draw_line(Vector2(171, 104), Vector2(187, 104), INK, 1.4)
	draw_rect(Rect2(135, 57, 10, 45), GOLD)
	_polygon([Vector2(131, 52), Vector2(140, 42), Vector2(149, 52)], INK)
	draw_rect(Rect2(131, 52, 18, 8), INK)
	draw_circle(Vector2(140, 66), 4, PAPER)
	draw_polyline(PackedVector2Array([Vector2(140, 63.5), Vector2(140, 66), Vector2(142.2, 66.8)]), INK, 1.2, true)

func _draw_room_stamp() -> void:
	draw_rect(Rect2(48, 37, 170, 96), Color("efe0c2"))
	draw_rect(Rect2(60, 42, 62, 46), Color("fff1be"))
	draw_rect(Rect2(60, 42, 62, 46), PAPER, false, 2.5)
	draw_line(Vector2(91, 42), Vector2(91, 88), PAPER, 2.0)
	draw_line(Vector2(60, 65), Vector2(122, 65), PAPER, 2.0)
	_polygon([Vector2(64, 46), Vector2(120, 46), Vector2(182, 133), Vector2(102, 133)], Color(1.0, 0.94, 0.72, 0.30))
	draw_rect(Rect2(48, 86, 170, 6), Color("c58e52"))
	draw_rect(Rect2(48, 108, 170, 25), Color("c88a4c"))
	for row in range(3):
		var y := 115.0 + row * 7.0
		draw_line(Vector2(48, y), Vector2(218, y), Color("8a572c"), 1.2)
	_polygon([Vector2(100, 86), Vector2(103, 66), Vector2(119, 66), Vector2(122, 86)], CORAL)
	for leaf: Vector2 in [Vector2(104, 62), Vector2(111, 56), Vector2(118, 62)]:
		draw_circle(leaf, 6.5, Color("4d864c"))
	draw_rect(Rect2(138, 88, 22, 22), TEAL)
	draw_rect(Rect2(160, 88, 22, 22), CORAL)
	draw_rect(Rect2(149, 66, 22, 22), GOLD)
	_polygon([Vector2(147, 66), Vector2(160, 52), Vector2(173, 66)], CORAL)
	draw_rect(Rect2(58, 101, 52, 11), Color("33736b"))
	draw_rect(Rect2(61, 105, 46, 4), PAPER)
	_polygon([Vector2(74, 118), Vector2(90, 118), Vector2(104, 86), Vector2(92, 86)], Color("e2bc7b"))


func _draw_city_stamp() -> void:
	draw_rect(Rect2(48, 37, 170, 96), Color("8cb8cc"))
	draw_circle(Vector2(186, 56), 14.0, Color("ffe9a6"))
	var towers := [
		[52, 66, 22, 46, Color("3c6273")],
		[72, 54, 24, 58, Color("29414d")],
		[94, 44, 26, 68, TEAL],
		[118, 60, 22, 52, CORAL],
		[138, 49, 24, 63, GOLD],
		[160, 64, 26, 48, Color("3c6273")],
		[184, 58, 30, 54, Color("243b46")],
	]
	for t: Array in towers:
		draw_rect(Rect2(t[0], t[1], t[2], t[3]), t[4])
		for row in range(t[1] + 5, t[1] + t[3] - 8, 8):
			for col in range(t[0] + 4, t[0] + t[2] - 5, 6):
				draw_rect(Rect2(col, row, 3, 4), PAPER if (row + col) % 3 != 0 else GOLD)
	draw_line(Vector2(107, 44), Vector2(107, 38), INK, 2.0)
	draw_rect(Rect2(48, 110, 170, 23), INK)
	for x in range(54, 212, 18):
		draw_line(Vector2(x, 121), Vector2(x + 9, 121), GOLD, 2.2)
	draw_rect(Rect2(194, 82, 3, 30), PAPER)
	draw_rect(Rect2(191, 78, 9, 18), INK)
	draw_circle(Vector2(195.5, 82), 2.0, CORAL)
	draw_circle(Vector2(195.5, 87), 2.0, GOLD)
	draw_circle(Vector2(195.5, 92), 2.0, Color("5ef2a0"))


func _draw_zhushan_stamp() -> void:
	draw_circle(Vector2(161, 59), 15, Color("ffe6a4"))
	_polygon([Vector2(48, 74), Vector2(87, 52), Vector2(104, 61), Vector2(130, 54), Vector2(167, 73), Vector2(200, 52), Vector2(218, 60), Vector2(218, 99), Vector2(48, 99)], Color("51887a"))
	_polygon([Vector2(48, 86), Vector2(82, 71), Vector2(119, 81), Vector2(159, 65), Vector2(180, 72), Vector2(218, 62), Vector2(218, 99), Vector2(48, 99)], Color("306253"))
	draw_rect(Rect2(48, 94, 170, 39), Color("7da35f"))
	for index in 3:
		var x := 54 + index * 21
		var roof := 60 if index == 1 else 69
		draw_rect(Rect2(x, roof, 21, 97 - roof), GOLD if index == 1 else PAPER)
		draw_rect(Rect2(x - 1, roof - 2, 23, 3), INK)
		for y in range(roof + 4, 82, 9):
			draw_rect(Rect2(x + 3, y, 6, 6), INK)
			draw_rect(Rect2(x + 11, y, 7, 6), INK)
		draw_rect(Rect2(x + 2, 85, 17, 12), Color("245575"))
		for y in [88, 91, 94]:
			draw_rect(Rect2(x + 2, y, 17, 1), Color("5a99ac"))
		draw_rect(Rect2(x - 1, 82, 23, 4), CORAL if index == 1 else TEAL)
	for tree: Vector2 in [Vector2(158, 85), Vector2(178, 78), Vector2(199, 90)]:
		draw_line(tree, tree + Vector2(0, 18), INK, 3)
		draw_circle(tree, 11, Color("8daa50"))
		draw_circle(tree + Vector2(4, 4), 9, Color("477847"))
	_polygon([Vector2(55, 133), Vector2(124, 90), Vector2(142, 90), Vector2(211, 133)], INK)
	for side in [-1, 1]:
		draw_line(Vector2(133 + side, 96), Vector2(133 + side * 2, 133), GOLD, 1.5)
		draw_line(Vector2(133 + side * 12, 96), Vector2(133 + side * 60, 133), PAPER, 1.5)
		var far_end := Vector2(133 + side * 16, 91)
		var near_end := Vector2(133 + side * 85, 115)
		_polygon([far_end, near_end, near_end + Vector2(0, 18), Vector2(133 + side * 68, 133), far_end + Vector2(0, 5)], CORAL)
		for t: float in [0.08, 0.22, 0.40, 0.63, 0.89]:
			draw_arc(far_end.lerp(near_end, t), 2 + 5 * t, 0.0, TAU, 20, PAPER, 1.2 + t, true)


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
