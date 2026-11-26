extends RefCounted

const FLIP_LEVEL := 3
const BELL_ANGLES := {
	6: [30.0],
	8: [0.0],
	9: [-30.0],
	11: [-30.0],
	13: [30.0],
	14: [0.0],
	16: [0.0],
	17: [-30.0],
	18: [30.0],
	19: [0.0],
}
const LEVEL_NAMES := [
	"弧牆初陣", "左翼踏鼓", "翻板長廊", "雙翼跳陣", "盾前鼓後",
	"右翼急行", "左右輪攻", "盾縫穿梭", "扇面合圍", "獨槌鼓長",
	"外翼折返", "三路盾陣", "跳兵接力", "鼓隊橫掃", "交錯重盾",
	"中央突圍", "雙翼夾擊", "逆向推進", "全線會戰", "雙槌鐘樓王",
]
const BRIEFS := [
	"從中央鼓兵開始，善用口水擊退與鼻屎黏著熟悉三武器節奏。",
	"守住左翼鼓隊，再以臭膠引爆與泥漿滑道應對右側跳兵。",
	"翻板就緒，沿弧面追擊橫隊並在近牆時掀飛敵軍或彈射大便。",
	"發條氣球兵自高空進逼，抬頭射破氣球可砸傷下方地面敵軍。",
	"最終波黃銅重盾長領軍，雙肩扣需兩次破盾並留意氣球掩護。",
	"右翼共鳴銅鐘登場，敲響銅鐘震暈周圍敵軍並強制打開弱點。",
	"遠距發條迫砲兵開始拋射漆彈，優先空中攔截或狙擊砲膛扣。",
	"善用中央共鳴銅鐘與空中攔截，拆解盾兵、氣球與迫砲合圍。",
	"左翼銅鐘壓制迫砲與空襲，穩住陣線迎接獨槌鼓長。",
	"鼻屎延緩蓄力、攔截換位飛輪、大便絆倒胸撞並清除兩翼護衛。",
	"進入第三章防線，藉左翼銅鐘攔阻高速空地與迫砲聯軍。",
	"發條號手會為友軍上弦加速，吹號時狙擊號角扣可反噬震暈周圍敵軍。",
	"號手與右翼跳陣輪番上弦，搭配右翼銅鐘打斷連環推進。",
	"中央銅鐘對抗全線號手與迫砲火力，優先截斷高空漆彈。",
	"最終菁英波由雙號手、迫砲與氣球立體合圍，善用連鎖與反噬破局。",
	"第四章全面開戰，以中央銅鐘協調反制全兵種高壓協同攻勢。",
	"左翼銅鐘迎戰號手、氣球與迫砲夾擊，緊盯高空與遠程威脅。",
	"右翼銅鐘支援八波拉鋸戰，精準運用翻板充能與大便連鎖守線。",
	"全兵種會戰決前哨，借中央銅鐘與空中攔截頂住最終總攻。",
	"雙槌鐘樓王換位拋出雙飛輪並召氣球護衛，以路障絆倒三步衝撞破鐘擺。",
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
	"balloon_wings": ["BSBS", [-42, -20, 42, 20], [0, 20, 48, 70]],
	"sky_sweep": ["DBSD", [-44, -16, 16, 44], [0, 24, 50, 74]],
	"balloon_pair": ["BDBD", [-32, -10, 32, 10], [0, 22, 48, 72]],
	"captain_air": ["HDBB", [0, -14, -34, 34], [0, 24, 50, 74]],
	"sky_guard": ["HBDS", [26, 40, -18, -38], [0, 24, 52, 74]],
	"bell_right_rush": ["HDBS", [30, 22, 38, 12], [0, 24, 50, 74]],
	"mortar_left": ["CDDS", [-38, -22, -46, -10], [0, 24, 50, 74]],
	"mortar_right": ["CDDS", [38, 22, 46, 10], [0, 24, 50, 74]],
	"mortar_flanks": ["CBDC", [-36, -12, 14, 36], [0, 24, 50, 74]],
	"mortar_shield": ["HCBD", [0, -26, 26, 10], [0, 24, 52, 76]],
	"bell_center_mix": ["HCBS", [0, -16, 16, 8], [0, 24, 52, 76]],
	"bell_left_mix": ["HCBD", [-30, -18, -40, -12], [0, 24, 52, 76]],
	"bugler_column": ["DWHS", [-14, 0, 14, -32], [0, 24, 50, 74]],
	"bugler_wings": ["WSBD", [-32, -16, 28, 12], [0, 24, 50, 74]],
	"bugler_mortar": ["CWHD", [-34, -12, 14, 34], [0, 24, 50, 74]],
	"bugler_air": ["BWSB", [-38, 0, 22, 38], [0, 22, 48, 72]],
	"twin_buglers": ["WCBW", [-34, -12, 14, 34], [0, 22, 48, 72]],
	"mortar_air_net": ["BCWB", [-40, 0, 24, 42], [0, 24, 52, 76]],
	"sky_bugler_core": ["BHWC", [-28, 0, 28, -14], [0, 24, 50, 74]],
	"full_assault": ["HWCB", [-36, -12, 16, 36], [0, 22, 48, 72]],
	"clockwork_pincer": ["CWBS", [-42, -16, 16, 42], [0, 22, 48, 72]],
	"grand_line": ["HBCW", [-30, -8, 14, 36], [0, 24, 50, 74]],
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
	"air_wings": ["balloon_pair", "balloon_wings", "sky_sweep"],
	"sky_raid": ["sky_sweep", "balloon_wings", "balloon_pair"],
	"captain_wave": ["captain_air", "sky_guard", "balloon_pair"],
	"bell_right_air": ["right", "bell_right_rush", "sky_guard"],
	"mortar_dual": ["mortar_left", "mortar_right", "mortar_flanks"],
	"mortar_screen": ["mortar_shield", "balloon_wings", "mortar_flanks"],
	"bell_center_siege": ["bell_center_mix", "mortar_shield", "sky_sweep"],
	"bell_left_siege": ["bell_left_mix", "mortar_left", "sky_guard"],
	"drum_siege": ["mortar_shield", "sky_sweep", "mortar_flanks"],
	"bugler_march": ["bugler_column", "bugler_wings", "bugler_air"],
	"bugler_barrage": ["bugler_mortar", "bugler_air", "bugler_wings"],
	"elite_siege": ["twin_buglers", "mortar_air_net", "sky_bugler_core"],
	"grand_front": ["full_assault", "clockwork_pincer", "grand_line"],
	"clockwork_storm": ["clockwork_pincer", "bugler_mortar", "full_assault"],
	"bell_gauntlet": ["grand_line", "mortar_air_net", "full_assault"],
}
const ROUTES := [
	["drill", "left_jump", "guard"],
	["left_drum", "cross", "right_jump"],
	["cross", "left_shield", "switchback"],
	["right_jump", "air_wings", "sky_raid"],
	["guard", "air_wings", "captain_wave"],
	["right_drum", "bell_right_air", "right_shield"],
	["mortar_dual", "air_wings", "mortar_screen", "wings"],
	["bell_center_siege", "mortar_dual", "air_wings", "mortar_screen"],
	["bell_left_siege", "mortar_screen", "air_wings", "mortar_dual"],
	["air_wings", "drum_siege"],
	["bell_left_siege", "mortar_screen", "air_wings", "drum_siege"],
	["left_shield", "bugler_march", "mortar_screen", "bugler_barrage"],
	["relay", "bell_right_air", "mortar_dual", "bugler_barrage"],
	["bell_center_siege", "bugler_march", "sky_raid", "bugler_barrage"],
	["bugler_march", "mortar_screen", "bugler_barrage", "elite_siege"],
	["bell_center_siege", "bugler_march", "clockwork_storm", "grand_front"],
	["bell_left_siege", "bugler_barrage", "clockwork_storm", "bell_gauntlet"],
	["bell_right_air", "mortar_dual", "clockwork_storm", "bell_gauntlet"],
	["bugler_march", "bell_center_siege", "clockwork_storm", "bell_gauntlet"],
	["clockwork_storm", "bell_gauntlet"],
]


static func wave_count(level: int) -> int:
	return ROUTES[level - 1].size()


static func boss_kind(level: int) -> String:
	match level:
		10: return "mini"
		20: return "king"
		_: return ""


static func bell_angles(level: int) -> Array[float]:
	var angles: Array[float] = []
	for theta in BELL_ANGLES.get(level, []):
		angles.append(float(theta))
	return angles


static func brief(level: int) -> String:
	return BRIEFS[level - 1]


static func _is_elite_slot(level: int, wave: int, last_wave: int, phase: int, group: int, position: int) -> bool:
	if wave != last_wave or group != 0:
		return false
	if level == 5:
		return phase == 0 and position == 0
	if level == 15:
		return (phase == 0 and position in [0, 3]) or (phase == 1 and position == 1) or (phase == 2 and position == 0)
	return false


static func schedule(level: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var tick := 0
	var route: Array = ROUTES[level - 1]
	var last_wave := route.size() - 1
	var has_boss := not boss_kind(level).is_empty()
	for wave in route.size():
		var phases: Array = WAVES[route[wave]]
		for phase in phases.size():
			var formation: Array = FORMATIONS[phases[phase]]
			var kinds: String = formation[0]
			var angles: Array = formation[1]
			var arrival_percent: Array = formation[2]
			var interval := 195 - phase * 22 - (level - 1) * 2 - wave * 2
			var repetitions := (2 if phase < 2 else 1) if has_boss else (2 if phase == 1 else 1)
			for group in repetitions:
				for position in kinds.length():
					entries.append({
						"tick": tick + roundi(interval * arrival_percent[position] / 100.0),
						"kind": kinds[position], "theta": angles[position], "wave": wave + 1,
						"elite": _is_elite_slot(level, wave, last_wave, phase, group, position),
					})
				tick += interval
		tick += 120
	return entries
