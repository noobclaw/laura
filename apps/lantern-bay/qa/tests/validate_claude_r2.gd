extends SceneTree

# Claude QA round 2 (2026-11-29): chapter 2-4 rule text named stops 1-10 in every language.

const View = preload("res://code/bay_view.gd")
var checks: Array = []
var failures: int = 0

func check(label: String, passed: bool) -> void:
	checks.append({"name":label,"status":"passed" if passed else "failed"})
	if not passed: failures += 1

func _initialize() -> void:
	call_deferred("run_checks")

func settle() -> void:
	for i in 6: await process_frame

func labels(node: Node) -> Array:
	var texts: Array = []
	for item in node.find_children("*","Label",true,false): texts.append(item.text)
	return texts

func run_checks() -> void:
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/strings.json"))
	var ranges: bool = true
	var distinct: bool = true
	for language in words:
		var table: Dictionary = words[language]
		for chapter in [1, 2, 3]:
			var text: String = str(table.get("chapter_job_desc_%d" % chapter, ""))
			ranges = ranges and text.contains(str(chapter * 10 + 1)) and text.contains(str(chapter * 10 + 10))
			distinct = distinct and text != str(table.star_rule)
	check("r2-chapter-rule-text-names-own-stops-all-languages", ranges)
	check("r2-chapter-rule-text-differs-from-first-chapter", distinct)

	var path: String = "user://isolated-claude-r2.json"
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var view = View.new()
	view.size = Vector2(720,1280)
	view.save_path = path
	view.auto_home = false
	view.profile.lesson_seen = true
	view.profile.music = false
	view.profile.sound = false
	view.profile.motion = false
	root.add_child(view)
	await settle()
	view._harbor()
	await settle()
	var first_rules_accessible: bool=view.modal.controls.has("rules")
	view.modal.controls.rules.pressed.emit()
	await settle()
	check("r2-harbor-info-first-chapter-rule", first_rules_accessible and view.screen_mode=="home_rules" and view.s("star_rule") in labels(view.modal))
	view.selected_chapter = 3
	view._harbor()
	await settle()
	var card_text: Array = labels(view.modal)
	check("r3-later-building-card-has-own-description", view.s("chapter_job_desc_3_0") in card_text and card_text.count(view.s("chapter_job_desc_3")) == 0)
	view.modal.controls.rules.pressed.emit()
	await settle()
	var details: Array=labels(view.modal)
	check("r2-harbor-info-chapter-four-rule", view.screen_mode=="home_rules" and view.s("chapter_job_desc_3") in details and not view.s("star_rule") in details)
	view.queue_free()
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await settle()

	# Wild cards: earned on the 8th card of a chain, play any uncovered card, survive undo and saves.
	var Rules = preload("res://code/round_rules.gd")
	var shapes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/shapes.json"))
	var journey: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/journey.json"))
	var routes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://qa/fixtures/journey-solutions.json"))
	var route: Dictionary = routes[0]
	var rules = Rules.new()
	rules.begin(journey[int(route.stage)-1], shapes[int(journey[int(route.stage)-1].shape)])
	var steps: int = 0
	var earned_at: int = -1
	for action in route.actions:
		if int(action) < 0: rules.deal()
		else: rules.play(int(action))
		steps += 1
		if rules.wild_earned and earned_at < 0: earned_at = rules.run
		if rules.wilds > 0: break
	check("r2-wild-earned-on-eighth-card", earned_at == 8 and rules.wilds == 1)
	var odd_slot: int = -1
	for slot in rules.origin.field.size():
		if rules.exposed(slot) and slot not in rules.available(): odd_slot = slot
	var run_before: int = rules.run
	check("r2-wild-refuses-legal-or-covered-cards", not rules.play_wild(rules.available().front() if not rules.available().is_empty() else 99))
	check("r2-wild-plays-non-matching-uncovered-card", odd_slot >= 0 and rules.play_wild(odd_slot) and rules.wilds == 0 and rules.run == run_before + 1)
	rules.step_back()
	check("r2-undo-returns-the-wild", rules.wilds == 1 and rules.run == run_before)
	var stored: Dictionary = JSON.parse_string(JSON.stringify(rules.archive()))
	var reloaded = Rules.new()
	check("r2-wild-survives-save", reloaded.load_archive(stored, shapes) and reloaded.wilds == 1)
	stored.current.wilds = 5
	check("r2-save-rejects-impossible-wild-count", not Rules.new().load_archive(stored, shapes))
	var plain = Rules.new()
	plain.begin(journey[int(route.stage)-1], shapes[int(journey[int(route.stage)-1].shape)])
	for action in route.actions:
		if int(action) < 0: plain.deal()
		else: plain.play(int(action))
	check("r2-fixture-route-score-unchanged-with-wilds", plain.outcome == 1 and plain.bank == int(route.reference_route_score))
	var dead = Rules.new()
	dead.begin(journey[0], shapes[int(journey[0].shape)])
	dead.reserve = []
	var blocked_value: int = -1
	for value in 13:
		dead.surface = [value]
		if dead.available().is_empty(): blocked_value = value
	dead.surface = [blocked_value]
	var lost_without: bool = dead.stuck()
	dead.wilds = 1
	check("r2-held-wild-prevents-loss", blocked_value >= 0 and lost_without and not dead.stuck())

	# Hint must point to the wild when the draw pile is empty (review finding P2-1).
	var hinter = View.new()
	hinter.size = Vector2(720,1280)
	hinter.save_path = path
	hinter.auto_home = false
	hinter.profile.lesson_seen = true
	hinter.profile.music = false
	hinter.profile.sound = false
	hinter.profile.motion = false
	root.add_child(hinter)
	await settle()
	hinter._begin(0)
	hinter.logic.reserve = []
	hinter.logic.surface = [blocked_value]
	hinter.logic.wilds = 1
	hinter._hint()
	var hint_ok: bool = hinter.notice_label.text == hinter.s("wild_hint")
	hinter._draw_card()
	check("r2-hint-and-draw-point-to-held-wild", hint_ok and hinter.notice_label.text == hinter.s("wild_hint"))
	hinter.queue_free()
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await settle()

	view = View.new()
	view.size = Vector2(720,1280)
	view.save_path = path
	view.auto_home = false
	view.profile.lesson_seen = true
	view.profile.music = false
	view.profile.sound = false
	view.profile.motion = false
	root.add_child(view)
	await settle()
	view._begin(int(route.stage)-1)
	await settle()
	for i in steps:
		var action: int = int(route.actions[i])
		if action < 0: view._draw_card()
		else: view._pick(action)
	check("r2-view-shows-wild-count", view.logic.wilds == 1 and view.tip_label.text.contains(view.s("wild_count") % 1))
	# QA r3: the status line under the base card stays on one line in every language, and the
	# chain-value chip does not repeat the chain chip's word.
	var one_line: bool = true
	var distinct_chips: bool = true
	for language in words:
		view.profile.language = language
		view._refresh()
		var area: Rect2 = view.tip_label.get_meta("intended_area")
		var pixels: int = view.tip_label.get_theme_font_size("font_size")
		one_line = one_line and view.font.get_string_size(view.tip_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x <= area.size.x and pixels >= 18
		distinct_chips = distinct_chips and str(words[language]["bank"]).replace(" +%d","").strip_edges() != str(words[language]["chain"])
	view.profile.language = "en"
	view._refresh()
	check("r3-status-line-one-line-all-languages", one_line)
	check("r3-chain-value-chip-not-same-word-as-chain", distinct_chips)
	view._pick(odd_slot)
	check("r2-view-tap-uses-wild", view.logic.wilds == 0 and view.logic.vanished & (1 << odd_slot) != 0 and view.notice_label.text == view.s("wild_used"))
	view.queue_free()
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	# Singular star counts (round 3 finding: "1 Sterne", "1 stars").
	var plural_words: Dictionary = {"en":"stars","de":"Sterne","fr":"étoiles","es":"estrellas","it":"stelle","pt_BR":"estrelas"}
	var singular_ok: bool = true
	for language in plural_words:
		for key in ["star_balance_one","site_play_missing_one"]:
			singular_ok = singular_ok and not str(words[language][key] % 1).contains(plural_words[language])
	var counter = View.new()
	counter.size = Vector2(720,1280)
	counter.save_path = path
	counter.auto_home = false
	counter.profile.lesson_seen = true
	counter.profile.language = "de"
	counter.profile.best = {"0": 120}
	counter.profile.music = false
	counter.profile.sound = false
	counter.profile.motion = false
	root.add_child(counter)
	await settle()
	counter._harbor()
	await settle()
	check("r3-singular-star-text", singular_ok and counter.s("star_balance_one") % 1 in labels(counter.modal) and not counter.s("star_balance") % 1 in labels(counter.modal))
	counter.queue_free()
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await settle()

	var report: Dictionary = {"version":"0.4.3+claude-r2","date":"2026-11-29","checks":checks,"count":checks.size(),"failures":failures,"scope":"Chapter 2-4 rule text and harbor footer; isolated save."}
	var output := FileAccess.open("res://qa/results/claude-r2-report.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures}))
	quit(1 if failures else 0)
