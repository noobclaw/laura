extends SceneTree

# Claude 2026-11-29: Daily Deal, streak calendar, trial gate and paid-content protection.

const DailyLog = preload("res://code/daily_log.gd")
const View = preload("res://code/bay_view.gd")
var checks: Array = []
var failures: int = 0

func check(label: String, passed: bool) -> void:
	checks.append({"name":label,"status":"passed" if passed else "failed"})
	if not passed: failures += 1

func read(path: String):
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _initialize() -> void:
	call_deferred("run_checks")

func settle() -> void:
	for i in 3: await process_frame

func noon(key: String) -> int:
	return DailyLog.unix_for(key) + 12 * 3600

func run_checks() -> void:
	var shapes: Array = read("res://data/shapes.json")
	var store: Dictionary = read("res://data/store.json")
	var log = DailyLog.new()

	# Deck data
	var ok_decks: bool = log.data.deals.size() == 365
	for deal in log.data.deals:
		var pack: Array = deal.field + deal.head + deal.reserve
		pack = pack.map(func(v): return int(v))
		pack.sort()
		ok_decks = ok_decks and pack == range(52) and deal.field.size() == shapes[int(deal.shape)].points.size() and DailyLog.valid_key(deal.date)
	check("daily-365-legal-decks", ok_decks)
	check("daily-date-roundtrip", DailyLog.key_for(noon("2026-12-03")) == "2026-12-03" and not DailyLog.valid_key("2026-13-40") and not DailyLog.valid_key(5))
	check("daily-same-date-same-deal", log.deal_for("2026-12-03") == log.deal_for("2026-12-03") and log.deal_for("2026-12-03").field != log.deal_for("2026-12-04").field)
	check("daily-cycles-after-last-day", log.deal_for("2027-12-01").field == log.deal_for("2026-12-01").field and log.deal_for("2027-12-01").date == "2027-12-01")

	# Counting rules
	var day1: int = noon("2026-12-01")
	var first: Dictionary = log.record_win("2026-12-01", 120, day1, false)
	check("daily-first-win-counts", first.counted and first.streak == 1 and log.done_today(day1))
	var again: Dictionary = log.record_win("2026-12-01", 150, day1 + 60, false)
	check("daily-second-win-same-day-not-counted-but-best-kept", not again.counted and int(log.best["2026-12-01"]) == 150 and log.done.size() == 1)
	check("daily-yesterdays-deal-after-midnight-not-counted", not log.record_win("2026-12-01", 99, noon("2026-12-02"), false).counted)
	check("daily-rolled-back-clock-not-counted", not log.record_win("2026-11-30", 99, noon("2026-11-30"), false).counted)

	# Streak, decorations and trial gate
	var rewards_at: Dictionary = {}
	for i in range(1, 8):
		var key: String = DailyLog.key_for(day1 + i * 86400)
		var result: Dictionary = log.record_win(key, 100, noon(key), false)
		if str(result.reward) != "": rewards_at[result.streak] = result.reward
	check("daily-streak-eight-days", log.current_streak(noon("2026-12-08")) == 8)
	check("daily-milestone-rewards-3-and-7", rewards_at.get(3) == "deco_flag" and rewards_at.get(7) == "deco_planter")
	check("daily-no-trial-while-theme-not-ready", not log.trial_used and not log.trial_active(noon("2026-12-08")))
	var with_offer: Dictionary = log.record_win("2026-12-09", 100, noon("2026-12-09"), true)
	check("daily-trial-once-when-theme-ready", with_offer.trial and log.trial_active(noon("2026-12-09")) and not log.trial_active(noon("2026-12-09") + 86401))
	check("daily-trial-never-twice", not log.record_win("2026-12-10", 100, noon("2026-12-10"), true).trial)
	check("daily-missed-day-resets-streak-keeps-rewards", log.current_streak(noon("2026-12-12")) == 0 and log.record_win("2026-12-12", 100, noon("2026-12-12"), false).streak == 1 and "deco_planter" in log.rewards)

	# Paid-content protection: free rewards never overlap paid or free card backs
	var paid: Array = store.products.map(func(p): return str(p.id)) + store.free_card_backs
	var overlap: int = 0
	for entry in DailyLog.MILESTONES:
		if str(entry[1]) in paid or not str(entry[1]).begins_with("deco_"): overlap += 1
	check("daily-rewards-overlap-paid-zero", overlap == 0)

	# Save hygiene
	var copy = DailyLog.new(log.data)
	copy.restore(JSON.parse_string(JSON.stringify(log.archive())))
	check("daily-archive-roundtrip", copy.archive() == log.archive())
	copy.restore({"done":["bad","2026-13-40","2026-12-01","2026-12-01"],"best":{"2026-12-01":"x","2026-12-02":50},"rewards":["deco_flag","garden_theme",3],"trial_used":"yes","trial_until":-5,"last_seen":"now"})
	check("daily-restore-cleans-junk", copy.done == ["2026-12-01"] and copy.best.is_empty() and copy.rewards == ["deco_flag"] and not copy.trial_used and copy.trial_until == 0 and copy.last_seen == 0)

	# Real view: open, play and persist the Daily Deal
	var path: String = "user://isolated-daily-validation.json"
	for suffix in ["", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	var view = View.new()
	view.size = Vector2(720,1280)
	view.save_path = path
	view.auto_home = false
	view.clock_override = noon("2026-12-03")
	view.profile.lesson_seen = true
	view.profile.music = false
	view.profile.sound = false
	view.profile.motion = false
	root.add_child(view)
	await settle()
	view._harbor()
	await settle()
	view.modal.controls.daily.pressed.emit()
	await settle()
	check("daily-entry-in-voyage-panel",view.screen_mode=="calendar" and view.modal.controls.has("action"))
	view._begin(-2)
	await settle()
	check("daily-view-uses-todays-deal", view.logic.origin.field.map(func(v): return int(v)) == view.daily.deal_for("2026-12-03").field.map(func(v): return int(v)) and view.stage_label.text == view.s("daily_title") and view.daily_date == "2026-12-03")
	var routes: Array = read("res://qa/fixtures/daily-solutions.json")
	var route: Dictionary = routes.filter(func(r): return r.date == "2026-12-03")[0]
	for action in route.actions:
		if int(action) < 0: view._draw_card()
		else: view._pick(int(action))
	await settle()
	check("daily-route-clears-with-expected-score", view.logic.outcome == 1 and view.logic.bank == int(route.score))
	check("daily-win-recorded-not-as-chapter-progress", view.daily.done == ["2026-12-03"] and not view.profile.best.has("-2") and view.harbor.claimed.is_empty())
	view._daily_calendar()
	await settle()
	var labels: Array = []
	if is_instance_valid(view.modal):
		for node in view.modal.find_children("*","Label",true,false): labels.append(node.text)
	check("daily-result-panel-shows-streak", view.s("daily_streak") % 1 in labels and view.daily.current_streak(view._now())==1)
	var saved: Dictionary = read(path)
	check("daily-progress-saved", saved.preferences.daily.done == ["2026-12-03"] and saved.preferences.daily_date == "2026-12-03")
	view.queue_free()
	await settle()
	view = View.new()
	view.size = Vector2(720,1280)
	view.save_path = path
	view.auto_home = false
	view.clock_override = noon("2026-12-03") + 3600
	root.add_child(view)
	await settle()
	check("daily-restart-keeps-streak", view.daily.done_today(view._now()) and view.daily.current_streak(view._now()) == 1 and view.stage == -2)
	view.queue_free()
	for suffix in ["", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))

	var report: Dictionary = {"version":"0.4.2+daily","date":"2026-11-29","checks":checks,"count":checks.size(),"failures":failures,"scope":"Daily Deal data, streak rules, trial gate, paid-content overlap, save hygiene, real view clear with fixed clock; isolated save."}
	var output := FileAccess.open("res://qa/results/daily-report.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures}))
	quit(1 if failures else 0)
