extends RefCounted

const SETS := [
	["cardboard", "紙箱王國", Color("c68f56")],
	["cheese", "起司世界", Color("eaa12e")],
]

var colors: Array[Texture2D] = []
var detail: Texture2D

func prepare(id: int) -> bool:
	var path := "res://art/%s" % SETS[id][0]
	if not ResourceLoader.exists(path + ".png") or not ResourceLoader.exists(path + "_detail.png"):
		return false
	var atlas := load(path + ".png") as Texture2D
	detail = load(path + "_detail.png") as Texture2D
	if not atlas or not detail:
		return false
	var image := atlas.get_image()
	colors = [null, null, atlas]
	for level in [1, 0]:
		image.shrink_x2()
		image.generate_mipmaps()
		colors[level] = ImageTexture.create_from_image(image)
	return true

static func faces(layout: MazeLayout, edge: Vector4i) -> Vector2i:
	var vertical := edge.x == edge.z
	var step := Vector4i(0, 1, 0, 1) if vertical else Vector4i(1, 0, 1, 0)
	var origin := edge
	var index := 0
	while layout.walls.has(origin - step):
		origin -= step
		index += 1
	var start := origin.x + 2 * origin.y + layout.puzzle_seed + (index >> 1)
	var directions := Vector2i(1, 3) if vertical else Vector2i(2, 0)
	return (Vector2i.ONE * (start % 3) + directions) % 3
