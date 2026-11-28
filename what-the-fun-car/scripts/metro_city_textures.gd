extends RefCounted

static var _cache: Dictionary[String, ImageTexture] = {}


static func facade(style: int) -> ImageTexture:
	var key := "facade_%d" % style
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(256, 512, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4100 + style * 97
	match style:
		0:
			_paint_glass_curtain(img, rng, Color("3c6273"), Color("6c98a8"), Color("d7e8ee"), Color("233b46"))
		1:
			_paint_art_deco(img, rng, Color("dfd0b4"), Color("c6b391"), Color("2a424d"), Color("ead8ae"))
		2:
			_paint_brick_midrise(img, rng, Color("a25140"), Color("863d30"), Color("e8d9be"), Color("263d46"))
		3:
			_paint_modern_concrete(img, rng, Color("c4c1b7"), Color("9d9b92"), Color("314c59"), Color("f3d8a0"))
		4:
			_paint_shophouse(img, rng, Color("d8b06a"), Color("bf9452"), Color("f2e4c7"), Color("28474e"))
		_:
			_paint_dark_tower(img, rng, Color("293740"), Color("425866"), Color("d99852"), Color("f5d287"))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func sidewalk_tiles() -> ImageTexture:
	var key := "sidewalk"
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7711
	img.fill(Color("cfc9bc"))
	for y in range(256):
		for x in range(256):
			var seam_x := (x % 64) < 3
			var seam_y := (y % 64) < 3
			var grain := rng.randf_range(-0.025, 0.025)
			var tile_var := float(((x / 64) * 7 + (y / 64) * 13) % 5 - 2) * 0.012
			var c := Color("cfc9bc")
			if seam_x or seam_y:
				c = Color("9f9a8f")
			else:
				c = Color(
					clampf(c.r + grain + tile_var, 0.0, 1.0),
					clampf(c.g + grain + tile_var, 0.0, 1.0),
					clampf(c.b + grain + tile_var, 0.0, 1.0),
					1.0
				)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func alley_cobble() -> ImageTexture:
	var key := "alley_cobble"
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9031
	img.fill(Color("5d5750"))
	var row_h := 16
	var brick_w := 32
	for y in range(256):
		var row := y / row_h
		var offset := (row % 2) * (brick_w / 2)
		var local_y := y % row_h
		for x in range(256):
			var sx := (x + offset) % 256
			var col := sx / brick_w
			var local_x := sx % brick_w
			if local_y < 2 or local_x < 2:
				img.set_pixel(x, y, Color("3c3936"))
			else:
				var tone := float((row * 17 + col * 31) % 7 - 3) * 0.022 + rng.randf_range(-0.018, 0.018)
				var base := Color("76675b") if (row + col) % 3 == 0 else Color("66605a")
				img.set_pixel(x, y, Color(
					clampf(base.r + tone, 0.0, 1.0),
					clampf(base.g + tone, 0.0, 1.0),
					clampf(base.b + tone, 0.0, 1.0),
					1.0
				))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _paint_glass_curtain(img: Image, rng: RandomNumberGenerator, spandrel: Color, glass: Color, glint: Color, mullion: Color) -> void:
	img.fill(spandrel)
	var floors := 8
	var cols := 6
	var fh := 512 / floors
	var cw := 256 / cols
	for f in range(floors):
		var y0 := f * fh
		_fill_rect(img, 0, y0, 256, 16, spandrel)
		_fill_rect(img, 0, y0 + 16, 256, 4, mullion)
		for c in range(cols):
			var x0 := c * cw
			var pane_tint := glass.lightened(rng.randf_range(-0.09, 0.12))
			if rng.randf() < 0.22:
				pane_tint = pane_tint.lerp(Color("f4d498"), 0.42)
			_fill_rect(img, x0 + 3, y0 + 20, cw - 6, fh - 23, pane_tint)
			_fill_rect(img, x0 + 5, y0 + 22, cw - 10, 8, glint.lerp(pane_tint, 0.45))
			_fill_rect(img, x0, y0, 3, fh, mullion)
			_fill_rect(img, x0 + cw - 3, y0, 3, fh, mullion)


static func _paint_art_deco(img: Image, rng: RandomNumberGenerator, stone: Color, shade: Color, window: Color, warm: Color) -> void:
	img.fill(stone)
	var floors := 8
	var cols := 5
	var fh := 512 / floors
	var cw := 256 / cols
	for c in range(cols):
		var x0 := c * cw
		_fill_rect(img, x0, 0, 8, 512, shade)
		_fill_rect(img, x0 + 8, 0, 3, 512, stone.lightened(0.08))
	for f in range(floors):
		var y0 := f * fh
		_fill_rect(img, 0, y0, 256, 10, shade)
		for c in range(cols):
			var x0 := c * cw
			var lit := rng.randf() < 0.28
			var wcol := warm.lerp(window, 0.35) if lit else window.lightened(rng.randf_range(-0.05, 0.1))
			_fill_rect(img, x0 + 14, y0 + 16, cw - 24, fh - 24, wcol)
			_fill_rect(img, x0 + 14, y0 + 14, cw - 24, 3, shade.darkened(0.15))
			_fill_rect(img, x0 + 12, y0 + fh - 8, cw - 20, 4, stone.lightened(0.1))


static func _paint_brick_midrise(img: Image, rng: RandomNumberGenerator, brick: Color, mortar: Color, lintel: Color, glass: Color) -> void:
	img.fill(brick)
	for y in range(0, 512, 8):
		_fill_rect(img, 0, y, 256, 1, mortar)
	var floors := 8
	var cols := 5
	var fh := 512 / floors
	var cw := 256 / cols
	for f in range(floors):
		var y0 := f * fh
		_fill_rect(img, 0, y0, 256, 5, lintel.darkened(0.08))
		for c in range(cols):
			var x0 := c * cw
			var lit := rng.randf() < 0.30
			var wcol := Color("f0cf8c") if lit else glass.lightened(rng.randf_range(-0.06, 0.08))
			_fill_rect(img, x0 + 11, y0 + 11, cw - 22, 5, lintel)
			_fill_rect(img, x0 + 12, y0 + 16, cw - 24, fh - 26, wcol)
			_fill_rect(img, x0 + 12, y0 + 16 + (fh - 26) / 2, cw - 24, 3, lintel)
			_fill_rect(img, x0 + 10, y0 + fh - 10, cw - 20, 4, lintel)


static func _paint_modern_concrete(img: Image, rng: RandomNumberGenerator, slab: Color, recess: Color, glass: Color, warm: Color) -> void:
	img.fill(slab)
	var floors := 8
	var fh := 512 / floors
	for f in range(floors):
		var y0 := f * fh
		_fill_rect(img, 0, y0, 256, 20, slab)
		_fill_rect(img, 0, y0 + 20, 256, 4, recess)
		for seg in range(8):
			var x0 := seg * 32
			var wcol := warm.lerp(glass, 0.32) if rng.randf() < 0.25 else glass.lightened(rng.randf_range(-0.06, 0.11))
			_fill_rect(img, x0 + 2, y0 + 24, 28, fh - 28, wcol)
			_fill_rect(img, x0, y0 + 24, 2, fh - 28, recess)
		_fill_rect(img, 0, y0 + fh - 4, 256, 4, slab.lightened(0.06))


static func _paint_shophouse(img: Image, rng: RandomNumberGenerator, plaster: Color, trim: Color, frame: Color, glass: Color) -> void:
	img.fill(plaster)
	var floors := 8
	var cols := 4
	var fh := 512 / floors
	var cw := 256 / cols
	for f in range(floors):
		var y0 := f * fh
		_fill_rect(img, 0, y0, 256, 7, trim)
		for c in range(cols):
			var x0 := c * cw
			var lit := rng.randf() < 0.32
			var wcol := Color("f5da99") if lit else glass.lightened(rng.randf_range(-0.04, 0.1))
			_fill_rect(img, x0 + 11, y0 + 14, cw - 22, fh - 22, frame)
			_fill_rect(img, x0 + 15, y0 + 18, cw - 30, fh - 30, wcol)
			_fill_rect(img, x0 + cw / 2 - 1, y0 + 18, 3, fh - 30, frame)
			_fill_rect(img, x0 + 15, y0 + 18 + (fh - 30) / 2, cw - 30, 3, frame)


static func _paint_dark_tower(img: Image, rng: RandomNumberGenerator, steel: Color, glass: Color, copper: Color, warm: Color) -> void:
	img.fill(steel)
	var floors := 8
	var cols := 6
	var fh := 512 / floors
	var cw := 256 / cols
	for f in range(floors):
		var y0 := f * fh
		_fill_rect(img, 0, y0, 256, 12, steel)
		_fill_rect(img, 0, y0 + 12, 256, 3, copper)
		for c in range(cols):
			var x0 := c * cw
			var lit := rng.randf() < 0.34
			var wcol := warm.lerp(glass, 0.28) if lit else glass.lightened(rng.randf_range(-0.08, 0.10))
			_fill_rect(img, x0 + 4, y0 + 18, cw - 8, fh - 22, wcol)


static func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, color: Color) -> void:
	var x_end := mini(img.get_width(), x0 + w)
	var y_end := mini(img.get_height(), y0 + h)
	for y in range(maxi(0, y0), y_end):
		for x in range(maxi(0, x0), x_end):
			img.set_pixel(x, y, color)
