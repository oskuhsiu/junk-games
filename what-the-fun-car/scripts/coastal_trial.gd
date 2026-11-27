extends Node3D

const Parts := preload("res://assets/cars/rally_bodywork.gd")
const INK := Color("193940")
const IVORY := Color("ffedcf")
const ORANGE := Color("e8673e")
const FONT := preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")


func setup(track: RacingTrack) -> void:
	for index in track.checkpoint_offsets.size():
		var gate := Node3D.new()
		add_child(gate)
		gate.global_transform = track.sample_transform(track.checkpoint_offsets[index])
		for side: float in [-1.0, 1.0]:
			var x := side * 7.65
			Parts.block(gate, Vector3(x, 2.0, 0), Vector3(0.28, 4.0, 0.28), IVORY)
			for stripe in 3:
				Parts.block(gate, Vector3(x, 0.75 + stripe, 0), Vector3(0.30, 0.43, 0.30), ORANGE)
			Parts.block(gate, Vector3(x, 4.1, 0), Vector3(1.9, 1.5, 0.22), INK)
			Parts.block(gate, Vector3(x, 3.42, 0.12), Vector3(1.9, 0.16, 0.08), ORANGE)
			var number := Label3D.new()
			number.text = "%02d" % (index + 1)
			number.font = FONT
			number.font_size = 104
			number.pixel_size = 0.012
			number.modulate = IVORY
			number.outline_size = 0
			number.position = Vector3(x, 4.15, 0.14)
			gate.add_child(number)
