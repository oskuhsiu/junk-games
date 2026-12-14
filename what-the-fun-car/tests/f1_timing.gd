extends SceneTree

const Timing = preload("res://f1/timing.gd")
const IN := [8.17, 9.0, 9.0, 10.0]
const OUT := [8.2, 9.0, 9.0, 10.0]
var gates: Array[Dictionary] = []
var track_length := 100.0
var road_width := 16.0


func _initialize() -> void:
	for m in [0, 25, 50, 75]:
		gates.append({"distance": float(m), "frame": Transform3D(Basis.IDENTITY, Vector3(0, 0, -m)),
			"half_width": 10, "sector": 1 if m == 25 else (2 if m == 50 else 0)})
	var cars: Array[Timing] = []
	for id in 2:
		var timing := Timing.new(id, self, true)
		cars.append(timing)
		timing.reset_sample(Vector3.BACK * 3, -3, 0.0)
		timing.update(Vector3.BACK * 2, -2, OUT if id else IN, 0.1)
		timing.update(Vector3.BACK, -1, IN, 0.2)
		var event: Dictionary = timing.update(Vector3.FORWARD * (1 + id), 1 + id, IN, 1.0).events[0]
		assert(event.id == id and event.lap == 0 and absf(event.time - 0.2 - 0.8 / (2 + id)) < 0.0001)
		for lap in 2:
			for j in range(1, 5):
				var metres := lap * 100 + j * 25
				var z := -posmod(metres, 100)
				timing.update(Vector3(0, 0, z + 1), metres - 1, OUT if lap else IN, metres - 1)
				timing.update(Vector3(0, 0, z - 1 - id), metres + 1 + id, IN, metres + 1)
		assert(timing.laps.size() == 2 and timing.laps[0].valid == (id == 0) and not timing.laps[1].valid)
		for lap in timing.laps:
			assert(absf(lap.sectors[0] + lap.sectors[1] + lap.sectors[2] - lap.time) < 0.001)
		assert(absf(timing.laps[0].time + timing.laps[1].time - timing.lap_start) < 0.001)
	assert(cars[1].lap_start < cars[0].lap_start)
	for race in [true, false]:
		var timing := Timing.new(0, self, race)
		timing.reset_sample(Vector3.BACK, -1, 0)
		timing.update(Vector3.FORWARD, 1, IN, 1)
		assert(timing.lap_start == (0.0 if race else 0.5))
		timing.update(Vector3.BACK, -1, IN, 2)
		timing.update(Vector3.FORWARD, 1, IN, 3)
		timing.update(Vector3(12, 0, -24), 24, IN, 4)
		timing.update(Vector3(12, 0, -26), 26, IN, 5)
		timing.update(Vector3.BACK, 99, IN, 6)
		timing.update(Vector3.FORWARD, 101, IN, 7)
		assert(timing.laps.is_empty())
		assert(timing.distance == 24 if race else timing.lap_start == 6.5)
		timing.reset_sample(Vector3.FORWARD, 1, 8)
		assert(timing.update(Vector3.FORWARD * 2, 2, IN, 9).events.is_empty())
		assert(timing.lap_start == (0.0 if race else -1.0))
	print("PASS per-car interpolation, sectors, contact limits, missed gates, reset")
	quit()
