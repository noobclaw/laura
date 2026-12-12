extends Control
signal ui_clicked
signal home_requested
signal chapter_requested(index: int)
signal stage_requested(index: int)
signal daily_requested
signal classic_requested
const ButtonSkin=preload("res://code/harbor_button.gd")
var face: Font
var words: Dictionary
var best: Dictionary
var route: Array
var chapter: int=0
var current_stage: int=0
var tall: float=1280
var motion: bool=true
var controls: Dictionary={}
var stops: Array=[]
var boat: TextureRect
var boat_rest:=Vector2.ZERO
var elapsed: float=0
func s(key: String) -> String:return str(words.get(key,key))
func y(value: float) -> float:return value+maxf(0,tall-1280) if value>=1000 else value
func _ready() -> void:
	size=Vector2(720,tall)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var sea:=TextureRect.new()
	sea.texture=load("res://assets/navigation/voyage-sea.png")
	sea.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	sea.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sea.size=size
	sea.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(sea)
	var trail:=Control.new()
	trail.mouse_filter=Control.MOUSE_FILTER_IGNORE
	trail.draw.connect(func():
		var curve:=Curve2D.new()
		for i in stops.size():
			var before: Vector2=stops[maxi(i-1,0)]
			var after: Vector2=stops[mini(i+1,stops.size()-1)]
			var tangent: Vector2=(after-before)*.18
			curve.add_point(stops[i],-tangent,tangent)
		var points:=curve.get_baked_points()
		trail.draw_polyline(points,Color(.12,.42,.44,.20),9,true)
		for i in range(0,int(curve.get_baked_length()),19):trail.draw_circle(curve.sample_baked(i),3.0,Color("fff0c9")))
	add_child(trail)
	button("home","",Rect2(24,24,84,84),func():home_requested.emit(),false,"back")
	label(s("journey"),Rect2(124,30,478,52),36)
	var chapter_name:=label("%s · %s"%[s("chapter_tab")%(chapter+1),s("chapter"+str(chapter))],Rect2(180,138,360,60),26)
	chapter_name.name="ChapterSwitcherTitle"
	chapter_name.autowrap_mode=TextServer.AUTOWRAP_OFF
	var pixels: int=26
	while pixels>18 and face.get_string_size(chapter_name.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x>360:pixels-=1
	chapter_name.add_theme_font_size_override("font_size",pixels)
	if chapter>0:button("previous","",Rect2(96,132,72,72),func():chapter_requested.emit(chapter-1),false,"back")
	if chapter<3:button("next_chapter","",Rect2(552,132,72,72),func():chapter_requested.emit(chapter+1),false,"forward")
	var positions: Array=[Vector2(210,968),Vector2(424,925),Vector2(510,816),Vector2(319,732),Vector2(170,635),Vector2(318,544),Vector2(510,464),Vector2(426,365),Vector2(220,405),Vector2(230,290)]
	var ship_index: int=0
	var next_stage: int=int(route[chapter*10])
	for target in route.slice(chapter*10,chapter*10+10):
		if not best.has(str(target)):next_stage=int(target);break
	for i in 10:
		var target: int=int(route[chapter*10+i])
		var center: Vector2=positions[i]
		center.y+=(tall-1280)*(center.y-240)/800
		stops.append(center)
		var done: bool=best.has(str(target))
		var item: Button=button("stop"+str(i),str(chapter*10+i+1),Rect2(center-Vector2(44,44),Vector2(88,88)),func():stage_requested.emit(target),false)
		item.set_meta("stage_id",target)
		item.selected=target==next_stage;item._update_skin()
		if done:item.caption="✓"
		elif target!=next_stage:item.modulate=Color(.65,.73,.72,.7)
		if target==next_stage:ship_index=i
	boat=TextureRect.new()
	boat.texture=load("res://assets/navigation/voyage-boat.png")
	boat.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	boat.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	boat.size=Vector2(116,116)
	boat_rest=Vector2(clampf(stops[ship_index].x+48,24,580),stops[ship_index].y-96)
	boat.position=boat_rest
	boat.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(boat)
	var complete: bool=range(chapter*10,chapter*10+10).all(func(i):return best.has(str(route[i])))
	button("depart",s("classic") if complete else s("play_stop")%(chapter*10+ship_index+1),Rect2(84,tall-164,552,112),func():
		if complete:classic_requested.emit()
		else:stage_requested.emit(next_stage),true).grab_focus()

func button(id: String, text: String, rect: Rect2, action: Callable, primary: bool=false, symbol: String="") -> Button:
	var item:=ButtonSkin.new()
	item.position=rect.position
	item.size=rect.size
	item.text=text
	item.caption=text
	item.face_font=face
	item.primary=primary
	item.symbol=symbol
	item.shape="circle" if not symbol.is_empty() else "pill"
	item.add_theme_font_override("font",face)
	item.add_theme_font_size_override("font_size",26)
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:item.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:item.add_theme_color_override(state,Color.TRANSPARENT)
	item.pressed.connect(func():ui_clicked.emit();action.call())
	add_child(item)
	controls[id]=item
	return item
func label(text: String, rect: Rect2, pixels: int) -> Label:
	var item:=Label.new()
	item.text=text
	item.position=rect.position
	item.size=rect.size
	item.set_meta("intended_area",rect)
	item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	item.add_theme_font_override("font",face)
	while pixels>18 and face.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,pixels).y>rect.size.y:pixels-=1
	item.add_theme_font_size_override("font_size",pixels)
	item.add_theme_color_override("font_color",Color("1d5260"))
	item.add_theme_color_override("font_outline_color",Color("fff1d3"))
	item.add_theme_constant_override("outline_size",2)
	add_child(item)
	return item
func _process(dt: float) -> void:
	if motion and is_instance_valid(boat):
		elapsed+=dt
		boat.position=boat_rest+Vector2(0,sin(elapsed*1.5)*2)
