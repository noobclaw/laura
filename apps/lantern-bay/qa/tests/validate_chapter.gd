extends SceneTree

const Progress = preload("res://code/harbor_progress.gd")
const View = preload("res://code/bay_view.gd")
var checks: Array = []
var failures: int = 0

func check(label: String, passed: bool) -> void:
	checks.append({"name":label,"status":"passed" if passed else "failed"})
	if not passed: failures += 1

func _initialize() -> void:
	call_deferred("run_checks")

func settle() -> void:
	for i in 3: await process_frame

func run_checks() -> void:
	var progress = Progress.new()
	check("chapter-route-is-complete-unique-and-numbered",progress.settings.chapter_route.size()==10 and progress.ordinal(0)==1 and progress.ordinal(2)==2 and progress.ordinal(5)==10 and progress.following(0)==2 and progress.following(5)==10)
	progress.restore({}, {"0":212,"2":142,"11":500,"bad":1})
	check("legacy-best-retrocredits-only-first-ten",progress.claimed==[0,2] and progress.balance()==2)
	check("duplicate-first-win-does-not-award",not progress.grant(0) and progress.balance()==2)
	check("free-and-later-stages-do-not-award",not progress.grant(-1) and not progress.grant(10))
	check("construction-cannot-skip-order",not progress.build(1) and progress.built==0)
	check("first-build-costs-two",progress.build(0) and progress.balance()==0 and progress.built==1)
	check("repeated-construction-cannot-charge-twice",not progress.build(0) and progress.balance()==0)
	check("insufficient-stars-cannot-build",not progress.build(1) and progress.built==1)
	progress.restore({"claimed":[0,0,1,"2",-1,44],"built":3}, {})
	check("invalid-ledger-normalized-without-negative-balance",progress.claimed==[0,1] and progress.built==1 and progress.balance()==0)
	var path: String="user://isolated-chapter-validation.json"
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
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
	var initial: Dictionary=view.logic.archive().duplicate(true)
	view._harbor()
	await settle()
	check("harbor-entry-preserves-live-game",view.logic.archive()==initial and view.screen_mode=="harbor")
	check("zero-stars-offers-play-instead-of-dead-build-button",not view.modal.controls.play.disabled and view.modal.controls.play.caption==view.s("r4_depart") and view.harbor.built==0)
	view._harbor_resume()
	var routes: Array=JSON.parse_string(FileAccess.get_file_as_string("res://qa/fixtures/journey-solutions.json"))
	for stage in 10:
		view._begin(stage)
		for action in routes[stage].actions:
			if int(action)<0: view._draw_card()
			else: view._pick(int(action))
		await settle()
		check("stop-%02d-legal-route-clears-and-awards-one"%(stage+1),view.logic.outcome==1 and view.logic.bank==int(routes[stage].reference_route_score) and view.harbor.claimed.size()==stage+1 and view.last_award)
		var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
		check("stop-%02d-reward-and-win-persist-together"%(stage+1),saved.preferences.harbor.claimed.size()==stage+1 and saved.round.current.outcome==1)
		view._harbor()
		await settle()
		if stage in [1,4,9]:
			var job: int=[1,4,9].find(stage)
			view.selected_chapter=0
			view._construction()
			view._build_site(job)
			await settle()
			check("construction-%d-right-scene-and-budget"%job,view.harbor.built==job+1 and view.harbor.balance()==0 and view.modal.scene.texture.resource_path.ends_with("stage-%d.png"%(job+1)))
			var before: Dictionary=view.harbor.archive()
			view.selected_chapter=0
			view._construction()
			view._build_site(job)
			check("construction-%d-double-tap-is-idempotent"%job,view.harbor.archive()==before)
		check("stop-%02d-navigation-does-not-reward-again"%(stage+1),not view.harbor.grant(stage))
	var complete: Dictionary=view.harbor.archive().duplicate(true)
	check("ten-stars-exactly-cover-all-three-jobs",view.harbor.balance()==0 and view.harbor.earned()==10 and view.harbor.spent()==10 and view.harbor.built==3)
	view._begin(0)
	for action in routes[0].actions:
		if int(action)<0: view._draw_card()
		else: view._pick(int(action))
	await settle()
	check("replay-wins-update-score-without-extra-star",view.logic.outcome==1 and not view.last_award and view.harbor.archive()==complete)
	view._set_card_back(true)
	await settle()
	check("appearance-after-win-preserves-completed-deal",view.stage==0 and view.logic.outcome==1 and view.harbor.archive()==complete)
	view._set_card_back(false)
	view._begin(10)
	var archive: Dictionary=view.logic.archive().duplicate(true)
	view._collection()
	await settle()
	check("cosmetics-preview-is-separate-from-building-progress",view.screen_mode=="collection" and view.harbor.archive()==complete)
	view._set_card_back(true)
	await settle()
	check("free-shell-selection-keeps-round-and-stars",view.shell_active and view.tabletop.back_art.resource_path.ends_with("card-back-shell.png") and view.logic.archive()==archive and view.harbor.archive()==complete)
	view._save()
	var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	check("appearance-saved-without-purchase-rights",saved.preferences.card_back=="shell" and not saved.preferences.has("purchases"))
	view.queue_free()
	await settle()
	view=View.new()
	view.size=Vector2(720,1280)
	view.save_path=path
	view.auto_home=false
	root.add_child(view)
	await settle()
	check("restart-keeps-construction-progress-and-round",view.harbor.archive()==complete and view.logic.archive()==archive)
	check("restart-keeps-selected-free-shell",view.shell_active and view.tabletop.back_art.resource_path.ends_with("card-back-shell.png"))
	view._help()
	for action in [1,2,3,0,-1,4,5]:
		if action<0: view._draw_card()
		else: view._pick(action)
	await settle()
	check("tutorial-never-awards-construction-stars",view.harbor.archive()==complete)
	view._finish_lesson()
	view.profile.language="en"
	view._harbor()
	await settle()
	check("english-construction-screen-has-focus",root.gui_get_focus_owner()!=null)
	var covered: bool=view.words.zh.keys().size()==view.words.en.keys().size()
	for key in view.words.zh: covered=covered and view.words.en.has(key) and not str(view.words.en.get(key,"")).is_empty()
	check("all-construction-collection-strings-localized",covered)
	var report: Dictionary={"date":"2026-11-29","version":"0.4.2","checks":checks,"count":checks.size(),"failures":failures,"scope":"Isolated ledger migration, all ten actual screen/core scripted clears, 2/3/5 star builds, duplicate input, restart and persistent free appearance. Not real-pointer or player preference evidence."}
	var file:=FileAccess.open("res://qa/results/chapter-report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures}))
	view.queue_free()
	await settle()
	quit(1 if failures else 0)
