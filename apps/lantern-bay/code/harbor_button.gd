extends Button

const PORCELAIN = preload("res://code/porcelain.gdshader")
const FocusCue = preload("res://code/input_focus.gd")
var primary: bool=false
var selected: bool=false
var face_font: Font
var caption: String=""
var subtitle: String=""
var symbol: String=""
var shape: String="plate"
var surface: ColorRect

func _ready() -> void:
	add_to_group("input_focus_cues")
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
	surface.visible=shape not in ["link","nav","row"]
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
		"close":
			line([c+Vector2(-12,-12),c+Vector2(12,12)],color,4)
			line([c+Vector2(12,-12),c+Vector2(-12,12)],color,4)
		"home":
			line([c+Vector2(-24,0),c+Vector2(0,-22),c+Vector2(24,0)],color,4)
			line([c+Vector2(-17,-3),c+Vector2(-17,22),c+Vector2(17,22),c+Vector2(17,-3)],color,4)
		"route":
			line([c+Vector2(-23,-20),c+Vector2(-7,-14),c+Vector2(9,-22),c+Vector2(24,-16),c+Vector2(24,22),c+Vector2(9,16),c+Vector2(-7,24),c+Vector2(-23,18),c+Vector2(-23,-20)],color,3)
			line([c+Vector2(-7,-14),c+Vector2(-7,24)],color,2)
			line([c+Vector2(9,-22),c+Vector2(9,16)],color,2)
		"calendar":
			draw_rect(Rect2(c-Vector2(23,20),Vector2(46,43)),color,false,3)
			line([c+Vector2(-23,-8),c+Vector2(23,-8)],color,3)
			for x in [-10,10]:line([c+Vector2(x,-25),c+Vector2(x,-15)],color,4)
			line([c+Vector2(-10,7),c+Vector2(-2,15),c+Vector2(13,0)],color,3)
		"build":
			line([c+Vector2(-20,23),c+Vector2(18,-18)],color,7)
			line([c+Vector2(-2,-24),c+Vector2(24,0)],color,10)
		"cards":
			draw_rect(Rect2(c-Vector2(25,22),Vector2(34,44)),color,false,3)
			draw_rect(Rect2(c-Vector2(7,15),Vector2(34,44)),color,false,3)
		"shop":
			draw_rect(Rect2(c-Vector2(23,10),Vector2(46,34)),color,false,3)
			draw_arc(c+Vector2(0,-9),13,PI,TAU,24,color,3,true)
		"share":
			line([c+Vector2(0,10),c+Vector2(0,-24),c+Vector2(-10,-14)],color,3)
			line([c+Vector2(0,-24),c+Vector2(10,-14)],color,3)
			line([c+Vector2(-21,-3),c+Vector2(-21,22),c+Vector2(21,22),c+Vector2(21,-3)],color,3)
		"info":
			draw_arc(c,20,0,TAU,48,color,3,true)
			draw_circle(c+Vector2(0,-10),2.5,color)
			line([c+Vector2(0,-1),c+Vector2(0,12)],color,3)
		"forward":line([c+Vector2(-8,-15),c+Vector2(7,0),c+Vector2(-8,15)],color,5)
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
	if FocusCue.visible_for(self):
		var ring:=StyleBoxFlat.new()
		ring.bg_color=Color.TRANSPARENT
		ring.border_color=Color("ee8d63")
		ring.set_border_width_all(3)
		ring.set_corner_radius_all(int(size.y/2) if shape=="circle" else 14)
		draw_style_box(ring,Rect2(Vector2.ONE,size-Vector2.ONE*2))
	if face_font==null: return
	var offset: float=2.5 if is_pressed() else 0
	var color:=Color("fff9df") if primary or selected else Color("1d5260")
	if shape=="nav":color=Color("1d5260")
	if disabled: color.a=.45
	if shape=="row":
		var value: String=caption.trim_suffix(" ›")
		draw_string(face_font,Vector2(6,(size.y+face_font.get_ascent(26)-face_font.get_descent(26))/2),value,HORIZONTAL_ALIGNMENT_LEFT,-1,26,color)
		line([Vector2(size.x-20,size.y/2-8),Vector2(size.x-12,size.y/2),Vector2(size.x-20,size.y/2+8)],color,2)
		draw_line(Vector2(4,size.y-1),Vector2(size.x-4,size.y-1),Color("b9c8b466"),1,true)
		return
	if shape in ["tile","nav"]:
		_draw_icon(Vector2(size.x/2,36+offset),color)
		var pixels: int=22
		var width: float=face_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
		draw_string(face_font,Vector2((size.x-width)/2,96+offset),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,color)
		if get_meta("badge",false):draw_circle(Vector2(size.x-16,12),8,Color("ee6446"))
		if selected:draw_circle(Vector2(size.x/2,109),3,Color("ee6446"))
		return
	if not subtitle.is_empty():
		for entry in [[caption,38,54],[subtitle,26,94]]:
			var width: float=face_font.get_string_size(entry[0],HORIZONTAL_ALIGNMENT_LEFT,-1,entry[1]).x
			draw_string(face_font,Vector2((size.x-width)/2,entry[2]+offset),entry[0],HORIZONTAL_ALIGNMENT_LEFT,-1,entry[1],color)
		return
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
