extends SceneTree

const View = preload("res://code/bay_view.gd")
const Rules = preload("res://code/round_rules.gd")
var checks: Array = []
var failures: int = 0

func check(label: String, passed: bool) -> void:
	checks.append({"name":label,"status":"passed" if passed else "failed"})
	if not passed: failures += 1

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var path: String = "user://isolated-lesson-validation.json"
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var view = View.new()
	view.size = Vector2(720,1080)
	view.auto_home = false
	view.save_path = path
	view.profile.music = false
	view.profile.sound = false
	root.add_child(view)
	await process_frame
	await process_frame
	var original: Dictionary = view.held_round.archive().duplicate(true)
	var best: Dictionary = view.profile.best.duplicate(true)
	check("first-entry-guides-without-replacing-round",view.lesson_step==0 and view.logic.remaining()==6 and original.origin.field.size()==28)
	var initial: Dictionary = view.logic.snapshot()
	view._pick(3)
	view._draw_card()
	view._undo()
	check("wrong-card-early-draw-and-undo-do-not-advance",view.lesson_step==0 and view.logic.snapshot()==initial)
	view._pick(1)
	check("first-pick-makes-nine-the-base",view.lesson_step==1 and int(view.logic.surface.back())%13==7)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var restored = Rules.new()
	check("save-during-guide-keeps-real-round",restored.load_archive(saved.round,view.shapes) and restored.archive()==original)
	view.queue_free()
	await process_frame
	view = View.new()
	view.size = Vector2(720,1080)
	view.auto_home = false
	view.save_path = path
	view.profile.music = false
	view.profile.sound = false
	root.add_child(view)
	await process_frame
	await process_frame
	check("restart-mid-guide-preserves-round",view.lesson_step==0 and view.held_round.archive()==original)
	view._pick(1)
	view._pick(2)
	check("two-covering-cards-reveal-queen",view.lesson_step==2 and view.logic.exposed(0))
	var before_language: Dictionary = view.logic.snapshot()
	view._language()
	view._select_language("en")
	check("language-change-keeps-guide-and-round",view.profile.language=="en" and view.lesson_step==2 and view.logic.snapshot()==before_language and view.held_round.archive()==original)
	view._pick(3)
	view._pick(0)
	check("queen-forces-draw-step",view.lesson_step==4 and view.logic.available().is_empty() and view.logic.remaining()==2)
	view._draw_card()
	check("drawing-three-resets-chain-and-unblocks-four",view.lesson_step==5 and view.logic.run==0 and int(view.logic.surface.back())%13==1 and view.logic.available()==[4])
	view._pick(4)
	view._pick(5)
	await process_frame
	check("guide-clears-six-cards-with-ordinary-rules",view.lesson_step==7 and view.logic.outcome==1 and view.logic.remaining()==0 and view.logic.bank==26)
	check("guide-does-not-award-journey-progress",view.profile.best==best)
	view._finish_lesson()
	await process_frame
	check("completion-restores-exact-archive",view.logic.archive()==original and view.profile.lesson_seen and view.lesson_step==-1)
	var available: Array = view.logic.available()
	if available.is_empty(): view._draw_card()
	else: view._pick(int(available[0]))
	var in_progress: Dictionary = view.logic.archive().duplicate(true)
	var held_longest: int = view.longest
	view._help()
	view._pick(1)
	view._finish_lesson()
	await process_frame
	check("replay-then-skip-preserves-ongoing-moves-and-longest",view.logic.archive()==in_progress and view.longest==held_longest)
	view.queue_free()
	await process_frame
	view = View.new()
	view.size=Vector2(720,1080)
	view.auto_home=false
	view.save_path=path
	view.profile.music=false
	view.profile.sound=false
	root.add_child(view)
	await process_frame
	await process_frame
	check("completed-guide-does-not-auto-repeat-after-restart",view.lesson_step==-1 and JSON.parse_string(JSON.stringify(view.logic.archive()))==JSON.parse_string(JSON.stringify(in_progress)) and view.profile.language=="en")
	check("restored-rewind-remains-usable",view.logic.step_back() and view.logic.snapshot()==original.current)
	var translated: bool = view.words.zh.keys().size()==view.words.en.keys().size()
	for key in view.words.zh:
		translated = translated and view.words.en.has(key) and not str(view.words.en.get(key,"")).is_empty()
	check("chinese-and-english-resource-keys-covered",translated)
	var report: Dictionary={"date":"2026-11-29","engine":Engine.get_version_info().string,"checks":checks,"count":checks.size(),"failures":failures,"scope":"Headless integration of the actual screen and core: tutorial, wrong input, save/resume isolation, localization, completion, skip and replay. Does not establish player comprehension."}
	var file := FileAccess.open("res://qa/results/lesson-report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures}))
	view.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)
