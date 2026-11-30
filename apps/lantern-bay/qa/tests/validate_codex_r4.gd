extends SceneTree
const Daily=preload("res://code/daily_log.gd")
const Locale=preload("res://code/bay_locale.gd")
var view: Control
var checks: Array=[]
var shots: Array=[]
var failures: int=0
var prefix: String=""
var folder: String="res://qa/results/codex-r4-regression/"
var save_path: String="user://isolated-codex-r4.json"
func _initialize() -> void:call_deferred("run_checks")
func settle(n: int=6) -> void:
	for i in n:await process_frame
func check(id: String, ok: bool) -> void:
	checks.append({"name":prefix+id,"status":"passed" if ok else "failed"})
	if not ok:failures+=1;print("FAIL ",prefix,id)
func capture(id: String) -> void:
	RenderingServer.force_draw()
	var image:=root.get_texture().get_image()
	var file: String=prefix+id+".png"
	image.save_png(folder+file)
	shots.append({"file":file,"width":image.get_width(),"height":image.get_height()})
func buttons(screen: Node) -> Array:
	return screen.find_children("*","BaseButton",true,false).filter(func(n):return n.is_visible_in_tree() and not n.is_queued_for_deletion())
func primary_count(screen: Node) -> int:
	return buttons(screen).filter(func(n):return n.get("primary")==true).size()
func click(node: Control) -> void:
	var event:=InputEventMouseButton.new()
	event.position=node.get_global_rect().get_center();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true
	root.push_input(event,true);await settle(1)
	event=event.duplicate();event.pressed=false;root.push_input(event,true);await settle()
func compact(id: String, screen: Control, limit: int=6, primaries: int=1) -> void:
	check(id+"-one-primary",primary_count(screen)==primaries)
	check(id+"-click-count",buttons(screen).size()<=limit)
	var no_wide: bool=true
	for node in buttons(screen):
		if node.get("symbol")=="close" or node.text==view.s("dismiss"):no_wide=no_wide and node.size.x<=100
	check(id+"-no-full-width-close",no_wide)
func seed_home(stars: int, completed: bool=false) -> void:
	view.profile.best={};view.harbor.claimed=range(stars);view.harbor.built=0
	if completed:
		for i in 10:view.profile.best[str(i)]=120
	view._harbor()
func run_checks() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	if FileAccess.file_exists(save_path):DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	view=load("res://main.tscn").instantiate();view.save_path=save_path;view.auto_home=false
	view.profile.lesson_seen=true;view.profile.music=false;view.profile.sound=false;view.profile.motion=false
	view.clock_override=Daily.unix_for("2026-11-30")+12*3600
	root.add_child(view);await settle(12)
	for resolution in [Vector2i(390,844),Vector2i(720,1280)]:
		root.size=resolution;await settle(12)
		for language in ["zh","en","de"]:
			prefix="%s-%dx%d-"%[language,resolution.x,resolution.y]
			view.profile.language=language;view._apply_locale();view._build_hud()
			for state in [0,1,2,3]:
				seed_home(mini(state,2),state==3);await settle()
				compact("UX06-state%d"%state,view.modal,10)
				var hero: Control=view.modal.controls.play
				var maximum: float=0
				for node in buttons(view.modal):
					if node!=hero:maximum=maxf(maximum,node.size.x*node.size.y)
				check("UX06-hero-size-%d"%state,hero.size.x>=504 and hero.size.y>=120 and hero.size.x*hero.size.y>=maximum*3)
				check("UX06-progress-chapter-%d"%state,view.selected_chapter==view._progress_chapter() and not view.modal.controls.has("chapter0") and not view.modal.controls.has("share"))
				capture("UX06-home-state%d"%state)
			seed_home(2);await settle();await click(view.modal.controls.play)
			compact("UX06-construction",view.modal)
			check("UX06-construction-opens-without-spending",view.screen_mode=="construction" and view.harbor.balance()==2 and view.harbor.built==0)
			capture("UX06-construction")
			await click(view.modal.controls.build)
			check("UX06-original-build-transaction",view.harbor.built==1 and view.harbor.balance()==0)
			for stage in [0,14]:
				view._begin(stage);await settle()
				for run in [0,5]:
					view.logic.run=run;view._refresh();await settle()
					compact("UX07-stage%d-run%d"%[stage,run],view.painted,6)
					var texts: int=1 # draw-pile badge, drawn by _paint
					for node in view.painted.get_children():
						if node is Label and node.visible and not node.text.is_empty() and node!=view.wild_label:texts+=1
					check("UX07-text-budget-stage%d-run%d"%[stage,run],texts<=5)
					check("UX07-duplicate-labels-removed-%d-%d"%[stage,run],not view.status_label.visible and not view.bank_label.visible and not view.title_label.visible and view.chain_label.visible==(run>=2))
					capture("UX07-board-stage%d-run%d"%[stage,run])
			for state in [0,1,2]:
				view._begin(0);view.logic.outcome=1;view.logic.bank=212;view.longest=11;view.last_award=state!=2
				view.harbor.built=0;view.harbor.claimed=range(2 if state==1 else 1)
				view._ending();await settle()
				compact("UX08-state%d"%state,view.modal,3)
				var panel: Control=view.modal.find_child("ResultPrimary",true,false).get_parent()
				check("UX08-small-result-%d"%state,panel.size.y<=view.view_height*.45 and view.table_picture.visible)
				check("UX08-context-action-%d"%state,view.modal.find_child("ResultPrimary",true,false).caption==view.s("r4_go_build" if state==1 else "next"))
				capture("UX08-result-state%d"%state)
				var stars_before: Dictionary=view.harbor.archive().duplicate(true)
				await click(view.modal.find_child("ResultPrimary",true,false))
				check("UX08-primary-dispatch-%d"%state,(view.screen_mode=="construction" if state==1 else (view.screen_mode=="board" and view.stage==2)) and view.harbor.archive()==stars_before)
			for state in [0,1,2]:
				view.profile.best={}
				if state>0:view.profile.best["0"]=120
				view._map(2 if state==2 else 0);await settle()
				compact("UX09-state%d"%state,view.modal,15)
				check("UX09-navigation-count-%d"%state,buttons(view.modal).filter(func(n):return not n.has_meta("stage_id")).size()<=4 and view.modal.stops.size()==10)
				capture("UX09-route-state%d"%state)
			view._harbor();view._settings();await settle()
			compact("UX10-settings",view.modal,20,0)
			check("UX10-seven-real-toggles",view.modal.find_children("Toggle_*","CheckButton",true,false).size()==7)
			var before: bool=view.profile.music
			await click(view.modal.find_child("Toggle_music",true,false))
			check("UX10-toggle-input-and-save",view.profile.music!=before and JSON.parse_string(FileAccess.get_file_as_string(save_path)).preferences.music==view.profile.music)
			view.profile.music=false;view.music_player.stop()
			capture("UX10-settings")
			view._shop();await settle();compact("UX11-shop",view.modal,6,0)
			check("UX11-no-disabled-placeholder-purchases",buttons(view.modal).all(func(n):return not n.disabled) and not view.modal.controls.has("purchase") and not view.modal.controls.has("looks"))
			capture("UX11-shop")
			view.daily.restore({});view._harbor();view._daily_calendar();await settle()
			for claimed in [false,true]:
				compact("UX12-claimed"+str(claimed),view.modal,3)
				check("UX12-week-and-short-panel-"+str(claimed),view.modal.calendar_cells.size()==7 and view.modal.week_keys.size()==7 and view.modal.panel_rect.size.y<=view.view_height*.6)
				check("UX12-single-action-label-"+str(claimed),view.modal.controls.action.caption==view.s("r4_daily_play" if claimed else "daily_claim"))
				capture("UX12-daily-"+("after" if claimed else "before"))
				if not claimed:await click(view.modal.controls.action)
			check("UX12-one-shell-only",view.daily.shells==1 and view.daily.visits==[Daily.key_for(view.clock_override)])
		view.profile.language="fr";view._apply_locale();view._shop();await settle()
		prefix="fr-%dx%d-"%[resolution.x,resolution.y];compact("UX11-shop",view.modal,6,0);capture("UX11-shop")
	prefix="all-locales-"
	for option in Locale.choices():
		view.profile.language=option.id;view._apply_locale()
		var hero_fit: bool=true
		for stars in [0,2]:
			seed_home(stars);await settle()
			var hero: Button=view.modal.controls.play
			hero_fit=hero_fit and view.font.get_string_size(hero.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,38).x<hero.size.x-24 and view.font.get_string_size(hero.subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x<hero.size.x-24
		check(option.id+"-hero-no-shrink",hero_fit)
		view._settings();await settle()
		var fit: bool=true
		for node in view.modal.find_children("*","Label",true,false):
			if node.get_theme_font_size("font_size")==26 and not str(node.name).begins_with("SettingsSection_"):fit=fit and view.font.get_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x<=430 and node.size.y>=88
		check(option.id+"-toggle-row-no-shrink",fit)
	view._free_menu();await settle();compact("free-layout-picker",view.modal)
	view._confirm_retry();await settle();compact("retry-confirmation",view.modal)
	view.queue_free();await settle()
	if FileAccess.file_exists(save_path):DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	var report: Dictionary={"base":"cb560f7","count":checks.size(),"failures":failures,"checks":checks,"screenshots":shots,"physical_ios":"not_run","save":"isolated","primary_exceptions":"settings is a preferences list; unconfigured beta shop has no purchase CTA. Both intentionally zero, never a primary close or fake purchase."}
	FileAccess.open("res://qa/results/codex-r4-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	FileAccess.open(folder+"receipt.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures,"screenshots":shots.size()}))
	quit(1 if failures else 0)
