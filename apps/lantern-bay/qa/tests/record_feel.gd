extends SceneTree
var view: Control
var path: String="user://isolated-feel-recording.json"
func _initialize() -> void:call_deferred("record")
func hold(seconds: float) -> void:
	for i in int(ceil(seconds*30)): await process_frame

func record() -> void:
	if FileAccess.file_exists(path):DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	view=load("res://main.tscn").instantiate()
	view.auto_home=false
	view.save_path=path
	view.profile.lesson_seen=true
	view.profile.language="zh"
	view.profile.music=true
	view.profile.sound=true
	view.profile.motion=true
	view.profile.haptics=false
	root.add_child(view)
	for i in 8:await process_frame
	view._begin(0)
	var routes: Array=JSON.parse_string(FileAccess.get_file_as_string("res://qa/fixtures/journey-solutions.json"))
	await hold(1.0)
	for action in routes[0].actions:
		var point: Vector2=view._draw_rect().get_center() if int(action)<0 else view.tile_rects[int(action)].get_center()
		var event:=InputEventMouseButton.new()
		event.position=view.painted.position+point*view.painted.scale
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=true
		root.push_input(event,true)
		await process_frame
		event=event.duplicate()
		event.pressed=false
		root.push_input(event,true)
		await hold(.28)
	await hold(3.0)
	var ok: bool=view.logic.outcome==1 and view.logic.bank==int(routes[0].reference_route_score)
	print("REPLAY_WITH_AUDIO_VERIFIED ",ok)
	view.queue_free()
	for i in 3:await process_frame
	if FileAccess.file_exists(path):DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit(0 if ok else 1)
