extends SceneTree
const FocusCue=preload("res://code/input_focus.gd")
const Daily=preload("res://code/daily_log.gd")
const Locale=preload("res://code/bay_locale.gd")
var view: Control
var checks: Array=[]
var shots: Array=[]
var failures: int=0
var prefix: String=""
var folder: String="res://qa/evidence/codex-r5/"
var save_path: String="user://isolated-codex-r5.json"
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
func click(node: Control, touch: bool=false) -> void:
	var event: InputEvent
	if touch:
		event=InputEventScreenTouch.new();event.index=0
	else:
		event=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT
	event.position=node.get_global_rect().get_center();event.pressed=true
	root.push_input(event,true)
	await settle(1)
	event=event.duplicate();event.pressed=false
	root.push_input(event,true)
	if touch:
		# Viewport injection bypasses the OS touch-to-mouse adapter. Supply its
		# emulated mouse stream explicitly; this is not a physical-device test.
		var mouse:=InputEventMouseButton.new()
		mouse.position=event.position;mouse.button_index=MOUSE_BUTTON_LEFT;mouse.device=-1;mouse.pressed=true
		root.push_input(mouse,true);await settle(1)
		mouse=mouse.duplicate();mouse.pressed=false;root.push_input(mouse,true)
	await settle()
func key(code: Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=code;event.physical_keycode=code;event.pressed=true
	root.push_input(event,true);await settle(1)
	event=event.duplicate();event.pressed=false;root.push_input(event,true);await settle()
func seed_home(stars: int) -> void:
	view.profile.best={};view.harbor.claimed=range(stars);view.harbor.built=0
	view._harbor()
func run_checks() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	if FileAccess.file_exists(save_path):DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	view=load("res://main.tscn").instantiate();view.save_path=save_path;view.auto_home=false
	view.profile.lesson_seen=true;view.profile.music=false;view.profile.sound=false;view.profile.motion=false
	view.clock_override=Daily.unix_for("2026-12-01")+12*3600
	root.add_child(view);await settle(12)
	for resolution in [Vector2i(390,844),Vector2i(720,1280)]:
		root.size=resolution;await settle(12)
		for language in ["zh","de"]:
			prefix="%s-%dx%d-"%[language,resolution.x,resolution.y]
			view.profile.language=language;view._apply_locale();view._build_hud()
			for stars in [0,1,2]:
				seed_home(stars);await settle()
				var before: Dictionary=view.harbor.archive().duplicate(true)
				check("UX16-home-click-budget-%d"%stars,buttons(view.modal).size()<=9)
				check("UX16-only-bottom-route-%d"%stars,not view.modal.controls.has("voyage") and view.modal.controls.has("nav_route") and buttons(view.modal).filter(func(n):return n.get("symbol")=="route").size()==1)
				var status: Label=view.modal.find_child("HomeBuildStatus",true,false)
				var expected: String=view.s("r5_build_ready")%view.s("r5_pier_name") if stars==2 else view.s("r5_build_missing")%[view.s("r5_pier_name"),2-stars]
				check("UX17-building-name-and-exact-deficit-%d"%stars,status.text==expected and not status.text.contains("0/3"))
				check("UX17-one-line-no-ellipsis-%d"%stars,view.font.get_string_size(status.text,HORIZONTAL_ALIGNMENT_LEFT,-1,status.get_theme_font_size("font_size")).x<=status.size.x and status.autowrap_mode==TextServer.AUTOWRAP_OFF)
				check("UX17-ready-badge-%d"%stars,bool(view.modal.controls.construction.get_meta("badge"))==(stars==2))
				check("UX16-checkin-badge-static-%d"%stars,bool(view.modal.controls.daily.get_meta("badge")) and view.modal.controls.daily.modulate==Color.WHITE)
				check("UX17-display-keeps-ledger-%d"%stars,view.harbor.archive()==before)
				capture("UX16-UX17-home-stars%d"%stars)
			await click(view.modal.controls.nav_route)
			check("UX16-route-pointer-dispatch",view.screen_mode=="voyage")
			for chapter in [0,1,3]:
				view._map(chapter);await settle()
				var title: Label=view.modal.get_node("ChapterSwitcherTitle")
				check("UX13-boundary-arrows-chapter%d"%chapter,view.modal.controls.has("previous")== (chapter>0) and view.modal.controls.has("next_chapter")==(chapter<3))
				check("UX13-centered-row-chapter%d"%chapter,is_equal_approx(title.position.x+title.size.x/2,360) and title.position.y>view.modal.controls.home.get_rect().end.y)
				check("UX13-header-fits-chapter%d"%chapter,view.font.get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title.get_theme_font_size("font_size")).x<=title.size.x)
				var corner_arrows: int=0
				for node in buttons(view.modal):
					if node.get("symbol")=="back" and node.position.x<96:corner_arrows+=1
				check("UX13-one-corner-back-chapter%d"%chapter,corner_arrows==1)
				check("UX13-ten-stops-chapter%d"%chapter,view.modal.stops.size()==10 and view.modal.controls.stop0.get_meta("stage_id")==int(view.modal.route[chapter*10]))
				capture("UX13-route-chapter%d"%(chapter+1))
			view._map(0);await settle();await click(view.modal.controls.next_chapter)
			check("UX13-next-actually-opens-chapter2",view.selected_chapter==1)
			await click(view.modal.controls.previous)
			check("UX13-previous-actually-opens-chapter1",view.selected_chapter==0)
			await click(view.modal.controls.home)
			check("UX13-back-actually-opens-home",view.screen_mode=="harbor")
			view._settings();await settle()
			var headings: Array=view.modal.find_children("SettingsSection_*","Label",true,false)
			check("UX14-three-groups",headings.size()==3)
			for i in headings.size():
				var heading: Label=headings[i]
				var previous_end: float=[88.0,headings[0].position.y+44+5*88,headings[1].position.y+44+2*88][i]
				var next_row: Control=view.modal.find_child(["Toggle_music","Toggle_peek","HelpButton"][i],true,false)
				check("UX14-group%d-size-spacing"%i,heading.get_theme_font_size("font_size")>=22 and heading.position.y-previous_end>=24 and next_row.position.y-heading.get_rect().end.y>=8)
				check("UX14-group%d-subtle-color"%i,heading.get_theme_color("font_color")==view.UI_SUBTLE and heading.get_theme_color("font_color")!=view.INK)
			var toggle: CheckButton=view.modal.find_child("Toggle_music",true,false)
			var before: bool=view.profile.music
			await click(toggle)
			check("UX15-mouse-no-focus-cue",not FocusCue.visible_for(toggle) and not FocusCue.navigation)
			check("UX15-mouse-toggles-and-saves",view.profile.music!=before and JSON.parse_string(FileAccess.get_file_as_string(save_path)).preferences.music==view.profile.music)
			view.profile.music=false;view.music_player.stop()
			capture("UX14-UX15-settings-mouse")
			await key(KEY_TAB)
			var owner: Control=root.gui_get_focus_owner()
			check("UX15-tab-shows-focus",is_instance_valid(owner) and FocusCue.visible_for(owner) and owner is CheckButton)
			capture("UX15-settings-keyboard-tab")
			if owner is CheckButton:
				var pressed_before: bool=owner.button_pressed
				await key(KEY_SPACE)
				check("UX15-keyboard-activation-still-works",owner.button_pressed!=pressed_before)
			var touch_toggle: CheckButton=view.modal.find_child("Toggle_haptics",true,false)
			before=touch_toggle.button_pressed
			await click(touch_toggle,true)
			check("UX15-touch-no-focus-cue",not FocusCue.navigation and not FocusCue.visible_for(touch_toggle))
			check("UX15-touch-activation-still-works",touch_toggle.button_pressed!=before)
			capture("UX15-settings-touch")
			var scroll: ScrollContainer=headings[0].get_parent().get_parent()
			scroll.scroll_vertical=10000;await settle()
			check("UX14-bottom-group-scroll-accessible",scroll.get_global_rect().encloses(view.modal.find_child("SupportButton",true,false).get_global_rect()))
			capture("UX14-settings-bottom")
			view.profile.music=false;view.profile.sound=false;view.music_player.stop()
	# Exercise the same home label for every supported locale, chapter and building.
	prefix="all-locales-"
	for option in Locale.choices():
		view.profile.language=option.id;view._apply_locale()
		for chapter in 4:
			for built in 4:
				var screen=preload("res://code/harbor_screen.gd").new()
				screen.state=view._chapter_state(chapter)
				screen.state.claimed=range(chapter*10,chapter*10+10);screen.state.built=built
				screen.chapter_index=chapter;screen.best={};screen.face_font=view.font;screen.text=view.words[option.id];screen.motion=false
				root.add_child(screen);await settle(1)
				var status: Label=screen.get_node("HomeBuildStatus")
				check("UX17-%s-chapter%d-built%d-fits"%[option.id,chapter,built],view.font.get_string_size(status.text,HORIZONTAL_ALIGNMENT_LEFT,-1,status.get_theme_font_size("font_size")).x<=status.size.x)
				screen.queue_free();await settle(1)
	view.queue_free();await settle()
	if FileAccess.file_exists(save_path):DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	var report: Dictionary={"base":"7862980","count":checks.size(),"failures":failures,"checks":checks,"screenshots":shots,"physical_ios":"not_run","save":"isolated","input":"Viewport mouse, screen-touch plus explicit emulated mouse stream, Tab and Space events; no direct pressed/toggled signal emission. Native OS touch adapter not tested."}
	FileAccess.open("res://qa/results/codex-r5-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	FileAccess.open(folder+"receipt.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures,"screenshots":shots.size()}))
	quit(1 if failures else 0)
