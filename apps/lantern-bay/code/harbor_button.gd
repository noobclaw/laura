extends Button

const PORCELAIN = preload("res://code/porcelain.gdshader")
var primary: bool=false
var selected: bool=false
var face_font: Font
var caption: String=""
var symbol: String=""
var shape: String="plate"
var surface: ColorRect

func _ready() -> void:
	surface=ColorRect.new()
	surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	surface.show_behind_parent=true
	var finish:=ShaderMaterial.new()
	finish.shader=PORCELAIN
	surface.material=finish
	add_child(surface)
	for event in [mouse_entered,mouse_exited,button_down,button_up,focus_entered,focus_exited]: event.connect(_update_skin)
	resized.connect(_update_skin)
	_update_skin()

func _update_skin() -> void:
	if not is_instance_valid(surface): return
	surface.visible=shape!="link"
	surface.size=Vector2(size.x,size.x) if shape=="circle" else size
	var finish: ShaderMaterial=surface.material
	finish.set_shader_parameter("extent",surface.size)
	finish.set_shader_parameter("radius",surface.size.y*.5 if shape in ["circle","pill"] else 18.0)
	finish.set_shader_parameter("clay",Color("f6805b") if primary else (Color("376c70") if selected else Color("f9edcf")))
	finish.set_shader_parameter("pressed",1.0 if is_pressed() else 0.0)
	finish.set_shader_parameter("hover",1.0 if is_hovered() else 0.0)
	finish.set_shader_parameter("opacity",.48 if disabled else 1.0)
	queue_redraw()

func line(points: Array, color: Color, width: float=4) -> void:
	draw_polyline(PackedVector2Array(points),color,width,true)
	for point in [points.front(),points.back()]: draw_circle(point,width/2,color)

func _draw_icon(c: Vector2, color: Color) -> void:
	match symbol:
		"info":
			draw_arc(c,20,0,TAU,48,color,3,true)
			draw_circle(c+Vector2(0,-10),2.5,color)
			line([c+Vector2(0,-1),c+Vector2(0,12)],color,3)
		"back": line([c+Vector2(8,-15),c+Vector2(-7,0),c+Vector2(8,15)],color,5)
		"gear":
			var outline:=PackedVector2Array()
			for i in 48:
				var r: float=21 if i%6 in [1,2,3,4] else 17
				outline.append(c+Vector2.from_angle(i*TAU/48)*r)
			draw_colored_polygon(outline,color)
			outline.append(outline[0])
			draw_polyline(outline,color,1.2,true)
			draw_circle(c,9,Color("f9edcf"))
		"undo":
			var curve: Array=[]
			for i in 33: curve.append(c+Vector2(-23,-6).bezier_interpolate(Vector2(31,-14),Vector2(29,26),Vector2(1,22),i/32.0))
			line(curve,color,4)
			line([c+Vector2(-10,-19),c+Vector2(-23,-6),c+Vector2(-10,7)],color,4)
		"retry":
			draw_arc(c,19,PI*.12,PI*.92,30,color,4,true)
			draw_arc(c,19,PI*1.12,PI*1.92,30,color,4,true)
			line([c+Vector2(20,-17),c+Vector2(20,-4),c+Vector2(7,-4)],color,4)
			line([c+Vector2(-20,17),c+Vector2(-20,4),c+Vector2(-7,4)],color,4)
		"hint":
			draw_arc(c+Vector2(0,-5),12,0,TAU,40,color,3,true)
			line([c+Vector2(-8,5),c+Vector2(-6,15),c+Vector2(6,15),c+Vector2(8,5)],color,3)
			line([c+Vector2(-5,21),c+Vector2(5,21)],color,3)
			for angle in [-PI,-PI*.75,-PI*.5,-PI*.25,0.0]:
				line([c+Vector2(0,-5)+Vector2.from_angle(angle)*20,c+Vector2(0,-5)+Vector2.from_angle(angle)*25],color,3)

func _draw() -> void:
	if face_font==null: return
	var offset: float=2.5 if is_pressed() else 0
	var color:=Color("fff9df") if primary or selected else Color("1d5260")
	if disabled: color.a=.45
	if not symbol.is_empty(): _draw_icon(Vector2(size.x/2,size.x/2-2+offset),color)
	if not caption.is_empty():
		var pixels: int=get_theme_font_size("font_size")
		while pixels>18 and face_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x>size.x-12: pixels-=1
		var width: float=face_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
		var baseline: float=size.x+27 if shape=="circle" else (size.y+face_font.get_ascent(pixels)-face_font.get_descent(pixels))/2-2+offset
		if width>size.x-12 and size.y>=82 and shape!="circle":
			var block: Vector2=face_font.get_multiline_string_size(caption,HORIZONTAL_ALIGNMENT_CENTER,size.x-20,pixels)
			draw_multiline_string(face_font,Vector2(10,(size.y-block.y)/2+face_font.get_ascent(pixels)+offset),caption,HORIZONTAL_ALIGNMENT_CENTER,size.x-20,pixels,-1,color)
		else:draw_string(face_font,Vector2((size.x-width)/2,baseline),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,color)
		if shape=="link": draw_line(Vector2((size.x-width)/2,baseline+5),Vector2((size.x+width)/2,baseline+5),Color(color,.5),1.2,true)
	if has_focus() and shape!="link":
		if shape=="circle": draw_arc(Vector2(size.x/2,size.x/2),size.x/2-1,0,TAU,64,Color("4b8c9477"),1.5,true)
