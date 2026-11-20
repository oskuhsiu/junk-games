extends RefCounted

const FLIP_LEVEL := 3
const LEVEL_NAMES := [
	"弧牆初陣", "左翼踏鼓", "翻板長廊", "雙翼跳陣", "盾前鼓後",
	"右翼急行", "左右輪攻", "盾縫穿梭", "扇面合圍", "獨槌鼓長",
	"外翼折返", "三路盾陣", "跳兵接力", "鼓隊橫掃", "交錯重盾",
	"中央突圍", "雙翼夾擊", "逆向推進", "全線會戰", "雙槌鐘樓王",
]
const BRIEFS := [
	"從中央鼓兵開始，跟著鼓隊向兩翼轉移。", "守住左翼鼓隊，再接右側跳兵。",
	"沿弧面追擊橫隊，近牆時可啟動翻板。", "跳兵從兩翼成對逼近，留意起跳前的下巴。",
	"先拆前排盾兵的肩扣，再收拾後排鼓兵。", "壓住右翼縱隊，小心從內側切入的跳兵。",
	"左右兩翼輪流推進，跟著換邊。", "盾兵掩護跳兵，留意盾陣兩側。",
	"鼓隊從外翼往內合圍，最後守住中央。", "清空鼓隊，再拆鼓長槌臂、擊中胸扣。",
	"跟住外翼跳兵，再向中央折返。", "盾兵分守三路，瞄準抬盾時的肩扣。",
	"兩翼跳兵輪番接力，壓住最後的跳陣。", "鼓隊橫越弧面，準備跟著隊尾換向。",
	"盾隊交錯出陣，留意後排鼓兵。", "兩翼先行，留意中央接續湧入的鼓隊。",
	"左右跳兵成對出現，兩端都有盾兵。", "右翼向左推進，盾隊過後會再換向。",
	"鼓、跳、盾兵輪攻全線，最後迎擊合圍。", "清空混編隊，拆掉鐘王雙肩後擊中鐘擺。",
]
const FORMATIONS := {
	"center": ["DDDD", [0, -8, 8, 0], [0, 25, 51, 77]],
	"fan": ["DDDD", [-10, 10, -29, 29], [0, 24, 54, 78]],
	"left": ["DDDD", [-18, -30, -42, -49], [0, 25, 52, 77]],
	"right": ["DDDD", [18, 30, 42, 49], [0, 25, 52, 77]],
	"sweep": ["DDSD", [-46, -18, 12, 42], [0, 24, 51, 74]],
	"reverse": ["DSDD", [46, 18, -12, -42], [0, 24, 51, 74]],
	"gather": ["DDDD", [-42, 42, -10, 10], [0, 10, 60, 70]],
	"flanks": ["DDSS", [-46, 46, -29, 29], [0, 9, 58, 67]],
	"left_hop": ["SDSD", [-47, -32, -18, -4], [0, 19, 56, 77]],
	"right_hop": ["SDSD", [47, 32, 18, 4], [0, 19, 56, 77]],
	"leapfrog": ["SSSS", [-40, -20, 20, 40], [0, 16, 51, 67]],
	"hop_pair": ["SSSS", [-31, 31, -11, 11], [0, 0, 55, 55]],
	"shield_column": ["HDDD", [0, -9, 9, 0], [0, 28, 54, 77]],
	"left_guard": ["HDDS", [-40, -48, -32, -16], [0, 31, 48, 73]],
	"right_guard": ["HDDS", [40, 48, 32, 16], [0, 31, 48, 73]],
	"shield_gaps": ["HSSH", [-25, -45, 4, 27], [0, 23, 42, 68]],
	"shield_line": ["HDHH", [-35, -18, 0, 35], [0, 29, 45, 70]],
	"pincer": ["HSDS", [-39, 40, -13, 13], [0, 0, 55, 68]],
	"core": ["HSDD", [0, 16, -9, 6], [0, 27, 57, 57]],
}
const WAVES := {
	"drill": ["center", "fan", "center"],
	"spread": ["center", "fan", "flanks"],
	"left_drum": ["center", "left", "left"],
	"right_drum": ["center", "right", "right"],
	"cross": ["left", "sweep", "sweep"],
	"back": ["right", "reverse", "reverse"],
	"left_jump": ["left", "left_hop", "leapfrog"],
	"right_jump": ["right", "right_hop", "hop_pair"],
	"relay": ["left_hop", "right_hop", "leapfrog"],
	"twin_jump": ["flanks", "leapfrog", "hop_pair"],
	"guard": ["shield_column", "fan", "core"],
	"left_shield": ["left", "left_guard", "left_guard"],
	"right_shield": ["right", "right_guard", "right_guard"],
	"gaps": ["shield_column", "shield_gaps", "pincer"],
	"ranks": ["left_guard", "shield_line", "right_guard"],
	"closing": ["flanks", "gather", "core"],
	"switchback": ["sweep", "reverse", "gather"],
	"wings": ["left_guard", "right_guard", "pincer"],
	"breakthrough": ["gather", "shield_column", "core"],
}
const ROUTES := [
	["drill", "spread", "left_jump", "guard", "closing"],
	["left_drum", "cross", "left_jump", "back", "right_jump"],
	["cross", "back", "spread", "left_shield", "switchback"],
	["right_jump", "left_jump", "relay", "spread", "twin_jump"],
	["guard", "left_shield", "right_drum", "ranks", "breakthrough", "guard"],
	["right_drum", "back", "right_jump", "guard", "right_shield", "right_jump"],
	["left_drum", "right_drum", "left_jump", "right_jump", "wings", "switchback"],
	["guard", "gaps", "relay", "left_shield", "right_shield", "gaps"],
	["spread", "cross", "back", "twin_jump", "wings", "closing"],
	["drill", "left_drum", "right_drum", "guard", "relay", "ranks", "breakthrough"],
	["left_jump", "right_jump", "closing", "cross", "back", "switchback"],
	["left_shield", "guard", "right_shield", "ranks", "gaps", "breakthrough", "ranks"],
	["relay", "cross", "right_jump", "back", "left_jump", "spread", "twin_jump"],
	["cross", "right_drum", "back", "left_drum", "switchback", "spread", "cross"],
	["guard", "ranks", "gaps", "right_shield", "left_shield", "wings", "ranks"],
	["spread", "closing", "left_shield", "right_shield", "twin_jump", "guard", "breakthrough"],
	["twin_jump", "left_jump", "right_jump", "ranks", "relay", "gaps", "wings"],
	["back", "left_shield", "cross", "right_shield", "back", "twin_jump", "ranks", "switchback"],
	["spread", "twin_jump", "ranks", "switchback", "gaps", "relay", "wings", "closing"],
	["wings", "switchback", "ranks", "relay", "gaps", "closing", "twin_jump", "breakthrough"],
]


static func wave_count(level: int) -> int:
	return ROUTES[level - 1].size()


static func boss_kind(level: int) -> String:
	match level:
		10: return "mini"
		20: return "king"
		_: return ""


static func brief(level: int) -> String:
	return BRIEFS[level - 1]


static func schedule(level: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var tick := 0
	var route: Array = ROUTES[level - 1]
	for wave in route.size():
		var phases: Array = WAVES[route[wave]]
		for phase in phases.size():
			var formation: Array = FORMATIONS[phases[phase]]
			var kinds: String = formation[0]
			var angles: Array = formation[1]
			var arrival_percent: Array = formation[2]
			var interval := 270 - phase * 32 - (level - 1) * 2 - wave * 2
			var repetitions := 3 if phase == 1 else 2
			for group in repetitions:
				for position in kinds.length():
					entries.append({
						"tick": tick + roundi(interval * arrival_percent[position] / 100.0),
						"kind": kinds[position], "theta": angles[position], "wave": wave + 1,
					})
				tick += interval
		tick += 240
	return entries
