extends Node3D

signal slot_changed(racer: ArcadeCar)

const Gate = preload("res://scenes/tailwind_gate.tscn")
const Rival = preload("res://scripts/circuit_opponent.gd")
const MarkerFont = preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")

class Slot:
	var previous: Vector3
	var claimed := 0
	var held := false
	var seconds := 0.0
	var marker: Label3D

var gates: Array[Node3D] = []
var slots: Dictionary[ArcadeCar, Slot] = {}


func setup(track: RacingTrack, racers: Array[ArcadeCar]) -> void:
	for fraction: float in [0.2, 0.6]:
		var gate: Node3D = Gate.instantiate()
		add_child(gate)
		gate.global_transform = track.sample_transform(track.track_length * fraction)
		gates.append(gate)
	for racer in racers:
		var slot := Slot.new()
		slot.previous = racer.global_position
		slot.marker = Label3D.new()
		slot.marker.name = "TailwindMarker"
		slot.marker.text = "» TAILWIND"
		slot.marker.font = MarkerFont
		slot.marker.font_size = 56
		slot.marker.pixel_size = 0.014
		slot.marker.modulate = Color("ffcc52")
		slot.marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		slot.marker.position.y = 2.4 * racer.chase_scale
		slot.marker.hide()
		racer.add_child(slot.marker)
		slots[racer] = slot


func use(racer: ArcadeCar) -> void:
	var slot := slots[racer]
	if not slot.held or racer.braking or racer.reverse_gear:
		return
	slot.held = false
	slot.seconds = 2.0
	racer.forward_drive_scale = 1.35
	slot.marker.show()
	slot_changed.emit(racer)


func advance(track: RacingTrack, delta: float) -> void:
	for racer in slots:
		var slot := slots[racer]
		if slot.seconds > 0.0:
			slot.seconds = 0.0 if racer.braking else maxf(slot.seconds - delta, 0.0)
			if is_zero_approx(slot.seconds):
				slot.seconds = 0.0
				racer.forward_drive_scale = 1.0
				slot.marker.hide()
				slot_changed.emit(racer)
		var position_now := racer.global_position
		if not slot.held and slot.seconds == 0.0 and not racer.reverse_gear and slot.previous.distance_squared_to(position_now) < 625.0:
			for index in gates.size():
				if slot.claimed & (1 << index):
					continue
				var before := gates[index].to_local(slot.previous)
				var after := gates[index].to_local(position_now)
				if before.z <= 0.0 or after.z > 0.0:
					continue
				var crossing := before.lerp(after, before.z / (before.z - after.z))
				if absf(crossing.x) <= track.road_width * 0.5 and crossing.y >= -0.3 and crossing.y <= 5.0:
					slot.held = true
					slot.claimed |= 1 << index
					slot_changed.emit(racer)
					break
		slot.previous = position_now
		if slot.held and racer is Rival and racer.wants_tailwind(track):
			use(racer)


func remove_racer(racer: ArcadeCar) -> void:
	var slot := slots[racer]
	racer.forward_drive_scale = 1.0
	racer.remove_child(slot.marker)
	slot.marker.queue_free()
	slots.erase(racer)
