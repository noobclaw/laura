extends SceneTree

# Claude QA round 3 (2026-11-30): rendering checks (needs a display; registered as a render suite).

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

func run_checks() -> void:
	var path: String = "user://isolated-claude-r3.json"
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# Share preview must fit its 422x528 box and leave the buttons uncovered (round 3 finding).
	var sharer = View.new()
	sharer.size = Vector2(720,1280)
	sharer.save_path = path
	sharer.auto_home = false
	sharer.profile.lesson_seen = true
	sharer.profile.music = false
	sharer.profile.sound = false
	sharer.profile.motion = false
	sharer.profile.best = {"0": 120}
	root.add_child(sharer)
	await settle()
	sharer._harbor()
	await settle()
	# Browsing chapter 3 on the voyage map must not make the card claim chapter 3 (round 3 finding).
	sharer.selected_chapter = 2
	sharer._share()
	check("r3-share-card-uses-progress-chapter", sharer._progress_chapter() == 0 and int(sharer.share_exporter.stats.chapter) == 1)
	for i in 240:
		await process_frame
		if is_instance_valid(sharer.modal) and sharer.modal.find_child("SharePreview",true,false) != null: break
	var preview: Control = sharer.modal.find_child("SharePreview",true,false) if is_instance_valid(sharer.modal) else null
	var covered: bool = false
	if preview != null:
		for node in sharer.modal.find_children("*","Button",true,false):
			if node.get_global_rect().intersects(preview.get_global_rect()): covered = true
	check("r3-share-preview-fits-and-leaves-buttons-free", preview != null and preview.size.is_equal_approx(Vector2(422,528)) and not covered)
	sharer.queue_free()
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await settle()

	var report: Dictionary = {"version":"0.4.3+claude-r3","date":"2026-11-30","checks":checks,"count":checks.size(),"failures":failures,"scope":"Share preview layout on native (non-web) builds; isolated save."}
	var output := FileAccess.open("res://qa/results/claude-r3-report.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures}))
	quit(1 if failures else 0)
