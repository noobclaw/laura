extends RefCounted

# Daily Deal + streak calendar (Claude, 2026-11-29). Pure rules, no rendering.
# Rewards are small harbor decorations only; they never overlap paid products
# (see qa/MONETIZATION.md 3.1). Clock is UTC so everyone gets the same deal.

const MILESTONES: Array = [[3, "deco_flag"], [7, "deco_planter"], [14, "deco_bench"], [30, "deco_chime"]]
const TRIAL_STREAK: int = 7
const TRIAL_SECONDS: int = 86400
const DAY: int = 86400
const KEEP_DAYS: int = 400

var data: Dictionary
var done: Array = []
var best: Dictionary = {}
var rewards: Array = []
var trial_used: bool = false
var trial_until: int = 0
var last_seen: int = 0

func _init(source: Variant = null) -> void:
	if source is Dictionary: data = source
	else: data = JSON.parse_string(FileAccess.get_file_as_string("res://data/daily.json"))

static func key_for(unix: int) -> String:
	return Time.get_date_string_from_unix_time(unix)

static func unix_for(key: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(key))

static func valid_key(key: Variant) -> bool:
	if not key is String or key.length() != 10: return false
	return key_for(unix_for(key)) == key

func deal_for(key: String) -> Dictionary:
	var deals: Array = data.deals
	var index: int = posmod(int((unix_for(key) - unix_for(str(data.first))) / DAY), deals.size())
	var spec: Dictionary = deals[index].duplicate(true)
	spec.date = key
	spec.empty = false
	return spec

# Clock moved back more than six hours since we last saw it: refuse to count a win.
func clock_ok(now: int) -> bool:
	return last_seen == 0 or now >= last_seen - 6 * 3600

func touch(now: int) -> void:
	last_seen = maxi(last_seen, now)

func streak_ending(key: String) -> int:
	var count: int = 0
	var day: int = unix_for(key)
	while key_for(day) in done:
		count += 1
		day -= DAY
	return count

func current_streak(now: int) -> int:
	var today: String = key_for(now)
	if today in done: return streak_ending(today)
	return streak_ending(key_for(now - DAY))

func done_today(now: int) -> bool:
	return key_for(now) in done

func next_milestone(now: int) -> int:
	var streak: int = current_streak(now)
	for entry in MILESTONES:
		if int(entry[0]) > streak: return int(entry[0])
	return 0

# Only today's deal counts, so a deal finished after midnight UTC does not extend the streak.
func record_win(key: String, score: int, now: int, trial_offer: bool) -> Dictionary:
	var result: Dictionary = {"counted":false, "streak":current_streak(now), "reward":"", "trial":false}
	if not valid_key(key) or key != key_for(now) or not clock_ok(now):
		touch(now)
		return result
	best[key] = maxi(int(best.get(key, 0)), score)
	touch(now)
	if key in done: return result
	done.append(key)
	done.sort()
	while done.size() > KEEP_DAYS: best.erase(done.pop_front())
	var streak: int = streak_ending(key)
	result.counted = true
	result.streak = streak
	for entry in MILESTONES:
		if streak >= int(entry[0]) and str(entry[1]) not in rewards:
			rewards.append(str(entry[1]))
			result.reward = str(entry[1])
	if trial_offer and streak >= TRIAL_STREAK and not trial_used:
		trial_used = true
		trial_until = now + TRIAL_SECONDS
		result.trial = true
	return result

func trial_active(now: int) -> bool:
	return trial_until > now

func archive() -> Dictionary:
	return {"schema":1, "done":done.duplicate(), "best":best.duplicate(), "rewards":rewards.duplicate(), "trial_used":trial_used, "trial_until":trial_until, "last_seen":last_seen}

func restore(saved: Variant) -> void:
	done.clear()
	best.clear()
	rewards.clear()
	trial_used = false
	trial_until = 0
	last_seen = 0
	if not saved is Dictionary: return
	if saved.get("done") is Array:
		for key in saved.done:
			if valid_key(key) and key not in done: done.append(key)
	done.sort()
	while done.size() > KEEP_DAYS: done.pop_front()
	if saved.get("best") is Dictionary:
		for key in saved.best:
			var value: Variant = saved.best[key]
			if key in done and (value is int or value is float) and value == value and value > 0 and value < 100000: best[key] = int(value)
	var known: Array = MILESTONES.map(func(entry): return str(entry[1]))
	if saved.get("rewards") is Array:
		for item in saved.rewards:
			if item is String and item in known and item not in rewards: rewards.append(item)
	trial_used = saved.get("trial_used") is bool and saved.trial_used
	for key in ["trial_until", "last_seen"]:
		var value: Variant = saved.get(key, 0)
		if (value is int or value is float) and value == value and value >= 0 and value < 4102444800:
			set(key, int(value))
