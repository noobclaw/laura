extends RefCounted

var settings: Dictionary
var claimed: Array = []
var built: int = 0

func _init() -> void:
	settings = JSON.parse_string(FileAccess.get_file_as_string("res://data/harbor.json"))
	settings.chapter_route = settings.chapter_route.map(func(value): return int(value))

func restore(saved: Variant, best: Dictionary) -> void:
	claimed.clear()
	built = 0
	if saved is Dictionary:
		var entries: Variant = saved.get("claimed", [])
		if entries is Array:
			for item in entries:
				if (item is int or item is float) and int(item) == item and item >= 0 and item < int(settings.reward_stages) and int(item) not in claimed:
					claimed.append(int(item))
		var count: Variant = saved.get("built", 0)
		if (count is int or count is float) and int(count) == count:
			built = clampi(int(count), 0, settings.jobs.size())
	for i in int(settings.reward_stages):
		if best.has(str(i)) and (best[str(i)] is int or best[str(i)] is float) and best[str(i)] > 0 and i not in claimed:
			claimed.append(i)
	claimed.sort()
	while built > 0 and spent() > earned(): built -= 1

func earned() -> int:
	return claimed.size() * int(settings.stars_per_first_win)

func spent() -> int:
	var total: int = 0
	for i in built: total += int(settings.jobs[i].cost)
	return total

func balance() -> int:
	return earned() - spent()

func grant(stage: int) -> bool:
	if stage < 0 or stage >= int(settings.reward_stages) or stage in claimed: return false
	claimed.append(stage)
	claimed.sort()
	return true

func build(expected: int) -> bool:
	if expected != built or built >= settings.jobs.size(): return false
	if balance() < int(settings.jobs[built].cost): return false
	built += 1
	return true

func archive() -> Dictionary:
	return {"schema":1, "claimed":claimed.duplicate(), "built":built}

func next_stage(best: Dictionary) -> int:
	for i in settings.chapter_route:
		if not best.has(str(int(i))): return int(i)
	return int(settings.reward_stages)

func ordinal(stage: int) -> int:
	if stage >= 0 and stage < int(settings.reward_stages): return settings.chapter_route.find(stage) + 1
	return stage + 1

func following(stage: int) -> int:
	if stage >= 0 and stage < int(settings.reward_stages):
		var at: int = settings.chapter_route.find(stage) + 1
		return int(settings.chapter_route[at]) if at < settings.chapter_route.size() else int(settings.reward_stages)
	return stage + 1
