extends SceneTree

# Claude QA 2026-11-29 regression checks for the fixes listed in qa/AUDIT.md (C-01..C-06).
# Written without a local Godot binary: first run must be done by Codex/user with Godot 4.4.1.

const Rules = preload("res://code/round_rules.gd")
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

func write_raw(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func clear(path: String) -> void:
	for suffix in ["", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))

func make_view(path: String):
	var view = View.new()
	view.size=Vector2(720,1280)
	view.save_path=path
	view.auto_home=false
	view.profile.lesson_seen=true
	view.profile.music=false
	view.profile.sound=false
	view.profile.motion=false
	root.add_child(view)
	await settle()
	return view

func run_checks() -> void:
	var shapes: Array = read("res://data/shapes.json")
	var journey: Array = read("res://data/journey.json")
	var solutions: Array = read("res://qa/fixtures/journey-solutions.json")

	# C-05 undo history validated like the current state
	var rules = Rules.new()
	rules.begin(journey[0],shapes[0])
	for action in solutions[0].actions.slice(0,6):
		if int(action) == -1: rules.deal()
		else: rules.play(int(action))
	var good: Dictionary = JSON.parse_string(JSON.stringify(rules.archive()))
	check("c05-valid-history-loads",Rules.new().load_archive(good,shapes))
	var dup_card: Dictionary = good.duplicate(true)
	dup_card.rewind[0].reserve[0] = dup_card.rewind[0].surface[0]
	check("c05-history-duplicate-card-rejected",not Rules.new().load_archive(dup_card,shapes))
	var won_entry: Dictionary = good.duplicate(true)
	won_entry.rewind[0].outcome = 1
	check("c05-history-finished-entry-rejected",not Rules.new().load_archive(won_entry,shapes))
	var missing_key: Dictionary = good.duplicate(true)
	missing_key.rewind[0].erase("surface")
	check("c05-history-missing-key-rejected",not Rules.new().load_archive(missing_key,shapes))

	# C-01 unreadable save is preserved, not silently overwritten
	var path: String = "user://claude-fixes.json"
	clear(path)
	write_raw(path, "{\"preferences\": {\"best\": {\"0\": 212}")
	var view = await make_view(path)
	check("c01-corrupt-save-copied-aside",FileAccess.file_exists(path+".corrupt") and FileAccess.get_file_as_string(path+".corrupt").begins_with("{\"preferences\""))
	check("c01-game-still-starts",view.logic.origin.size() > 0 and view.logic.outcome == 0)
	view.queue_free()
	await settle()

	# C-02 wrong types in preferences do not crash and are cleaned
	clear(path)
	write_raw(path, JSON.stringify({"preferences":{"best":"x","form":9,"music":"yes","language":5,"stage":"abc","card_back":7,"lesson_seen":true},"round":"oops","longest":"long"}))
	view = await make_view(path)
	check("c02-best-reset-to-dictionary",view.profile.best is Dictionary and view.profile.best.is_empty())
	check("c02-form-out-of-range-reset",int(view.profile.form) == 0)
	check("c02-flag-type-reset",view.profile.music is bool)
	check("c02-language-normalized",view.profile.language is String and not view.profile.language.is_empty())
	check("c02-card-back-free-default",view.profile.card_back == "shell")
	view.queue_free()
	await settle()
	clear(path)
	write_raw(path, JSON.stringify({"preferences":{"best":{"0":212,"2":-5,"99":40,"x":3,"4":"9"},"lesson_seen":true,"stage":3}}))
	view = await make_view(path)
	check("c02-best-keeps-only-valid-entries",view.profile.best.keys() == ["0"] and int(view.profile.best["0"]) == 212)
	check("c02-missing-round-restarts-saved-stage",view.stage == 3)
	check("c02-harbor-credit-from-clean-best",view.harbor.claimed == [0])

	# C-03 language is the first settings row; picking a language keeps the picker open
	view._settings()
	await settle()
	var first_button: Button = null
	var lowest: float = INF
	for node in view.modal.find_children("*","Button",true,false):
		if node.position.y < lowest:
			lowest = node.position.y
			first_button = node
	check("c03-language-first-settings-row",first_button != null and first_button.text == view.s("language"))
	view._select_language("de")
	await settle()
	var titles: Array = []
	for node in view.modal.find_children("*","Label",true,false): titles.append(node.text)
	check("c03-picker-stays-open-after-choice",view.s("locale_title") in titles and view.profile.language == "de")
	view._select_language("zh")
	await settle()

	# C-04 cancelling retry on a finished round returns to the result panel
	view._begin(0)
	for action in solutions[0].actions:
		if int(action) == -1: view.logic.deal()
		else: view.logic.play(int(action))
	check("c04-fixture-route-wins",view.logic.outcome == 1)
	view._confirm_retry()
	await settle()
	view._back_from_retry()
	await settle()
	check("c04-result-panel-back-after-cancel",is_instance_valid(view.modal) and view.logic.outcome == 1)
	view.queue_free()
	clear(path)

	var report: Dictionary = {"version":"0.4.2+claude-qa","date":"2026-11-29","checks":checks,"count":checks.size(),"failures":failures,"scope":"Regression checks for Claude QA fixes C-01..C-05; isolated save path."}
	var output := FileAccess.open("res://qa/results/claude-fixes-report.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures}))
	quit(1 if failures else 0)
