extends RefCounted

const ZONES := [
	"Basalt Rim", "Slag Foundry", "Vent Fields", "Shatter Spire", "Crucible Gorge", "Caldera Core"
]

const SECTORS := [
	["Ashline", 0.0, ["ledge", "stairs", "pumice", "ridge"]],
	["Pumice Causeway", 0.0, ["terraces", "rafts", "fallline", "ledge"]],
	["Copper Fulcrum", 0.0, ["stairs", "pivot", "ridge", "zigzag"]],
	["Cinder Switchback", -PI / 2.0, ["zigzag", "pumice", "pivot", "islands"]],
	["Fireglass Shelf", 0.0, ["ledge", "glass", "stairs", "rafts"]],
	["Hollow Columns", 0.0, ["islands", "ridge", "glassfall", "terraces"]],
	["Ember Stair", 0.0, ["stairs", "seams", "zigzag", "springboard"]],
	["Teeth of the Rim", PI / 2.0, ["pumice", "fallline", "pivot", "glassfall"]],
	["The First Pour", 0.0, ["terraces", "conveyor", "grates", "ridge"]],
	["Slag Exchange", 0.0, ["conveyor", "shunt", "pumice", "grates"]],
	["White Iron", 0.0, ["ledge", "grates", "glassfall", "conveyor"]],
	["Bellows Crossing", -PI / 2.0, ["shunt", "stairs", "seams", "bouncing"]],
	["The Crucible Press", 0.0, ["terraces", "sweeper", "conveyor", "pivot"]],
	["Anvil Ferry", 0.0, ["ledge", "rails", "grates", "shunt"]],
	["Copper Runoff", 0.0, ["conveyor", "glassfall", "sweeper", "rafts"]],
	["Furnace Mouth", PI / 2.0, ["grates", "shunt", "bouncing", "sweeper"]],
	["Sleeping Vents", 0.0, ["ledge", "updraft", "fallline", "rails"]],
	["Steam Ladder", 0.0, ["stairs", "updraft", "springboard", "seams"]],
	["Sulfur Straits", 0.0, ["islands", "rafts", "shunt", "bouncing"]],
	["Blue Fumarole", -PI / 2.0, ["terraces", "high_vent", "haze", "updraft"]],
	["Wind Over Cinders", 0.0, ["haze", "seams", "glass", "updraft"]],
	["The Breathing Shelf", 0.0, ["pumice", "updraft", "conveyor", "high_vent"]],
	["Salt and Sulfur", 0.0, ["haze", "rails", "sweeper", "rafts"]],
	["Boiling Crossing", PI / 2.0, ["shunt", "high_vent", "pumice", "bouncing"]],
	["The Fracture", 0.0, ["seams", "broken_ridge", "haze", "pivot"]],
	["Shard Staircase", 0.0, ["stairs", "pivot", "glassfall", "springboard"]],
	["Blackglass Crown", 0.0, ["glass", "broken_ridge", "crown", "islands"]],
	["Knives in the Haze", -PI / 2.0, ["zigzag", "haze", "shunt", "broken_ridge"]],
	["The Sagging Ledge", 0.0, ["pumice", "pivot", "rafts", "broken_ridge"]],
	["Obsidian Lattice", 0.0, ["ridge", "crown", "glass", "seams"]],
	["Shatterfall", 0.0, ["glassfall", "fallline", "crown", "high_vent"]],
	["The Last Pinnacle", PI / 2.0, ["islands", "broken_ridge", "sweeper", "crown"]],
	["River of Sparks", 0.0, ["ledge", "launch", "shunt", "grates"]],
	["Dross Landing", 0.0, ["rafts", "rails", "forgeworks", "launch"]],
	["Twin Lava Rivers", 0.0, ["launch", "pumice", "bouncing", "launch"]],
	["The Amber Trench", -PI / 2.0, ["fallline", "rails", "grates", "forgeworks"]],
	["Chain of Braziers", 0.0, ["bouncing", "forgeworks", "pivot", "high_vent"]],
	["Glassy Rapids", 0.0, ["glass", "launch", "glassfall", "rails"]],
	["The Ferryman's Arch", 0.0, ["rails", "sweeper", "shunt", "gorge"]],
	["Sparks Below", PI / 2.0, ["gorge", "conveyor", "crown", "forgeworks"]],
	["Outer Caldera", 0.0, ["terraces", "gorge", "crown", "launch"]],
	["The Roaring Vents", 0.0, ["high_vent", "haze", "forgeworks", "bouncing"]],
	["Red Meridian", 0.0, ["glassfall", "gorge", "rails", "broken_ridge"]],
	["Iron Eclipse", -PI / 2.0, ["forgeworks", "sweeper", "gorge", "shunt"]],
	["The Beacon Road", 0.0, ["crown", "launch", "pivot", "high_vent"]],
	["A Furnace in the Deep", 0.0, ["pumice", "forgeworks", "gorge", "grates"]],
	["The Mantle Bridge", 0.0, ["broken_ridge", "gorge", "bouncing", "launch"]],
	["Caldera Observatory", PI / 2.0, ["high_vent", "forgeworks", "gorge", "beacon"]]
]

const ACTS := {
	"ledge": [
		[0.0, 0.0, 5.0, 4.2, 1.9, &"deck"],
		[0.8, 0.35, 3.1, 3.1, 2.0, &"drum"],
		[0.45, 0.25, 3.9, 3.6, 2.2, &"deck"],
		[-1.25, 0.0, 2.65, 4.2, 2.0, &"beam"],
		[0.0, -0.60, 4.8, 4.2, 2.1, &"deck"]
	],
	"stairs": [
		[0.0, 0.55, 4.4, 3.5, 1.8, &"deck"],
		[1.15, 0.65, 3.6, 3.3, 1.9, &"deck"],
		[0.1, 0.35, 2.8, 2.8, 1.9, &"drum"],
		[-1.25, -0.45, 3.5, 4.0, 2.4, &"beam"],
		[0.0, -1.10, 5.4, 4.6, 2.5, &"deck"]
	],
	"terraces": [
		[-0.8, -0.30, 4.2, 4.0, 2.3, &"deck"],
		[0.8, 0.50, 3.4, 3.8, 1.9, &"lift", 0.40, 6.8],
		[1.15, 0.35, 3.0, 3.0, 2.1, &"drum"],
		[-0.45, -0.25, 3.4, 4.2, 2.25, &"deck"],
		[-0.70, -0.30, 5.2, 4.9, 2.5, &"deck"]
	],
	"pumice": [
		[0.0, 0.15, 3.8, 3.7, 2.2, &"crumble"],
		[-1.15, 0.15, 3.4, 2.8, 2.2, &"sinker"],
		[0.70, -0.55, 4.1, 3.6, 1.85, &"deck"],
		[0.45, 0.15, 2.9, 2.9, 2.4, &"drum"],
		[0.0, 0.10, 5.2, 4.7, 2.3, &"deck"]
	],
	"ridge": [
		[0.65, 0.30, 2.1, 5.0, 2.4, &"beam"],
		[0.65, 0.35, 2.0, 4.4, 2.2, &"beam"],
		[-0.50, 0.20, 3.7, 3.8, 2.3, &"crumble"],
		[-0.80, -0.45, 3.3, 3.3, 2.6, &"drum"],
		[0.0, -0.40, 5.7, 4.9, 2.5, &"deck"]
	],
	"rafts": [
		[0.8, 0.0, 3.6, 2.7, 2.1, &"sinker"],
		[0.25, -0.55, 3.9, 3.2, 1.8, &"deck"],
		[-1.7, 0.65, 3.4, 2.75, 1.8, &"sinker"],
		[0.65, -0.65, 4.1, 3.3, 1.8, &"crumble"],
		[0.0, 0.55, 5.0, 4.1, 2.15, &"deck"]
	],
	"fallline": [
		[0.0, 0.50, 4.0, 3.6, 1.9, &"deck"],
		[1.25, 0.60, 2.7, 2.7, 1.9, &"drum"],
		[-1.25, -2.45, 4.8, 4.4, 3.0, &"deck"],
		[-1.30, 0.70, 3.6, 3.4, 1.9, &"lift", 0.36, 6.4],
		[1.30, 0.65, 5.3, 4.5, 1.9, &"deck"]
	],
	"pivot": [
		[0.0, 0.35, 4.0, 4.8, 2.15, &"tilt"],
		[1.5, -0.50, 3.7, 3.4, 1.9, &"deck"],
		[-1.0, 0.35, 3.4, 4.8, 2.1, &"tilt"],
		[-0.95, -0.35, 3.1, 3.1, 1.95, &"drum"],
		[0.45, 0.15, 5.0, 4.1, 2.1, &"deck"]
	],
	"zigzag": [
		[1.8, 0.15, 4.4, 3.7, 2.1, &"deck"],
		[1.05, -0.15, 3.3, 3.3, 2.4, &"drum"],
		[-1.8, 0.3, 4.3, 3.0, 2.1, &"beam"],
		[-2.0, -0.15, 3.8, 3.8, 2.1, &"shuttle", 0.95, 6.4],
		[0.95, -0.15, 5.2, 4.5, 2.45, &"deck"]
	],
	"islands": [
		[-1.1, 0.20, 3.0, 3.0, 2.4, &"drum"],
		[1.8, -0.20, 2.9, 2.9, 2.75, &"drum"],
		[-0.7, 0.25, 3.7, 3.8, 2.4, &"orbit", 0.8, 7.0],
		[-0.9, -0.25, 3.1, 3.1, 2.6, &"drum"],
		[0.9, 0.0, 5.4, 4.6, 2.5, &"deck"]
	],
	"glass": [
		[0.0, 0.15, 3.4, 7.1, 2.1, &"slide"],
		[0.0, -0.30, 4.2, 4.0, 3.1, &"deck"],
		[0.8, 0.25, 3.1, 3.1, 2.25, &"drum"],
		[-0.8, -0.10, 5.2, 4.6, 2.35, &"deck"]
	],
	"glassfall": [
		[0.7, 0.25, 3.7, 6.9, 2.2, &"slide"],
		[-0.7, -2.10, 4.6, 4.8, 3.65, &"deck"],
		[-0.65, 0.45, 3.1, 3.1, 2.1, &"drum"],
		[0.65, 0.75, 4.0, 3.5, 1.9, &"lift", 0.35, 6.5],
		[0.0, 0.65, 5.2, 4.6, 2.15, &"deck"]
	],
	"seams": [
		[0.8, 0.25, 3.9, 3.8, 2.45, &"crumble"],
		[0.25, -0.15, 2.2, 4.7, 2.25, &"beam"],
		[-1.9, 0.05, 3.4, 3.5, 2.45, &"crumble"],
		[0.85, -0.15, 5.5, 4.3, 2.55, &"deck"]
	],
	"springboard": [
		[0.0, 0.0, 4.0, 3.9, 2.4, &"spring"],
		[0.7, 2.65, 4.5, 3.9, 3.0, &"deck"],
		[-1.45, 0.20, 3.0, 3.0, 2.4, &"drum"],
		[0.75, -1.10, 3.7, 3.6, 2.7, &"crumble"],
		[0.0, -1.75, 5.5, 4.7, 2.7, &"deck"]
	],
	"conveyor": [
		[0.0, 0.25, 4.8, 4.9, 2.0, &"crossbelt", 1.65],
		[1.30, 0.0, 4.2, 4.0, 2.1, &"deck"],
		[-0.45, -0.10, 4.2, 5.2, 2.15, &"belt", 1.35],
		[-0.85, 0.15, 2.8, 2.8, 2.35, &"drum"],
		[0.0, -0.30, 5.2, 4.8, 2.65, &"deck"]
	],
	"grates": [
		[0.15, 0.15, 4.0, 4.0, 2.15, &"scorch"],
		[0.85, 0.4, 3.8, 3.5, 2.1, &"deck"],
		[-1.25, -0.25, 4.2, 3.9, 2.3, &"scorch"],
		[-0.55, -0.60, 3.75, 3.1, 2.35, &"beam"],
		[0.80, 0.30, 5.3, 4.6, 2.45, &"deck"]
	],
	"shunt": [
		[-0.8, -0.10, 4.2, 5.4, 2.3, &"belt", -1.5],
		[0.8, 0.35, 3.7, 3.8, 2.0, &"shuttle", 1.0, 7.2],
		[0.65, 0.15, 4.9, 4.9, 2.25, &"crossbelt", -1.6],
		[-1.35, -0.25, 3.2, 3.2, 2.35, &"drum"],
		[0.70, -0.15, 5.2, 4.3, 2.3, &"deck"]
	],
	"bouncing": [
		[0.0, -0.20, 4.2, 3.6, 2.2, &"bounce"],
		[0.65, 0.95, 4.6, 3.8, 3.6, &"bounce"],
		[-0.65, 1.6, 4.9, 4.5, 3.4, &"deck"],
		[0.85, -0.65, 2.3, 4.7, 2.6, &"beam"],
		[-0.85, -1.70, 5.3, 4.9, 2.85, &"deck"]
	],
	"sweeper": [
		[0.0, 0.30, 4.8, 5.8, 2.1, &"spinner", 5.0],
		[0.0, -0.30, 5.2, 4.3, 2.3, &"deck"],
		[0.75, 0.2, 3.7, 3.8, 2.35, &"pulse", 7.4, 0.22],
		[-0.75, -0.2, 5.5, 4.6, 2.45, &"deck"]
	],
	"rails": [
		[0.0, 0.0, 4.6, 4.9, 2.95, &"ferry", 1.55, 7.2],
		[0.0, 0.10, 5.0, 4.4, 2.95, &"deck"],
		[-1.0, 0.45, 3.7, 3.9, 2.2, &"orbit", 0.85, 7.5],
		[0.40, -0.25, 3.25, 3.25, 2.35, &"drum"],
		[0.60, -0.30, 5.2, 4.5, 2.4, &"deck"]
	],
	"updraft": [
		[0.0, 0.0, 4.6, 4.8, 2.25, &"geyser", 6.1, 0.10],
		[0.0, 2.95, 5.7, 4.9, 2.45, &"deck"],
		[-0.8, -0.90, 3.1, 3.1, 2.55, &"drum"],
		[1.6, -0.65, 3.5, 3.8, 2.35, &"lift", 0.44, 6.2],
		[-0.8, -1.40, 5.4, 4.6, 2.65, &"deck"]
	],
	"high_vent": [
		[-0.65, -0.35, 4.4, 4.6, 2.4, &"geyser", 5.4, 0.35],
		[0.0, 3.05, 5.2, 4.7, 2.75, &"deck"],
		[1.3, 0.35, 1.95, 5.2, 2.25, &"beam"],
		[0.0, -1.20, 3.8, 4.1, 2.7, &"scorch"],
		[-0.65, -1.85, 5.3, 4.7, 2.75, &"deck"]
	],
	"haze": [
		[0.0, 0.0, 4.1, 4.3, 2.45, &"deck", 1.25],
		[-1.15, 0.25, 3.2, 3.2, 2.45, &"drum", -1.35],
		[1.40, -0.25, 2.1, 4.4, 2.4, &"beam", 1.1],
		[-0.25, 0.0, 4.9, 4.6, 2.6, &"deck"]
	],
	"broken_ridge": [
		[0.0, 0.35, 1.85, 5.3, 2.5, &"beam"],
		[1.5, -0.15, 2.75, 2.75, 2.65, &"drum"],
		[-1.5, 0.20, 3.6, 3.7, 2.6, &"pulse", 7.15, 0.14],
		[-1.25, -0.20, 3.8, 3.7, 2.4, &"crumble"],
		[1.25, -0.20, 5.2, 4.6, 2.7, &"deck"]
	],
	"crown": [
		[0.4, 0.1, 4.0, 3.7, 2.45, &"spring"],
		[-0.4, 2.45, 3.6, 3.7, 3.1, &"orbit", 0.68, 7.3],
		[-0.85, 0.15, 2.8, 2.8, 2.6, &"drum"],
		[1.7, -0.50, 3.9, 3.9, 2.55, &"pulse", 7.3, 0.38],
		[0.25, -0.55, 3.7, 4.0, 2.65, &"crumble"],
		[-1.1, -1.65, 5.6, 4.8, 3.0, &"deck"]
	],
	"launch": [
		[0.0, 0.0, 4.7, 3.8, 2.25, &"catapult"],
		[0.0, -0.35, 5.6, 7.4, 9.3, &"deck"],
		[1.3, 0.65, 3.5, 3.6, 1.95, &"scorch"],
		[-1.3, -0.30, 5.0, 4.7, 2.45, &"deck"]
	],
	"forgeworks": [
		[0.0, 0.35, 4.9, 4.6, 2.4, &"crossbelt", 1.9],
		[0.8, -0.15, 4.0, 3.7, 2.4, &"scorch"],
		[-0.8, -0.20, 4.9, 5.8, 2.2, &"spinner", 4.6],
		[0.0, 0.0, 5.6, 4.8, 2.45, &"deck"]
	],
	"gorge": [
		[0.0, -0.25, 4.8, 3.8, 2.45, &"catapult"],
		[0.0, -0.75, 6.0, 8.6, 10.25, &"deck"],
		[-0.7, 0.15, 3.9, 3.7, 2.65, &"bounce"],
		[0.7, 1.30, 4.6, 4.4, 3.60, &"tilt"],
		[1.2, -0.55, 4.0, 3.6, 2.0, &"sinker"],
		[-1.2, 0.10, 5.3, 4.7, 1.95, &"deck"]
	],
	"beacon": [
		[0.0, 0.10, 3.8, 3.9, 2.5, &"pulse", 6.9, 0.24],
		[0.8, 0.20, 4.0, 4.1, 2.5, &"spring"],
		[-0.8, 2.75, 4.2, 4.1, 3.25, &"deck"],
		[-0.8, -0.35, 2.9, 2.9, 2.55, &"drum"],
		[0.8, -0.45, 3.8, 3.9, 2.45, &"crumble"],
		[0.0, -0.45, 6.5, 5.8, 2.55, &"deck"]
	]
}

static func levels() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for sector in SECTORS.size():
		var entry: Array = SECTORS[sector]
		var route_steps: Array = []
		var winds := {}
		var mirror := -1.0 if sector % 2 == 1 else 1.0
		for act: String in entry[2]:
			for authored: Array in ACTS[act]:
				var step := authored.duplicate()
				step[0] *= mirror
				var kind: StringName = step[5]
				match kind:
					&"crossbelt":
						step[6] *= mirror
					&"pulse", &"geyser":
						step[7] = fposmod(float(step[7]) + float(sector % 5) * 0.07, 1.0)
					&"deck", &"drum", &"beam":
						if step.size() == 7:
							winds[route_steps.size()] = float(step[6]) * mirror
				route_steps.append(step)
		result.append({"title": entry[0], "yaw": entry[1], "steps": route_steps, "winds": winds})
	return result
