extends Control
var amount: int=0
var face: Font
func _ready() -> void:mouse_filter=Control.MOUSE_FILTER_IGNORE
func _draw() -> void:
	var c:=Vector2(25,size.y/2+5)
	var outline:=PackedVector2Array([c+Vector2(-8,14)])
	for i in 33:
		var a: float=PI+i*PI/32
		outline.append(c+Vector2(cos(a)*23,sin(a)*26))
	outline.append(c+Vector2(8,14))
	draw_colored_polygon(outline,Color("edbd77"))
	for i in 7:
		var a: float=PI+.16+i*(PI-.32)/6
		draw_line(c+Vector2(0,12),c+Vector2(cos(a)*20,sin(a)*23),Color("fff0cd"),2,true)
	if face!=null:draw_string(face,Vector2(56,size.y/2+10),str(amount),HORIZONTAL_ALIGNMENT_LEFT,-1,28,Color("1d5260"))
