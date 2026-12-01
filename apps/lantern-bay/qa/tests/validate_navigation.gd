extends SceneTree
var view: Control
var checks: Array=[]
var failures: int=0
var path: String="user://isolated-navigation.json"
var directory: String="res://qa/results/navigation/"
func _initialize() -> void:call_deferred("run_checks")
func settle(n: int=6) -> void:
	for i in n:await process_frame
func check(name: String, ok: bool) -> void:
	checks.append({"name":name,"status":"passed" if ok else "failed"})
	if not ok:failures+=1;print("FAIL ",name)
func capture(name: String) -> void:
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png(directory+name+".png")
func click(point: Vector2) -> void:
	var e:=InputEventMouseButton.new()
	e.position=view.painted.position+point*view.painted.scale
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	root.push_input(e,true)
	await settle(1)
	e=e.duplicate()
	e.pressed=false
	root.push_input(e,true)
	await settle()
func spawn() -> void:
	view=load("res://main.tscn").instantiate()
	view.save_path=path
	view.profile.music=false
	view.profile.sound=false
	root.add_child(view)
	await settle(10)
func run_checks() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	if FileAccess.file_exists(path):DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	root.size=Vector2i(390,844)
	await spawn()
	check("fresh-start-is-home-not-lesson",view.screen_mode=="harbor" and not view._learning())
	check("home-has-no-back-to-board-arrow",not view.modal.controls.has("resume"))
	capture("home-first-launch")
	await click(view.modal.controls.play.get_rect().get_center())
	check("first-start-button-opens-tutorial",view._learning() and view.lesson_step==0)
	view._finish_lesson()
	view._begin(2)
	view.logic.bank=9
	view.profile.best={"0":212,"2":116}
	view._save()
	var original: Dictionary=view.logic.archive().duplicate(true)
	view.queue_free()
	await settle()
	await spawn()
	check("saved-in-progress-starts-at-home",view.screen_mode=="harbor" and view.logic.archive()==original)
	await click(view.modal.controls.construction.get_rect().get_center())
	for i in 3:
		await click(view.modal.controls["site"+str(i)].get_rect().get_center())
		check("site-%d-shows-correct-name-and-clear-action"%i,view.modal.job_title.text==view.s(view.modal.state.settings.jobs[i].title) and not view.modal.job_action.caption.is_empty())
	capture("home-building-detail")
	view._harbor();await settle()
	await click(view.modal.controls.nav_route.get_rect().get_center())
	check("home-route-button-opens-voyage",view.screen_mode=="voyage")
	check("voyage-boat-and-ten-stops",is_instance_valid(view.modal.boat) and view.modal.stops.size()==10 and not view.modal.controls.stop9.get_global_rect().intersects(view.modal.controls.next_chapter.get_global_rect()))
	check("first-chapter-route-keeps-source-mapping",view.modal.controls.stop1.get_meta("stage_id")==2)
	capture("voyage-zh")
	await click(view.modal.controls.next_chapter.get_rect().get_center())
	await click(view.modal.controls.next_chapter.get_rect().get_center())
	check("chapter-three-stops-21-to-30",view.modal.controls.stop0.get_meta("stage_id")==20 and view.modal.controls.stop9.get_meta("stage_id")==29)
	await click(view.modal.controls.home.get_rect().get_center())
	check("voyage-back-goes-home",view.screen_mode=="harbor")
	check("navigation-keeps-live-round",view.logic.archive()==original)
	view._settings()
	view._feedback()
	await settle()
	check("unpublished-review-shows-beta-info",view.screen_mode=="feedback" and view.modal.find_child("ReviewExplanation",true,false).size.x<=544)
	check("store-review-link-is-own-app-review-page",str(view.commerce.settings.review_url)=="https://apps.apple.com/app/id6840567995?action=write-review" and str(view.commerce.settings.share_url).begins_with("https://apps.apple.com/app/id6840567995"))
	view._harbor()
	view._share()
	await settle(12)
	check("share-opens-preview-without-success-claim",view.screen_mode=="share" and view.share_status.text==view.s("share_ready"))
	check("home-share-uses-harbor-achievement",view.share_exporter.stats.kind=="harbor" and view.share_exporter.stats.wins==2)
	view._native_share_cancelled()
	check("cancel-is-not-success",view.share_status.text==view.s("share_cancelled"))
	view._return_share()
	await settle()
	check("share-close-restores-home",view.screen_mode=="harbor" and not view.share_busy)
	view._settings()
	view._share()
	await settle(12)
	view._return_share()
	await settle()
	check("settings-share-close-restores-settings",view.screen_mode=="settings" and view.settings_origin=="harbor")
	view._return_settings_origin()
	view._harbor_resume()
	view._share()
	await settle(12)
	check("board-share-uses-round-stats",view.share_exporter.stats.kind=="round" and view.share_exporter.stats.score==9)
	capture("share-preview")
	view._return_share()
	check("share-close-restores-live-board",view.screen_mode=="board" and view.logic.archive()==original)
	view.logic.vanished=(1<<view.logic.origin.field.size())-1
	view.logic.outcome=1
	view._save()
	view.queue_free()
	await settle()
	await spawn()
	check("completed-save-starts-home-not-result-dialog",view.screen_mode=="harbor")
	for lang in ["zh","zh_TW","en","ja","ko","de","fr","es","it","pt_BR"]:
		view.profile.language=lang
		view._apply_locale()
		view._harbor()
		await settle()
		var fit: bool=true
		for item in view.modal.find_children("*","Label",true,false):fit=fit and item.get_minimum_size().y<=item.get_meta("intended_area").size.y+1
		view._map()
		await settle()
		for item in view.modal.find_children("*","Label",true,false):fit=fit and item.get_minimum_size().y<=item.get_meta("intended_area").size.y+1
		check("localized-home-and-route-fit-"+lang,fit)
		if lang in ["zh","en","de"]:capture("voyage-"+lang)
	view.queue_free()
	await settle()
	if FileAccess.file_exists(path):DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var out:=FileAccess.open("res://qa/results/navigation-report.json",FileAccess.WRITE)
	out.store_string(JSON.stringify({"count":checks.size(),"failures":failures,"checks":checks,"physical_ios":"not_run"},"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures}))
	quit(1 if failures else 0)
