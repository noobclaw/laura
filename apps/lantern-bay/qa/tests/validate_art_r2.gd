extends SceneTree
const View=preload("res://code/bay_view.gd")
const Locale=preload("res://code/bay_locale.gd")
var checks: Array=[]
var directory: String="res://qa/results/art-r2/"
var save: String="user://isolated-art-r2.json"
var view: Control
func _initialize() -> void:call_deferred("run_checks")
func settle(frames: int=5) -> void:
	for i in frames: await process_frame
func check(name: String, ok: bool) -> void:
	checks.append({"name":name,"status":"passed" if ok else "failed"})
	if not ok:print("FAIL ",name)
func shot(name: String) -> void:
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png(directory+name+".png")
func clear_text() -> bool:
	var label: Label=view.celebration.praise_label
	var rect: Rect2=label.get_global_rect()
	for hud in [view.score_label,view.chain_label,view.bank_label,view.goal_label,view.status_label,view.notice_label,view.tip_label,view.title_label,view.stage_label]:
		if hud.is_visible_in_tree() and rect.intersects(hud.get_global_rect()):
			print("INTERSECT ",label.text," ",rect," HUD ",hud.text," ",hud.get_global_rect())
			return false
	var ok: bool=rect.position.x>=0 and rect.end.x<=view.size.x and label.get_minimum_size().x<=label.size.x and label.get_minimum_size().y<=label.size.y
	if not ok:print("PRAISE FIT ",rect," root ",root.size," view ",view.size," label ",label.size," min ",label.get_minimum_size())
	return ok
func run_checks() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	if FileAccess.file_exists(save):DirAccess.remove_absolute(ProjectSettings.globalize_path(save))
	root.size=Vector2i(390,844)
	view=load("res://main.tscn").instantiate()
	view.auto_home=false
	view.save_path=save
	view.profile.lesson_seen=true
	view.profile.sound=false
	view.profile.music=false
	root.add_child(view)
	await settle()
	for option in Locale.choices():
		view.profile.language=option.id
		view._apply_locale()
		view._build_hud()
		view.celebration.face=view.font
		view.celebration.praise_area=Rect2(32,view._y(162),656,66)
		view.celebration.size=Vector2(720,view.view_height)
		var safe: bool=true
		for count in [3,5,8,11]:
			view.celebration.combo(count,view.s("combo_praise"+str(1 if count<5 else (2 if count<8 else (3 if count<11 else 4)))))
			await settle(1)
			safe=safe and clear_text()
		view.celebration.win(view.s("victory_praise"),true)
		await settle(1)
		safe=safe and clear_text()
		view.celebration.active=false
		view.celebration.mouse_filter=Control.MOUSE_FILTER_IGNORE
		check("praise-five-tiers-clear-of-all-hud-"+option.id,safe)
	view.profile.language="zh"
	view._apply_locale()
	view._build_hud()
	view.celebration.particles.clear()
	view.celebration.rings.clear()
	view.celebration.landing(view._base_rect().get_center(),view._base_rect().size.x)
	check("landing-ring-diameter-at-least-60-percent",view.celebration.rings[0].radius*2>=view._base_rect().size.x*.6)
	for p in view.celebration.particles:p.life=p.total-.3
	check("ten-stars-opaque-through-300ms",view.celebration.particles.size()>=6 and view.celebration.particles.all(func(p):return view.celebration.particle_alpha(p)>=.7))
	view._begin(0)
	var routes: Array=JSON.parse_string(FileAccess.get_file_as_string("res://qa/fixtures/journey-solutions.json"))
	for action in routes[0].actions:
		if int(action)<0:view._draw_card()
		else:view._pick(int(action))
		await create_timer(.36).timeout
		if view.logic.run in [3,5,8] and view.logic.outcome==0:shot("combo-"+str(view.logic.run))
	check("last-card-arrives-before-celebration",view.logic.outcome==1 and not view.celebration.active and view.tabletop.finale_age>=0)
	shot("last-card-hold")
	await create_timer(.14).timeout
	check("last-card-local-slow-phase",not view.celebration.active and view.tabletop.finale_age>=.1 and view.tabletop.base.scale.x>1.0)
	shot("last-card-slow")
	await create_timer(.35).timeout
	check("last-card-settle-starts-celebration",view.celebration.active)
	shot("victory")
	check("presentation-preserves-route-score",view.logic.bank==int(routes[0].reference_route_score))
	await create_timer(1.6).timeout
	view._close()
	for language in ["zh","en","de"]:
		var exporter=preload("res://code/share_card.gd").new()
		exporter.face=Locale.face(language)
		exporter.words=view.words[language]
		exporter.stats={"stage":1,"score":212,"longest":11,"seconds":42,"draws":8}
		exporter.output_path=directory+"share-"+language+".png"
		root.add_child(exporter)
		exporter.export_card()
		await exporter.completed
		var image:=Image.load_from_file(exporter.output_path)
		check("share-"+language+"-1080x1350",image.get_size()==Vector2i(1080,1350))
		var fit: bool=true
		var large_score: bool=false
		for label in exporter.viewport.find_children("*","Label",true,false):
			fit=fit and label.get_minimum_size().y<=label.size.y and label.get_rect().end.x<=1080
			if label.text=="212":large_score=label.get_theme_font_size("font_size")>=120
		check("share-"+language+"-large-score-and-readable-blocks",fit and large_score)
		exporter.queue_free()
	view.celebration.motion=false
	view.celebration.win("Test",false)
	await settle()
	view._harbor()
	view._celebrate_win()
	check("reduced-motion-and-navigation-skip-finale",not view.celebration.active)
	await settle()
	shot("harbor")
	view.queue_free()
	await settle()
	if FileAccess.file_exists(save):DirAccess.remove_absolute(ProjectSettings.globalize_path(save))
	var failures: int=checks.filter(func(c):return c.status=="failed").size()
	var report={"count":checks.size(),"failures":failures,"checks":checks,"physical_phone":"not_run","scope":"390x844 rendered HUD intersections, landing visibility, last-card timing and localized share cards"}
	var output:=FileAccess.open("res://qa/results/art-r2-report.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures}))
	quit(1 if failures else 0)
