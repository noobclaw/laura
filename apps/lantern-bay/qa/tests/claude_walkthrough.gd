extends SceneTree

# Claude QA round 3 (2026-11-30): player-eye walkthrough from a fresh install.
# Renders every screen a new player meets, in zh and de, to res://qa/results/claude/r3/.
# Isolated save; no network; no store calls.

var out: String = "res://qa/results/claude/r3/"
var path: String = "user://isolated-claude-walkthrough.json"
var view: Control
var notes: Dictionary = {}

func _initialize() -> void:
	call_deferred("run")

func settle(frames: int = 10) -> void:
	for i in frames: await process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + name + ".png")

func fresh(language: String, keep_save: bool = false) -> void:
	if view: view.queue_free()
	await settle(3)
	if not keep_save and FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	view = load("res://main.tscn").instantiate()
	view.save_path = path
	view.clock_override = int(Time.get_unix_time_from_datetime_string("2026-12-03T12:00:00"))
	view.profile.language = language
	view.profile.music = false
	view.profile.sound = false
	root.add_child(view)
	await settle(30)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var routes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://qa/fixtures/journey-solutions.json"))
	for language in ["zh", "de"]:
		var p: String = language + "-"
		await fresh(language)
		notes[p + "cold-start-screen"] = view.screen_mode
		await shot(p + "01-cold-start")
		view._harbor_play()
		await settle(20)
		notes[p + "first-play-lesson"] = view._learning()
		await shot(p + "02-first-play")
		view.profile.lesson_seen = true
		view._close()
		view._begin(0)
		await settle(20)
		await shot(p + "03-board-start")
		var route: Dictionary = routes[0]
		var marks: Dictionary = {3: "04-combo-3", 5: "05-combo-5", 8: "06-combo-8"}
		var done_marks: Dictionary = {}
		for action in route.actions:
			if int(action) < 0: view._draw_card()
			else: view._pick(int(action))
			await settle(2)
			if view.logic.run in marks and not done_marks.has(view.logic.run) and view.logic.outcome == 0:
				done_marks[view.logic.run] = true
				await settle(8)
				await shot(p + marks[view.logic.run])
		await settle(6)
		await shot(p + "07-last-card")
		await create_timer(1.0).timeout
		await shot(p + "08-celebration")
		await create_timer(2.5).timeout
		await settle(10)
		await shot(p + "09-result-panel")
		notes[p + "won"] = view.logic.outcome == 1
		view._harbor()
		await settle(30)
		await shot(p + "10-home-after-first-win")
		view._map(0)
		await settle(20)
		await shot(p + "11-voyage-ch1")
		view._map(2)
		await settle(20)
		await shot(p + "12-voyage-ch3")
		view._harbor()
		await settle(10)
		view._settings()
		await settle()
		await shot(p + "13-settings")
		view._language()
		await settle()
		await shot(p + "14-language")
		view._harbor()
		await settle(10)
		view._shop()
		await settle()
		await shot(p + "15-shop")
		view._daily_calendar()
		await settle()
		await shot(p + "16-daily")
		view._harbor()
		await settle(10)
		view._share()
		await create_timer(2.0).timeout
		await settle(10)
		await shot(p + "17-share-preview-home")
		view._return_share()
		await settle(10)
		view._settings()
		await settle()
		view._feedback()
		await settle()
		await shot(p + "18-feedback")
		await fresh(language, true)
		notes[p + "restart-screen"] = view.screen_mode
		await shot(p + "19-restart-with-progress")
	view.queue_free()
	await settle(3)
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var output := FileAccess.open(out + "notes.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(notes, "  "))
	print("CLAUDE_WALKTHROUGH ", JSON.stringify(notes))
	quit(0)
