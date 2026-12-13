extends SceneTree

const Board := preload("res://board.gd")
const Picker := preload("res://theme_picker.gd")
const Themes := preload("res://themes.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, context: String) -> void:
	if not ok:
		push_error(context)
		failures += 1

func _run() -> void:
	var large_seed := MazeLayout.generate(MazeLayout.Tier.STANDARD, 0xffffffff)
	check(Themes.faces(large_seed, Vector4i(0, 0, 1, 0)) == Vector2i(2, 0), "Unsigned seed face rotation")
	var board := Board.new()
	root.add_child(board)
	var picker := Picker.new()
	root.add_child(picker)
	check(board.theme_id == 0, "Default theme")
	picker.open(board)
	picker._preview(1)
	picker._select(2, 0)
	picker.cancel()
	check(board.quality.locks == board.quality.AUTO and board.theme_id == 0, "Cancelled preview")
	board.set_layout(large_seed)
	check(board._paper.get_shader_parameter("pattern_seed") == Vector2i(65535, 65535), "Unsigned floor seed")
	check(board.segments[0].material_override.get_shader_parameter("pattern_seed") == Vector2i(65535, 65535), "Unsigned wall seed")
	for maze: MazeLayout in [MazeLayout.tutorial(), MazeLayout.generate(MazeLayout.Tier.EASY, 1)]:
		board.set_layout(maze)
		check(board._paper.get_shader_parameter("pattern_seed") == Vector2i(maze.puzzle_seed, 0), "Update floor seed")
		var edges := maze.walls.keys()
		var marks := board.signs.get_children()
		for x in [0, 2, 4]:
			var edge := Vector4i(x, 0, x + 1, 0)
			var face: Vector2i = board.segments[edges.find(edge)].material_override.get_shader_parameter("faces")
			check(face.x == (2 + (x >> 1) + maze.puzzle_seed) % 3, "North boundary %d" % x)
		var hole := edges.find(Vector4i(12, 0, 12, 1))
		if hole >= 0:
			board.set_peephole(hole, true)
		for id in Themes.SETS.size():
			picker.open(board)
			picker._apply(id)
			check(not picker.visible and board.theme_id == id, "Apply theme %d" % id)
			for level in 3:
				board.quality.configure(Vector3i.ONE * level)
				var shader := board.segments[0].material_override as ShaderMaterial
				check(shader.get_shader_parameter("pattern_seed") == Vector2i(maze.puzzle_seed, 0), "Retain wall seed")
				var atlas := shader.get_shader_parameter("atlas") as Texture2D
				check(atlas.get_width() == 512 << level, "Atlas tier %d" % level)
				check((shader.get_shader_parameter("detail") != null) == (level > 0), "Detail map")
				var faces := board.whole.get_faces().size() / 3.0
				check(faces <= [80, 400, 1200][level], "Cookie budget")
				check(board.cookie.mesh == board.whole, "Whole cookie")
				check(board.signs.get_children() == marks, "Landmark identities")
				check(board.layout == maze and maze.walls.keys() == edges, "Wall topology")
				for i in edges.size():
					check(board.collisions[i].transform == board.segments[i].transform, "Collision alignment")
					if i == hole:
						check(board.segments[i].material_override.get_shader_parameter("peephole"), "Peephole")
		board.cookie.mesh = board.bitten
		board.quality.configure(Vector3i(2, 1, 0))
		check(board.cookie.mesh == board.bitten and board.bitten.get_faces().size() <= 240, "Mixed tiers")
		board.cookie.mesh = board.whole
	print("Theme checks: ", Themes.SETS.size(), " themes, 2 maps, 3 levels, failures: ", failures)
	quit(int(failures > 0))
