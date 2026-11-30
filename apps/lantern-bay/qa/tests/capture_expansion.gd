extends SceneTree
var view: Control
var directory: String="res://qa/results/expansion/"
var path: String="user://isolated-expansion-capture.json"
var assertions: Array=[]

func _initialize() -> void: call_deferred("run_capture")
func settle(frames: int=6) -> void:
	for i in frames: await process_frame
func shot(name: String) -> void:
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png(directory+name+".png")
func click(point: Vector2) -> void:
	var e:=InputEventMouseButton.new()
	e.position=view.painted.position+point*view.painted.scale
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	root.push_input(e,true)
	await settle(2)
	e=e.duplicate()
	e.pressed=false
	root.push_input(e,true)
	await settle(2)
func check(name: String, value: bool) -> void:
	assertions.append({"name":name,"status":"passed" if value else "failed"})

func run_capture() -> void:
	if FileAccess.file_exists(path):DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	view=load("res://main.tscn").instantiate()
	view.auto_home=false
	view.save_path=path
	view.profile.lesson_seen=true
	view.profile.music=false
	view.profile.sound=false
	view.profile.motion=false
	root.size=Vector2i(390,844)
	root.add_child(view)
	await settle()
	for language in ["zh","zh_TW","en","ja","ko","de","fr","es","it","pt_BR"]:
		view.profile.language=language
		view._apply_locale()
		view._build_hud()
		view._daily_calendar()
		await settle()
		var fits: bool=true
		for node in view.modal.get_children():
			if node is Label: fits=fits and node.position.x>=0 and node.get_rect().end.x<=720 and node.get_rect().end.y<=view.view_height and node.get_minimum_size().y<=node.size.y+1
			if node is Label and node.get_minimum_size().y>node.size.y+1: print("OVERFLOW ",language," ",node.text," ",node.get_minimum_size()," ",node.size)
		check("calendar-"+language+"-labels-in-view",fits)
		shot("phone-calendar-"+language)
		view._return_calendar_origin()
	view.profile.language="zh"
	view._apply_locale()
	view._build_hud()
	view._harbor()
	await settle()
	await click(view.modal.controls.daily.get_rect().get_center())
	check("actual-pointer-opens-calendar",view.screen_mode=="calendar")
	if view.screen_mode=="calendar":
		await click(view.modal.controls.action.get_rect().get_center())
		check("actual-pointer-claims-one-shell",view.daily.shells==1 and view.modal.controls.action.caption==view.s("r4_daily_play"))
		await click(view.modal.controls.close.get_rect().get_center())
		check("actual-pointer-closes-calendar",view.screen_mode=="harbor")
	view._harbor_resume()
	view.profile.motion=true
	view._begin(0)
	await settle()
	var routes: Array=JSON.parse_string(FileAccess.get_file_as_string("res://qa/fixtures/journey-solutions.json"))
	for action in routes[0].actions:
		if int(action)<0: await click(view._draw_rect().get_center())
		else: await click(view.tile_rects[int(action)].get_center())
		await create_timer(.26).timeout
		if view.logic.run==3:shot("combo-3")
		elif view.logic.run==5:shot("combo-5")
		elif view.logic.run==8:shot("combo-8")
	check("actual-pointer-fixed-route-clears",view.logic.outcome==1 and view.logic.bank==int(routes[0].reference_route_score))
	shot("victory-celebration")
	await create_timer(1.8).timeout
	await settle()
	check("victory-finishes-and-input-restores",not view.celebration.active and is_instance_valid(view.modal))
	shot("victory-panel")
	view._close()
	for language in ["zh","en","de"]:
		var exporter=preload("res://code/share_card.gd").new()
		exporter.face=preload("res://code/bay_locale.gd").face(language)
		exporter.words=view.words[language]
		exporter.stats={"stage":1,"score":view.logic.bank,"longest":view.longest,"seconds":42,"draws":8}
		exporter.output_path=directory+"share-card-"+language+".png"
		root.add_child(exporter)
		exporter.export_card()
		await exporter.completed
		var card:=Image.load_from_file(exporter.output_path)
		check("share-"+language+"-1080x1350",card.get_size()==Vector2i(1080,1350))
		exporter.queue_free()
	root.size=Vector2i(960,540)
	await settle(12)
	view._harbor()
	await settle()
	shot("wide-harbor")
	view.queue_free()
	await settle()
	if FileAccess.file_exists(path):DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var report={"checks":assertions,"source":"Godot Window.push_input pointer dispatch with viewport coordinates; no direct gameplay method calls in clear replay","physical_device":"not_run"}
	var file:=FileAccess.open(directory+"pointer-render-report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify(report))
	quit(1 if assertions.any(func(item):return item.status=="failed") else 0)
