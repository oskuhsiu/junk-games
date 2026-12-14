extends RefCounted

const RUBBER := {"soft": Vector3(1.045, 1.3, 1.7), "medium": Vector3(1, 1, 1), "hard": Vector3(0.965, 0.8, 0.7)}

var compound: String
var temperature: float
var wear: float
var _rates: Vector3


func _init(kind: String, celsius: float, used: float) -> void:
	compound = kind
	temperature = celsius
	wear = used
	_rates = RUBBER[kind]


func grip() -> float:
	var cold := clampf((75.0 - temperature) / 50.0, 0.0, 1.0)
	var hot := clampf((temperature - 105.0) / 45.0, 0.0, 1.0)
	var worn := clampf((wear - 0.28) / 0.72, 0.0, 1.0)
	return _rates.x * (1.0 - 0.19 * cold - 0.24 * hot) * (1.0 - 0.24 * worn)


func roll(dt: float, load: float, speed: float, sliding_power: float) -> void:
	var rolling := load * speed / 100000.0
	var heat := (0.48 * rolling + sliding_power / 25000.0) * _rates.y
	var cooling := (temperature - 25.0) * (0.008 + 0.00008 * speed)
	temperature = clampf(temperature + dt * (heat - cooling * _rates.y), 25.0, 185.0)
	var abrasion := rolling / 1800.0 + sliding_power / 12500000.0
	wear = minf(1.0, wear + dt * abrasion * _rates.z * maxf(1.0, temperature / 105.0))
