extends SceneTree
var checks: Array=[]
var failures: int=0
var directory: String

func check(label: String, passed: bool) -> void:
	checks.append({"name":label,"status":"passed" if passed else "failed"})
	if not passed: failures+=1

func _initialize() -> void:
	call_deferred("run_checks")

func settle(frames: int=10) -> void:
	for i in frames: await process_frame
	RenderingServer.force_draw()

func shot(label: String) -> void:
	root.get_texture().get_image().save_png(directory+label+".png")

func inspect_screen(view: Control, label: String) -> void:
	var screen: Control=view.modal
	var in_bounds: bool=true
	var text_fits: bool=true
	var targets: bool=true
	for child in screen.get_children():
		if child is Label:
			if child.get_combined_minimum_size().y>child.get_meta("intended_area").size.y+1:
				print("TEXT_OVERFLOW ",label," ",child.text," minimum=",child.get_combined_minimum_size()," intended=",child.get_meta("intended_area"))
			text_fits=text_fits and child.get_combined_minimum_size().y<=child.get_meta("intended_area").size.y+1
			in_bounds=in_bounds and child.position.y>=0 and child.get_rect().end.y<=screen.tall+1
		if child is Button:
			in_bounds=in_bounds and child.position.x>=0 and child.get_rect().end.x<=720 and child.position.y>=0 and child.get_rect().end.y<=screen.tall+1
			targets=targets and minf(child.size.x,child.size.y)*view.painted.scale.x>=44
	check(label+"-labels-fit-height",text_fits)
	check(label+"-controls-in-view",in_bounds)
	check(label+"-all-new-tap-targets-at-least-44px",targets)
	check(label+"-keyboard-focus",root.gui_get_focus_owner()!=null)

func run_checks() -> void:
	directory=ProjectSettings.globalize_path("res://qa/results/")
	var path: String="user://isolated-chapter-render.json"
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var view=load("res://main.tscn").instantiate()
	view.auto_home=false
	view.save_path=path
	view.profile.lesson_seen=true
	view.profile.music=false
	view.profile.sound=false
	view.profile.motion=false
	root.add_child(view)
	await settle()
	var original: Dictionary=view.logic.archive().duplicate(true)
	for language in ["zh","en"]:
		view.profile.language=language
		view._apply_locale()
		view._build_hud()
		view._refresh()
		view._harbor()
		await settle()
		inspect_screen(view,"home-empty-"+language)
		shot("chapter-home-empty-"+language)
	view.profile.language="zh"
	for site in 3:
		var amount: int=[2,5,10][site]
		for i in amount:
			view.harbor.grant(i)
			view.profile.best[str(i)]=100
		view._harbor()
		await settle()
		shot("chapter-before-build-%d"%site)
		view.selected_chapter=0;view._construction()
		view._build_site(site)
		await settle()
		inspect_screen(view,"built-%d"%site)
		shot("chapter-home-built-%d"%(site+1))
	view.profile.motion=true
	view.harbor.built=0
	view.profile.best.erase("9") # Keep this animation fixture in chapter one.
	view._harbor()
	await settle()
	view.selected_chapter=0;view._open_harbor_screen("home")
	var nodes_before_build: int=view.modal.get_child_count()
	view._build_site(0)
	await settle(4)
	check("construction-has-original-star-motion",not view.modal.particles.is_empty())
	await create_timer(1.6).timeout
	await settle(4)
	check("construction-effect-cleans-up",view.modal.particles.is_empty() and view.modal.get_child_count()==nodes_before_build)
	view.profile.motion=false
	view.harbor.built=3
	for language in ["zh","en"]:
		view.profile.language=language
		view._apply_locale()
		view._build_hud()
		view._refresh()
		view._collection()
		await settle()
		inspect_screen(view,"collection-"+language)
		shot("chapter-collection-"+language)
	view._set_card_back(true)
	await settle()
	shot("chapter-shell-board")
	check("appearance-does-not-alter-live-game",view.logic.archive()==original)
	root.size=Vector2i(390,844)
	await settle(15)
	for language in ["zh","en"]:
		view.profile.language=language
		view._apply_locale()
		view._build_hud()
		view._refresh()
		view._harbor()
		await settle()
		inspect_screen(view,"phone-home-"+language)
		shot("chapter-phone-home-"+language)
		view._collection()
		await settle()
		inspect_screen(view,"phone-collection-"+language)
		shot("chapter-phone-collection-"+language)
	view._harbor()
	await settle()
	root.size=Vector2i(540,960)
	await settle(15)
	check("resize-keeps-harbor-open",view.screen_mode=="harbor")
	view._harbor_resume()
	view.profile.language="zh"
	view._build_hud()
	view._refresh()
	await settle()
	shot("chapter-board-fonts-zh")
	var report: Dictionary={"version":"0.4.2","date":"2026-11-29","checks":checks,"count":checks.size(),"failures":failures,"scope":"Real GL renderer, home/build/collection, ZH/EN, 540x960 and 390x844 desktop windows, animation lifecycle. Ledger values seeded for screenshots; all ten actual scripted wins verified separately. Not physical mobile or native pointer evidence."}
	var file:=FileAccess.open(directory+"chapter-render-report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures}))
	view.queue_free()
	await process_frame
	quit(1 if failures else 0)
