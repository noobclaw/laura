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

func remaining() -> int:
	var count: int = 0
	for i in origin.field.size():
		if not vanished & (1 << i):
			count += 1
	return count

func snapshot() -> Dictionary:
	return {"vanished": vanished, "reserve": reserve.duplicate(), "surface": surface.duplicate(), "bank": bank, "run": run, "outcome": outcome}

func restore(snapshot_data: Dictionary) -> void:
	vanished = int(snapshot_data.vanished)
	reserve = snapshot_data.reserve.map(func(v): return int(v))
	surface = snapshot_data.surface.map(func(v): return int(v))
	bank = int(snapshot_data.bank)
	run = int(snapshot_data.run)
	outcome = int(snapshot_data.outcome)

func play(slot: int) -> bool:
	if outcome != 0 or slot not in available():
		return false
	rewind.append(snapshot())
	vanished |= 1 << slot
	surface.append(int(origin.field[slot]))
	run += 1
	if remaining() == 0:
		bank += run * run + origin.field.size()
		outcome = 1
	elif reserve.is_empty() and available().is_empty():
		bank += run * run
		outcome = -1
	return true

func deal() -> bool:
	if reserve.is_empty() or outcome != 0:
		return false
	rewind.append(snapshot())
	bank += run * run
	run = 0
	surface.append(int(reserve.pop_front()))
	if reserve.is_empty() and available().is_empty():
		outcome = -1
	return true

func step_back() -> bool:
	if rewind.is_empty() or outcome == 1:
		return false
	restore(rewind.pop_back())
	return true

## TapTap rewarded video (2026-12): after a loss, put up to count already-played cards
## (never the current top card) back into the empty draw pile. The 52-card set is unchanged.
## Cards that fit an open card come first. Undo history is cleared: play continues from here.
func recycle(count: int) -> int:
	if outcome != -1 or surface.size() < 2 or count <= 0:
		return 0
	var open_cards: Array = []
	for slot in origin.field.size():
		if exposed(slot): open_cards.append(int(origin.field[slot]))
	var helpful: Array = []
	var rest: Array = []
	for i in range(surface.size() - 2, -1, -1):
		var card: int = int(surface[i])
		var fits: bool = false
		for other in open_cards:
			if neighboring(card, other): fits = true
		if fits: helpful.append(card)
		else: rest.append(card)
	var picked: Array = (helpful + rest).slice(0, mini(count, surface.size() - 1))
	for card in picked:
		surface.erase(card)
	reserve = picked + reserve
	outcome = 0
	run = 0
	rewind.clear()
	return picked.size()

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
