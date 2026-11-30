extends SceneTree
const View=preload("res://code/bay_view.gd")
const Daily=preload("res://code/daily_log.gd")
const Locale=preload("res://code/bay_locale.gd")
var view: Control
var checks: Array=[]
var failures: int=0
var shots: Array=[]
var links: Array=[]
var prefix: String
var directory: String="res://qa/results/codex-r3-regression/"
var save_path: String="user://isolated-codex-r3.json"
func _initialize() -> void:call_deferred("run_checks")
func settle(frames: int=6) -> void:
	for i in frames:await process_frame
func check(name: String, ok: bool) -> void:
	checks.append({"name":prefix+name,"status":"passed" if ok else "failed"})
	if not ok:failures+=1;print("FAIL ",prefix,name)
func capture(id: String) -> void:
	RenderingServer.force_draw()
	var image:=root.get_texture().get_image()
	var name: String=prefix+id+".png"
	image.save_png(directory+name)
	shots.append({"file":name,"width":image.get_width(),"height":image.get_height()})
func click_control(node: Control) -> void:
	var ancestor: Node=node.get_parent()
	while ancestor!=null:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(node)
			await settle()
			break
		ancestor=ancestor.get_parent()
	var position: Vector2=node.get_global_rect().get_center()
	var event:=InputEventMouseButton.new()
	event.position=position;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true
	root.push_input(event,true)
	await settle(1)
	event=event.duplicate();event.pressed=false;root.push_input(event,true)
	await settle()
func primary_count(screen: Control) -> int:
	var count: int=0
	for node in screen.find_children("*","Button",true,false):
		if node.is_visible_in_tree() and node.get("primary")==true:count+=1
	return count
func inside(node: Control, parent: Control) -> bool:
	return parent.get_global_rect().encloses(node.get_global_rect())
func close_review() -> void:
	var buttons: Array=view.modal.find_children("*","Button",true,false)
	await click_control(buttons[0])
func run_checks() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	if FileAccess.file_exists(save_path):DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	view=load("res://main.tscn").instantiate();view.save_path=save_path;view.auto_home=false
	view.profile.lesson_seen=true;view.profile.music=false;view.profile.sound=false;view.profile.motion=false
	view.clock_override=Daily.unix_for("2026-11-29")+12*3600
	view.external_link_handler=func(url: String):links.append(url)
	root.add_child(view);await settle(12)
	for resolution in [Vector2i(390,844),Vector2i(720,1280)]:
		root.size=resolution;await settle(12)
		for language in ["zh","de","fr"]:
			prefix="%s-%dx%d-"%[language,resolution.x,resolution.y]
			view.profile.language=language;view._apply_locale();view.selected_chapter=0
			view._build_hud();view._refresh()
			view.commerce.settings.store_public=false
			view._harbor();view._settings();await settle()
			var review: Button=view.modal.find_child("ReviewButton",true,false)
			var support: Button=view.modal.find_child("SupportButton",true,false)
			var share: Button=view.modal.find_child("ShareButton",true,false)
			check("UX01-separate-clickable-buttons-in-panel",review!=null and support!=null and review!=support and review.caption!=support.caption and not review.disabled and not support.disabled and inside(review,review.get_parent()) and inside(support,support.get_parent()) and not review.get_rect().intersects(support.get_rect()))
			var equal_type: bool=true
			for item in [review,support,share]:equal_type=equal_type and item.get_theme_font_size("font_size")==26 and view.font.get_string_size(item.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x<=item.size.x-12
			check("UX01-review-support-share-same-font-without-shrink",equal_type)
			capture("UX01-settings-beta")
			links.clear();await click_control(review)
			check("UX01-unpublished-rating-explains-without-link",view.screen_mode=="feedback" and links.is_empty())
			capture("UX01-rating-beta");await close_review()
			support=view.modal.find_child("SupportButton",true,false);await click_control(support)
			check("UX01-unpublished-support-still-opens-support",links==["https://256btc.com/support/"] and view.screen_mode=="settings")
			view.commerce.settings.store_public=true;links.clear()
			review=view.modal.find_child("ReviewButton",true,false);await click_control(review)
			check("UX01-published-rating-opens-configured-review-url",links==[view.commerce.settings.review_url] and view.screen_mode=="settings")
			support=view.modal.find_child("SupportButton",true,false);await click_control(support)
			check("UX01-published-support-remains-independent",links.back()=="https://256btc.com/support/" and links.size()==2)
			capture("UX01-settings-published");view.commerce.settings.store_public=false
			for stars in 3:
				view.harbor.claimed=range(stars);view.harbor.built=0;view.profile.best={}
				view._harbor();await settle()
				var before: Dictionary=view.harbor.archive().duplicate(true)
				check("UX02-one-orange-cta-at-%d-stars"%stars,primary_count(view.modal)==1 and view.modal.controls.play.caption==view.s("r4_build" if stars>=2 else "r4_depart"))
				check("UX02-tabs-and-build-cards-retain-positions-%d"%stars,not view.modal.controls.has("chapter0") and view.modal.controls.has("construction") and view.harbor.archive()==before)
				capture("UX02-home-%d-stars"%stars)
				await click_control(view.modal.controls.construction)
				check("UX02-one-orange-cta-after-site-selection-%d"%stars,primary_count(view.modal)==1)
			view._harbor();view._construction();await settle();await click_control(view.modal.controls.rules)
			check("UX05-rule-details-open-with-readable-font",view.screen_mode=="home_rules" and view.modal.find_children("*","Label",true,false)[1].get_theme_font_size("font_size")>=24)
			capture("UX05-home-rule-details")
			view.daily.restore({});view._harbor();view._daily_calendar();await settle()
			check("UX03-one-orange-claim-before-claiming",primary_count(view.modal)==1 and view.modal.controls.action.primary and view.modal.controls.action.caption==view.s("daily_claim"))
			check("UX03-real-days-only-no-blank-sixth-row",view.modal.calendar_cells.size()==7 and view.modal.calendar_rows==1)
			var aligned: bool=view.modal.milestone_rects.size()==4
			for rect in view.modal.milestone_rects:aligned=aligned and is_equal_approx(rect.position.y,view.modal.milestone_rects[0].position.y) and rect.size==view.modal.milestone_rects[0].size
			check("UX03-four-equal-milestone-cards",aligned and view.modal.controls.close.get_rect().end.y<=view.modal.tall-24)
			var local_text: bool=true
			for label in view.modal.find_children("*","Label",true,false):local_text=local_text and not "UTC" in label.text
			check("UX03-local-reset-label-no-UTC-jargon",local_text)
			view.modal.timezone_bias_minutes=480;var east: String=view.modal.reset_clock()
			view.modal.timezone_bias_minutes=-300;var west: String=view.modal.reset_clock()
			view.modal.timezone_bias_minutes=345;var quarter: String=view.modal.reset_clock()
			check("UX03-timezone-display-does-not-change-UTC-ledger",east=="08:00" and west=="19:00" and quarter=="05:45" and view.daily.key_for(view.clock_override)=="2026-11-29")
			capture("UX03-calendar-before")
			await click_control(view.modal.controls.action)
			check("UX03-one-orange-daily-game-after-claiming",primary_count(view.modal)==1 and view.modal.controls.action.primary and view.modal.controls.action.caption==view.s("r4_daily_play") and view.daily.shells==1)
			capture("UX03-calendar-after")
			view._shop();await settle()
			check("UX04-free-back-preview-fills-gap-under-products",not view.modal.controls.has("looks"))
			check("UX04-restore-is-auxiliary-link-in-safe-panel",view.modal.controls.restore.shape=="link" and not view.modal.controls.restore.primary and inside(view.modal.controls.restore,view.modal))
			check("UX04-price-button-keeps-room-for-local-prices",not view.modal.controls.has("purchase") and view.modal.products.filter(func(p):return p.role=="tip").size()==3)
			capture("UX04-shop")
			view.profile.best={"0":120,"2":150};view.harbor.claimed=[0,2];view.harbor.built=1
			view._harbor();await settle();view._share()
			for i in 240:
				await process_frame
				if view.screen_mode=="share":break
			await settle(8)
			var summary: Label=view.modal.find_child("ShareSummary",true,false)
			check("UX05-share-key-numbers-repeated-at-normal-size",summary!=null and summary.get_theme_font_size("font_size")>=28 and "2" in summary.text and "1" in summary.text and inside(summary,summary.get_parent()))
			capture("UX05-share-home");view._return_share()
			if language!="fr":
				view._begin(0);await settle();capture("AF15-board")
				var solutions: Array=JSON.parse_string(FileAccess.get_file_as_string("res://qa/fixtures/journey-solutions.json"))
				for action in solutions[0].actions:
					if int(action)<0:view._draw_card()
					else:view._pick(int(action))
					await settle(7)
				await settle(100)
				if view.screen_mode!="ending":view._ending()
				await settle();capture("AF15-result")
				view._harbor();await settle();capture("AF15-growth")
	prefix="all-locales-"
	for option in Locale.choices():
		view.profile.language=option.id;view._apply_locale();view._settings();await settle()
		var fit: bool=true
		for id in ["ReviewButton","SupportButton","ShareButton"]:
			var button: Button=view.modal.find_child(id,true,false)
			fit=fit and view.font.get_string_size(button.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x<=button.size.x-12
		check(option.id+"-review-support-font-26-fits",fit)
	view.queue_free();await settle()
	if FileAccess.file_exists(save_path):DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	var report: Dictionary={"base":"06d21c7","count":checks.size(),"failures":failures,"checks":checks,"screenshots":shots,"external_urls":"intercepted at app dispatch seam; no real store/support navigation from automated tests","save":"isolated","renderer":"Godot 4.4.1 OpenGL; desktop windows at exact requested sizes; not physical phones","physical_ios":"not_run"}
	FileAccess.open("res://qa/results/codex-r3-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	FileAccess.open(directory+"receipt.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures,"screenshots":shots.size()}))
	quit(1 if failures else 0)
