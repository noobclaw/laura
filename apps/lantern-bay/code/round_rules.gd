extends RefCounted

var origin: Dictionary
var geometry: Dictionary
var vanished: int = 0
var reserve: Array = []
var surface: Array = []
var bank: int = 0
var run: int = 0
var outcome: int = 0
var rewind: Array = []
# Wild cards (Claude 2026-11-29, user approved): every 8th card of one chain earns a wild for this
# round only (max 2). A wild plays any uncovered card regardless of rank. Never sold.
const WILD_EVERY: int = 8
const WILD_CAP: int = 2
var wilds: int = 0
var wild_earned: bool = false

func begin(spec: Dictionary, shape: Dictionary) -> void:
	origin = spec.duplicate(true)
	origin.field = spec.field.map(func(v): return int(v))
	origin.reserve = spec.reserve.map(func(v): return int(v))
	origin.head = spec.head.map(func(v): return int(v))
	geometry = shape.duplicate(true)
	vanished = 0
	reserve = origin.reserve.duplicate()
	surface = origin.head.duplicate()
	bank = 0
	run = 0
	outcome = 0
	wilds = 0
	wild_earned = false
	rewind.clear()

func exposed(slot: int) -> bool:
	if slot < 0 or slot >= origin.field.size() or vanished & (1 << slot):
		return false
	for other in geometry.covers[slot]:
		if not vanished & (1 << int(other)):
			return false
	return true

static func neighboring(a: int, b: int) -> bool:
	return posmod(a % 13 - b % 13, 13) in [1, 12]

func available() -> Array:
	var options: Array = []
	for slot in origin.field.size():
		if exposed(slot) and (surface.is_empty() or neighboring(int(origin.field[slot]), int(surface.back()))):
			options.append(slot)
	return options

func wild_ready() -> bool:
	if wilds <= 0: return false
	for slot in origin.field.size():
		if exposed(slot): return true
	return false

func stuck() -> bool:
	return reserve.is_empty() and available().is_empty() and not wild_ready()

func remaining() -> int:
	var count: int = 0
	for i in origin.field.size():
		if not vanished & (1 << i):
			count += 1
	return count

func snapshot() -> Dictionary:
	return {"vanished": vanished, "reserve": reserve.duplicate(), "surface": surface.duplicate(), "bank": bank, "run": run, "outcome": outcome, "wilds": wilds}

func restore(snapshot_data: Dictionary) -> void:
	vanished = int(snapshot_data.vanished)
	reserve = snapshot_data.reserve.map(func(v): return int(v))
	surface = snapshot_data.surface.map(func(v): return int(v))
	bank = int(snapshot_data.bank)
	run = int(snapshot_data.run)
	outcome = int(snapshot_data.outcome)
	wilds = clampi(int(snapshot_data.get("wilds", 0)), 0, WILD_CAP)

func play(slot: int) -> bool:
	if outcome != 0 or slot not in available():
		return false
	rewind.append(snapshot())
	_take(slot)
	return true

# Plays an uncovered card that does not match the base, spending one wild.
func play_wild(slot: int) -> bool:
	if outcome != 0 or wilds <= 0 or not exposed(slot) or slot in available():
		return false
	rewind.append(snapshot())
	wilds -= 1
	_take(slot)
	return true

func _take(slot: int) -> void:
	vanished |= 1 << slot
	surface.append(int(origin.field[slot]))
	run += 1
	wild_earned = run % WILD_EVERY == 0 and wilds < WILD_CAP
	if wild_earned: wilds += 1
	if remaining() == 0:
		bank += run * run + origin.field.size()
		outcome = 1
	elif stuck():
		bank += run * run
		outcome = -1

func deal() -> bool:
	if reserve.is_empty() or outcome != 0:
		return false
	rewind.append(snapshot())
	bank += run * run
	run = 0
	surface.append(int(reserve.pop_front()))
	wild_earned = false
	if stuck():
		outcome = -1
	return true

func step_back() -> bool:
	if rewind.is_empty() or outcome == 1:
		return false
	restore(rewind.pop_back())
	return true

func retry() -> void:
	begin(origin, geometry)

func archive() -> Dictionary:
	return {"schema": 1, "origin": origin, "current": snapshot(), "rewind": rewind}

static func valid_state(state: Dictionary, spec: Dictionary) -> bool:
	for key in ["vanished", "bank", "run", "outcome", "reserve", "surface"]:
		if not state.has(key): return false
	for key in ["vanished", "bank", "run", "outcome"]:
		if (not state[key] is int and not state[key] is float) or int(state[key])!=state[key]: return false
	if not state.reserve is Array or not state.surface is Array or state.bank < 0 or state.run < 0 or state.run > spec.field.size():
		return false
	if int(state.vanished) < 0 or int(state.vanished) >= (1 << spec.field.size()) or int(state.outcome) not in [-1, 0, 1]:
		return false
	var current_pack: Array = state.reserve + state.surface
	for i in spec.field.size():
		if not int(state.vanished) & (1 << i): current_pack.append(spec.field[i])
	if current_pack.size()!=52: return false
	if state.has("wilds"):
		var held: Variant = state.wilds
		if (not held is int and not held is float) or int(held) != held or held < 0 or held > WILD_CAP: return false
	var unique: Dictionary = {}
	for value in current_pack:
		if (not value is int and not value is float) or int(value)!=value or value<0 or value>51 or unique.has(int(value)): return false
		unique[int(value)] = true
	return true

func load_archive(data: Dictionary, shapes: Array) -> bool:
	if data.get("schema") != 1 or not data.get("origin") is Dictionary or not data.get("current") is Dictionary or not data.get("rewind") is Array:
		return false
	var spec: Dictionary = data.origin
	if not spec.get("shape") is float and not spec.get("shape") is int:
		return false
	var index: int = int(spec.shape)
	if index < 0 or index >= shapes.size() or not spec.get("field") is Array or not spec.get("reserve") is Array or not spec.get("head") is Array:
		return false
	var pack: Array = spec.field + spec.reserve + spec.head
	if spec.field.size() != shapes[index].points.size() or pack.size() != 52:
		return false
	var unique: Dictionary = {}
	for value in pack:
		if (not value is int and not value is float) or int(value) != value or value < 0 or value > 51 or unique.has(int(value)):
			return false
		unique[int(value)] = true
	if not valid_state(data.current, spec) or data.rewind.size() > 100: return false
	# QA 2026-11-29: undo entries get the same checks as the current state, so a damaged history cannot be restored later.
	for entry in data.rewind:
		if not entry is Dictionary or not valid_state(entry, spec) or int(entry.outcome) != 0: return false
	var state: Dictionary = data.current
	begin(spec, shapes[index])
	restore(state)
	rewind = data.rewind.duplicate(true)
	return true
