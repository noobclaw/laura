extends SceneTree

const View = preload("res://code/bay_view.gd")
var checks: Array = []
func check(label: String, passed: bool) -> void:
	checks.append({"name":label,"status":"passed" if passed else "failed"})

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var view = View.new()
	view.size = Vector2(720,1280)
	view.auto_home = false
	view.save_path = "user://ios-lifecycle-audit.json"
	view.profile.lesson_seen = true
	view.profile.music = false
	view.profile.sound = false
	root.add_child(view)
	for i in 4: await process_frame
	view.music_player.volume_db = -80
	view.profile.music = true
	view.music_player.play()
	view._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check("background-pauses-music",view.application_in_background and view.music_player.stream_paused)
	check("background-persists-round",FileAccess.file_exists(view.save_path))
	view._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check("foreground-resumes-enabled-music",not view.application_in_background and not view.music_player.stream_paused)
	view.profile.music = false
	view.music_player.stop()
	view._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	view._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check("foreground-keeps-disabled-music-off",not view.application_in_background and not view.music_player.playing)
	check("desktop-usable-rect-unchanged",view._usable_rect() == Rect2(Vector2.ZERO,view.size))
	var path: String = view.save_path
	view.queue_free()
	await process_frame
	for suffix in ["", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	var failures: int = checks.filter(func(c): return c.status == "failed").size()
	var report := {"checks":checks,"count":checks.size(),"failures":failures,"physical_iOS":"not_run","scope":"Synthetic lifecycle notifications and desktop safe-area fallback; not a physical-device claim"}
	var file := FileAccess.open("res://qa/results/ios-lifecycle-report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	print(JSON.stringify(report))
	quit(1 if failures else 0)
