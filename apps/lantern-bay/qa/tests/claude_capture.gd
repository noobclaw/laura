extends SceneTree

# Claude QA round 2 (2026-11-29): render the screens used for the independent art review.
# Output: res://qa/results/claude/*.png plus idle-motion.json. Isolated save; no network.

var directory: String = "res://qa/results/claude/"
var path: String = "user://isolated-claude-capture.json"
var view: Control
var notes: Dictionary = {}

func _initialize() -> void:
	call_deferred("run")

func settle(frames: int = 8) -> void:
	for i in frames: await process_frame

func shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png(directory + name + ".png")
	return image

func fresh(language: String) -> void:
	if view: view.queue_free()
	await settle(3)
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	view = load("res://main.tscn").instantiate()
	view.auto_home = false
	view.save_path = path
	view.clock_override = int(Time.get_unix_time_from_datetime_string("2026-12-03T12:00:00"))
	view.profile.lesson_seen = true
	view.profile.language = language
	view.profile.music = false
	view.profile.sound = false
	view.profile.motion = true
	root.add_child(view)
	await settle(12)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	for language in ["zh", "de"]:
		await fresh(language)
		view._begin(0)
		await settle(20)
		var a: Image = await shot(language + "-board-idle-0s")
		await create_timer(5.0).timeout
		var b: Image = await shot(language + "-board-idle-5s")
		var changed: int = 0
		for y in range(0, a.get_height(), 4):
			for x in range(0, a.get_width(), 4):
				if a.get_pixel(x, y).to_rgba32() != b.get_pixel(x, y).to_rgba32(): changed += 1
		notes[language + "-idle-changed-samples"] = changed
		var options: Array = view.logic.available()
		if not options.is_empty():
			view._pick(int(options.front()))
			await settle(4)
			await shot(language + "-pick-feedback-4f")
			await settle(10)
			await shot(language + "-pick-feedback-14f")
		view._settings()
		await settle()
		await shot(language + "-settings")
		view._map()
		await settle()
		await shot(language + "-voyage-map")
		view._harbor()
		await settle(20)
		await shot(language + "-harbor-home")
		view._shop()
		await settle()
		await shot(language + "-shop")
		view._daily_calendar()
		await settle()
		await shot(language + "-daily-calendar")
		view._begin(-2)
		await settle(10)
		await shot(language + "-daily-board")
		for chapter in [1, 2, 3]:
			view.selected_chapter = chapter
			view._harbor()
			await settle(20)
			await shot(language + "-harbor-chapter-" + str(chapter + 1))
	view.queue_free()
	await settle(3)
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var output := FileAccess.open(directory + "notes.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(notes, "  "))
	print("CLAUDE_CAPTURE ", JSON.stringify(notes))
	quit(0)
