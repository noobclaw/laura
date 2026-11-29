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
	check("r2-harbor-footer-first-chapter-rule", view.s("star_rule") in labels(view.modal))
	view.selected_chapter = 3
	view._harbor()
	await settle()
	var footer: Array = labels(view.modal)
	check("r2-harbor-footer-chapter-four-rule", view.s("chapter_job_desc_3") in footer and not view.s("star_rule") in footer)
	view.queue_free()
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	var report: Dictionary = {"version":"0.4.3+claude-r2","date":"2026-11-29","checks":checks,"count":checks.size(),"failures":failures,"scope":"Chapter 2-4 rule text and harbor footer; isolated save."}
	var output := FileAccess.open("res://qa/results/claude-r2-report.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures}))
	quit(1 if failures else 0)
