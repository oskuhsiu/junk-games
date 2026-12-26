extends RefCounted

signal changed

const DUTY_PAY := 8
const MAX_DUE := 4
const HISTORY_SIZE := 10
const POINT_LIMIT := 3
const SAFE_DISTANCE := 500.0
const STATION_FEE := 3

var balance: int:
	get:
		return maxi(0, _net)
var due: int:
	get:
		return maxi(0, -_net)
var points := 0
var safe_metres := 0.0
var last_income_id := 0
var history: Array[Dictionary] = []
var pending: Array[Dictionary] = []
var _path: String
var _net := 0
var _serial := 0


func _init(record_path: String) -> void:
	_path = ProjectSettings.globalize_path(record_path + ".metro.cfg")
	var snapshot := ConfigFile.new()
	var error := snapshot.load(_path)
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_error("Could not load Metro wallet: %s" % error_string(error))
		return
	_net = snapshot.get_value("wallet", "net")
	_serial = snapshot.get_value("wallet", "serial")
	last_income_id = snapshot.get_value("wallet", "last_income_id")
	history.assign(snapshot.get_value("wallet", "history"))
	pending.assign(snapshot.get_value("wallet", "pending"))
	points = snapshot.get_value("wallet", "points")
	safe_metres = snapshot.get_value("wallet", "safe_metres")
	settle_all()


func save() -> void:
	var snapshot := ConfigFile.new()
	snapshot.set_value("wallet", "net", _net)
	snapshot.set_value("wallet", "serial", _serial)
	snapshot.set_value("wallet", "last_income_id", last_income_id)
	snapshot.set_value("wallet", "history", history)
	snapshot.set_value("wallet", "pending", pending)
	snapshot.set_value("wallet", "points", points)
	snapshot.set_value("wallet", "safe_metres", safe_metres)
	var temporary := _path + ".tmp"
	var error := snapshot.save(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(temporary, _path)
	if error != OK:
		push_error("Could not save Metro wallet: %s" % error_string(error))
	changed.emit()


func earn(income_id: int, kind: String, amount: int) -> void:
	if income_id <= last_income_id:
		return
	assert(amount > 0)
	last_income_id = income_id
	_serial += 1
	_book({"id": _serial, "kind": kind, "amount": amount, "location": ""})
	save()


func drive_safely(metres: float) -> void:
	if points == 0:
		return
	safe_metres += metres
	if safe_metres >= SAFE_DISTANCE:
		points = maxi(0, points - floori(safe_metres / SAFE_DISTANCE))
		safe_metres = fmod(safe_metres, SAFE_DISTANCE) if points > 0 else 0.0
		save()


func open_case(kind: String, amount: int, location := "", facts: Dictionary = {}) -> int:
	assert(amount <= 0)
	_serial += 1
	var entry := {"id": _serial, "kind": kind, "amount": amount, "location": location}
	entry.merge(facts)
	pending.append(entry)
	save()
	return _serial


func settle(id: int) -> Dictionary:
	for index in pending.size():
		if pending[index].id == id:
			var entry := pending[index]
			pending.remove_at(index)
			_book(entry)
			if entry.kind == "crash" and points >= POINT_LIMIT:
				points = 0
				safe_metres = 0.0
				entry = entry.duplicate()
				entry.kind = "station"
				entry.crash_amount = entry.amount
				entry.crash_waived = entry.waived
				entry.crash_debited = entry.debited
				entry.amount = -STATION_FEE
				_book(entry)
			save()
			return entry
	return {}


func settle_all() -> void:
	while not pending.is_empty():
		settle(pending[0].id)


func advance_mail(delta: float) -> Dictionary:
	var first_due := 0
	for ticket in pending:
		if ticket.kind == "camera":
			ticket.remaining -= delta
			if first_due == 0 and (ticket.remaining <= 0.0 or is_zero_approx(ticket.remaining)):
				first_due = ticket.id
	return settle(first_due) if first_due else {}


func _book(entry: Dictionary) -> void:
	var prior_balance := balance
	var prior_due := due
	var total: int = _net + entry.amount
	_net = maxi(-MAX_DUE, total)
	entry.debited = maxi(0, prior_balance - balance)
	entry.waived = _net - total
	entry.repaid = maxi(0, prior_due - due)
	entry.balance = balance
	entry.due = due
	history.append(entry)
	if history.size() > HISTORY_SIZE:
		history.pop_front()
