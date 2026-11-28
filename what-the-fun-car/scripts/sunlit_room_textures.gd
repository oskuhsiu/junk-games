extends RefCounted

static var _cache: Dictionary[String, ImageTexture] = {}


static func striped_rug() -> ImageTexture:
	if _cache.has("rug"):
		return _cache["rug"]
	var width := 512
	var height := 512
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	var cream := Color("f0e2c6")
	var cream_soft := Color("e5d4b2")
	var sage := Color("76a593")
	var teal := Color("4f847c")
	var coral := Color("cc5a42")
	var ochre := Color("dda44a")
	var navy := Color("3b5d69")
	for y in height:
		var v := float(y) / float(height)
		var band := cream
		var stripe := fmod(v * 6.0, 1.0)
		if stripe < 0.08:
			band = coral
		elif stripe < 0.13:
			band = cream
		elif stripe < 0.24:
			band = sage
		elif stripe < 0.27:
			band = teal
		elif stripe < 0.44:
			band = cream
		elif stripe < 0.48:
			band = ochre
		elif stripe < 0.56:
			band = cream_soft
		elif stripe < 0.62:
			band = navy
		elif stripe < 0.68:
			band = cream
		elif stripe < 0.78:
			band = sage
		elif stripe < 0.84:
			band = coral
		if v < 0.045 or v > 0.955:
			band = ochre if (y / 4) % 2 == 0 else cream_soft
		for x in width:
			var u := float(x) / float(width)
			var color := band
			if u < 0.032 or u > 0.968:
				color = cream_soft.darkened(0.06)
			var weave := 0.95 + 0.05 * sin(float(x) * 1.4 + float(y % 4) * 1.57)
			var warp := 0.97 + 0.03 * cos(float(y) * 1.8)
			var grain := fposmod(sin(float(x) * 12.9898 + float(y) * 78.233) * 43758.5453, 1.0)
			var shade := weave * warp * (0.97 + grain * 0.05)
			image.set_pixel(x, y, Color(
				clampf(color.r * shade, 0.0, 1.0),
				clampf(color.g * shade, 0.0, 1.0),
				clampf(color.b * shade, 0.0, 1.0),
				1.0
			))
	image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	_cache["rug"] = tex
	return tex


static func patchwork_quilt() -> ImageTexture:
	if _cache.has("quilt"):
		return _cache["quilt"]
	var size := 512
	var cells := 8
	var cell_px := size / cells
	var palette: Array[Color] = [
		Color("cf4f3c"), Color("e2a944"), Color("337c7c"), Color("f2e4c7"),
		Color("5b8a68"), Color("3c627b"), Color("db7d52"), Color("e7bc64")
	]
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		var cy := y / cell_px
		var ly := y % cell_px
		for x in size:
			var cx := x / cell_px
			var lx := x % cell_px
			var idx := (cx * 3 + cy * 5 + (cx + cy) % 2 * 2) % palette.size()
			var base: Color = palette[idx]
			var border := lx < 3 or lx >= cell_px - 3 or ly < 3 or ly >= cell_px - 3
			var stitch := (lx == 4 or lx == cell_px - 5) and (ly / 4) % 2 == 0
			stitch = stitch or ((ly == 4 or ly == cell_px - 5) and (lx / 4) % 2 == 0)
			var weave := 0.95 + 0.05 * sin(float(x) * 0.85) * cos(float(y) * 0.85)
			var puff := 1.0 - 0.14 * maxf(absf(float(lx) / float(cell_px) - 0.5), absf(float(ly) / float(cell_px) - 0.5))
			var c := base * weave * puff
			if border:
				c = c.darkened(0.24)
			elif stitch:
				c = c.lightened(0.18)
			image.set_pixel(x, y, Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0), 1.0))
	image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	_cache["quilt"] = tex
	return tex


static func maple_ruler() -> ImageTexture:
	if _cache.has("ruler"):
		return _cache["ruler"]
	var width := 512
	var height := 1024
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	var wood_a := Color("dfba7a")
	var wood_b := Color("cfa15f")
	var ink := Color("2e1a0c")
	var edge := Color("a87438")
	for y in height:
		var v := float(y) / float(height)
		for x in width:
			var u := float(x) / float(width)
			var grain := 0.5 + 0.5 * sin(u * 48.0 + sin(v * 14.0) * 1.4 + sin(u * 120.0) * 0.4)
			var color := wood_b.lerp(wood_a, grain * 0.70 + 0.30)
			if u < 0.025 or u > 0.975:
				color = edge
			elif absf(u - 0.24) < 0.007 or absf(u - 0.76) < 0.007:
				color = ink.lerp(color, 0.40)
			image.set_pixel(x, y, color)
	var ticks := 80
	for i in range(ticks + 1):
		var cy := roundi(float(i) / float(ticks) * float(height - 1))
		var major := i % 10 == 0
		var half := i % 5 == 0
		var tick_len := 108 if major else (76 if half else 48)
		var thickness := 7 if major else (5 if half else 3)
		for dy in range(-thickness / 2, thickness / 2 + 1):
			var py := clampi(cy + dy, 0, height - 1)
			for dx in range(10, 10 + tick_len):
				image.set_pixel(dx, py, ink)
				image.set_pixel(width - 1 - dx, py, ink)
	image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	_cache["ruler"] = tex
	return tex


static func corrugated_arch() -> ImageTexture:
	if _cache.has("arch"):
		return _cache["arch"]
	var width := 256
	var height := 256
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	var kraft_light := Color("cba06c")
	var kraft_dark := Color("9c7246")
	for y in height:
		for x in width:
			var flute := 0.5 + 0.5 * sin(float(y) / float(height) * TAU * 16.0)
			var fiber := fposmod(sin(float(x) * 19.3 + float(y) * 91.7) * 29173.1, 1.0)
			var c := kraft_dark.lerp(kraft_light, flute * 0.72 + 0.20) * (0.95 + fiber * 0.08)
			image.set_pixel(x, y, Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0), 1.0))
	image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	_cache["arch"] = tex
	return tex


static func book_pages() -> ImageTexture:
	if _cache.has("pages"):
		return _cache["pages"]
	var width := 64
	var height := 256
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	var cream := Color("f5ead0")
	var line := Color("cdb892")
	for y in height:
		var rib := 0.5 + 0.5 * sin(float(y) * 1.15)
		var base := line.lerp(cream, 0.55 + rib * 0.45)
		for x in width:
			var edge := 1.0 - 0.08 * sin(float(x) / float(width) * PI)
			var c := base * edge
			image.set_pixel(x, y, Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0), 1.0))
	image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	_cache["pages"] = tex
	return tex


static func wall_plaster() -> ImageTexture:
	if _cache.has("wall"):
		return _cache["wall"]
	var size := 256
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var warm_cream := Color("e5d3b3")
	var stripe := Color("dcc6a2")
	for y in size:
		for x in size:
			var band := 0.5 + 0.5 * sin(float(x) / float(size) * TAU * 8.0)
			var speckle := fposmod(sin(float(x) * 41.2 + float(y) * 73.9) * 17291.3, 1.0)
			var c := stripe.lerp(warm_cream, band * 0.65 + 0.35) * (0.98 + speckle * 0.03)
			image.set_pixel(x, y, Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0), 1.0))
	image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	_cache["wall"] = tex
	return tex
