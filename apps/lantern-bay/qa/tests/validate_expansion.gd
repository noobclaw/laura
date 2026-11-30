extends SceneTree
const View=preload("res://code/bay_view.gd")
const Daily=preload("res://code/daily_log.gd")
const Chapter=preload("res://code/chapter_progress.gd")
var checks: Array=[]
var failures: int=0
var path: String="user://isolated-expansion.json"

func check(label: String, ok: bool) -> void:
	checks.append({"name":label,"status":"passed" if ok else "failed"})
	if not ok: failures+=1;print("FAIL ",label)

func _initialize() -> void: call_deferred("run_checks")
func settle(frames: int=5) -> void:
	for i in frames: await process_frame

func capture(name: String) -> void:
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png("res://qa/results/expansion/"+name+".png")

func run_checks() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa/results/expansion"))
	var logbook=Daily.new()
	var noon: int=Daily.unix_for("2026-12-03")+43200
	check("first-visit-claims-one-keepsake",logbook.claim_visit(noon).status=="claimed" and logbook.shells==1)
	check("same-day-idempotent",logbook.claim_visit(noon+20).status=="already_done" and logbook.shells==1)
	check("next-day-claims",logbook.claim_visit(noon+86400).status=="claimed" and logbook.shells==2)
	check("clock-rollback-refused",logbook.claim_visit(noon-86400).status=="clock" and logbook.shells==2)
	var copy=Daily.new()
	copy.restore(JSON.parse_string(JSON.stringify(logbook.archive())))
	check("visit-inventory-roundtrip",copy.archive()==logbook.archive())
	var late: Dictionary=Daily.new().record_win("2026-12-03",150,Daily.unix_for("2026-12-04")+10,false)
	check("midnight-reason-is-expired-not-claimed",not late.counted and late.reason=="expired")
	for index in [1,2,3]:
		var chapter=Chapter.new(index)
		check("chapter-%d-wrong-stage-no-star"%index,not chapter.grant(0))
		for i in range(index*10,index*10+10): chapter.grant(i)
		check("chapter-%d-ten-first-win-stars"%index,chapter.earned()==10 and not chapter.grant(index*10))
		check("chapter-%d-235-costs"%index,chapter.build(0) and chapter.balance()==8 and chapter.build(1) and chapter.balance()==5 and chapter.build(2) and chapter.balance()==0)
		var restored=Chapter.new(index)
		restored.restore(JSON.parse_string(JSON.stringify(chapter.archive())),{})
		check("chapter-%d-save-roundtrip"%index,restored.archive()==chapter.archive())
	for suffix in ["",".tmp",".corrupt"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	var policy=preload("res://code/review_policy.gd").new()
	policy.restore({},noon)
	check("review-never-on-first-day",not policy.eligible(noon+100,3,true,true))
	check("review-eligible-after-achievement-next-day",policy.eligible(noon+86400,3,false,false))
	policy.mark_requested(noon+86400)
	check("review-cooldown-29-days",not policy.eligible(noon+30*86400,4,true,false))
	check("review-cooldown-31-days",policy.eligible(noon+32*86400,4,true,false))
	policy.requests=3
	check("review-maximum-three-requests",not policy.eligible(noon+300*86400,40,true,true))
	var view=View.new()
	view.save_path=path
	view.auto_home=false
	view.profile.lesson_seen=true
	view.profile.music=false
	view.profile.sound=false
	view.profile.motion=false
	view.clock_override=noon
	root.add_child(view)
	await settle()
	view._harbor()
	await settle()
	check("home-calendar-and-settings-entries",view.modal.controls.has("daily") and view.modal.controls.has("settings"))
	view.modal.controls.daily.pressed.emit()
	await settle()
	check("calendar-opens-from-home",view.screen_mode=="calendar" and view.modal.controls.has("action"))
	capture("calendar-before-zh")
	view.modal.controls.action.pressed.emit()
	await settle()
	check("claim-delivers-and-disables-button",view.daily.shells==1 and view.modal.controls.action.caption==view.s("r4_daily_play"))
	capture("calendar-claimed-zh")
	view._claim_daily()
	check("double-ui-claim-no-extra",view.daily.shells==1)
	view._return_calendar_origin()
	await settle()
	check("calendar-close-restores-home",view.screen_mode=="harbor")
	view.modal.controls.settings.pressed.emit()
	await settle()
	check("settings-open-from-home",view.screen_mode=="settings")
	var settings_targets: bool=true
	for node in view.modal.find_children("*","Button",true,false):settings_targets=settings_targets and node.size.y>=82
	check("settings-all-targets-at-least-82",settings_targets)
	capture("settings-zh")
	view._return_settings_origin()
	await settle()
	check("settings-close-restores-home",view.screen_mode=="harbor")
	for index in [1,2,3]:
		view._select_chapter(index)
		await settle()
		check("chapter-%d-opens-correct-ledger"%index,view.modal.state==view.later_chapters[index-1])
		for stage in range(index*10,index*10+10): view.later_chapters[index-1].grant(stage)
		for built in 3: view._build_site(built);await settle()
		check("chapter-%d-completes-three-original-buildings"%index,view.modal.state.built==3)
		capture("chapter-%d-completed"%index)
	view._harbor_resume()
	view._begin(0)
	var original: Dictionary=view.logic.archive().duplicate(true)
	view._settings()
	await settle()
	view.profile.sound=false
	view._sound("tick")
	check("muted-sfx-do-not-start",view.voices.all(func(player):return not player.playing))
	view._close()
	view.celebration.motion=false
	view.celebration.win("Test",false)
	await settle()
	check("reduced-motion-celebration-finishes",not view.celebration.active)
	check("effects-do-not-change-round",view.logic.archive()==original)
	view.profile.sound=true
	view._sound("tick")
	check("button-sound-is-new-original-tick",view.voices[(view.voice-1)%6].stream.resource_path=="res://assets/tick.wav")
	view._notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
	check("background-stops-click-voices",view.voices.all(func(player):return not player.playing))
	view.profile.music=true
	view.music_player.play()
	view._notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
	check("background-pauses-new-music",view.music_player.stream.resource_path=="res://assets/baylight.wav" and view.music_player.stream_paused)
	view._notification(MainLoop.NOTIFICATION_APPLICATION_RESUMED)
	check("foreground-restores-music-preference",not view.music_player.stream_paused)
	view.profile.music=false
	view.music_player.stop()
	view.profile.sound=false
	view._save()
	var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	check("calendar-and-chapters-persist",saved.preferences.daily.shells==1 and saved.preferences.chapters["3"].built==3)
	var before: Dictionary=view.daily.archive()
	view.save_path="user://missing-directory/invalid.json"
	view.clock_override+=86400
	view._claim_daily()
	check("save-failure-rolls-back-reward",view.daily.archive()==before)
	view.save_path=path
	view.queue_free()
	await settle()
	var fresh=View.new()
	fresh.save_path=path
	fresh.auto_home=false
	fresh.clock_override=noon
	root.add_child(fresh)
	await settle()
	check("restart-keeps-claimed-reward",fresh.daily.shells==1 and Daily.key_for(noon) in fresh.daily.visits)
	fresh.queue_free()
	await settle()
	for suffix in ["",".tmp",".corrupt"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	var report={"checks":checks,"count":checks.size(),"failures":failures,"physical_phone":"not_run","scope":"isolated calendar claim, atomic save rollback, all chapter ledgers/builds, settings and reduced-motion lifecycle"}
	var file:=FileAccess.open("res://qa/results/expansion/report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures}))
	quit(1 if failures else 0)
