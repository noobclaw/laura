extends Control

var motion: bool = true
var harbor: bool = false
var clock: float = 0
var boat: Texture2D = preload("res://assets/expansion/tip_sailboat.png")

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	if motion:
		clock+=dt
		queue_redraw()

func _draw() -> void:
	if harbor:
		for cloud in [Vector2(78,280),Vector2(628,355)]:
			var drift: float=sin(clock*.08+cloud.x)*5
			for i in 4:
				draw_circle(cloud+Vector2((i-1.5)*24+drift,-sin(i*PI/3)*12),22,Color(1,.98,.88,.18))
	else:
		var y: float=size.y*.60
		var bob: float=sin(clock*.7)*2
		draw_texture_rect(boat,Rect2(626,y-32+bob,74,74),false,Color(1,1,1,.62))
		for side in [38.0,674.0]:
			for j in 3:
				var line:=PackedVector2Array()
				for i in 17:
					line.append(Vector2(side-20+i*2.5,size.y*(.66+j*.055)+sin(i*.27+clock*.3+j)*2))
				draw_polyline(line,Color(1,.98,.83,.20),1.8,true)
