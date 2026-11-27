class_name LocalPaintPack
extends RefCounted

const FORMAT_VERSION := 1
const REQUIRED_TEXT := ["id", "author", "source", "license", "vehicle", "color"]

var id: String
var author: String
var source: String
var license: String
var vehicle: String
var color: Color


static func read(path: String, supported_vehicle: String) -> Variant:
	if path.get_extension().to_lower() != "json":
		return "Choose a local .json file."
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "Could not read this file."
	if file.get_length() > 8192:
		return "The JSON file exceeds 8 KB."
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return "Invalid JSON on line %d." % json.get_error_line()
	if json.data is not Dictionary:
		return "The paint pack must be a JSON object."
	var data: Dictionary = json.data
	var version: Variant = data.get("version")
	if (version is not int and version is not float) or version != FORMAT_VERSION:
		return "version must be %d." % FORMAT_VERSION
	for field: String in REQUIRED_TEXT:
		var value: Variant = data.get(field)
		if value is not String or value.strip_edges().is_empty() or value.length() > 128 or "\n" in value or "\r" in value:
			return "%s must be a single line of 1–128 characters." % field
	for field: String in data:
		if field != "version" and field not in REQUIRED_TEXT:
			return "Unsupported field: %s." % field
	var pack_id: String = data.id
	if not pack_id.is_valid_identifier() or pack_id.length() > 32:
		return "id must start with a letter or underscore and use at most 32 letters, digits or underscores."
	if data.vehicle != supported_vehicle:
		return "vehicle must be %s." % supported_vehicle
	var hex: String = data.color.trim_prefix("#")
	if hex.length() != 6 or not Color.html_is_valid(hex):
		return "color must contain six hexadecimal digits."
	var pack := LocalPaintPack.new()
	pack.id = pack_id
	pack.author = data.author
	pack.source = data.source
	pack.license = data.license
	pack.vehicle = data.vehicle
	pack.color = Color.html(hex)
	return pack
