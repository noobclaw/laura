extends Control

signal finished
var particles: Array = []
var rings: Array = []
var age: float = 0
var duration: float = 0
var active: bool = false
var motion: bool = true
var reduced_flash: bool = false
var praise: String = ""
var face: Font
var praise_age: float = 10
var tier: int = 0
var target := Vector2.ZERO
var praise_label: Label
var praise_area := Rect2(32,162,656,66)
var landing_width: float = 132

func _sync_praise() -> void:
	if not is_instance_valid(praise_label):
		praise_label = Label.new()
		praise_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		praise_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		praise_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(praise_label)
	praise_label.position = praise_area.position
	praise_label.size = praise_area.size
	praise_label.text = praise
	praise_label.add_theme_font_override("font",face)
	var pixels: int = 30+tier*5
	while pixels>28 and face.get_string_size(praise,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x>praise_area.size.x-16: pixels-=1
	praise_label.add_theme_font_size_override("font_size",pixels)
	praise_label.add_theme_color_override("font_color",Color("1d5260"))
	praise_label.add_theme_color_override("font_outline_color",Color("fff1cf"))
	praise_label.add_theme_constant_override("outline_size",4)
	praise_label.show()

func landing(center: Vector2, width: float) -> void:
	landing_width = width
	burst(center,10)
	if not rings.is_empty(): rings.back().radius = width*.34

func particle_alpha(p: Dictionary) -> float:
	var lived: float = p.total-p.life
	return 1.0 if lived<=.3 else clampf(p.life/(p.total-.3),0,1)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func burst(center: Vector2, count: int, strength: float = 1.0) -> void:
	if not motion: return
	for i in count:
		var angle: float = TAU * i / count + .31
		particles.append({"p":center,"v":Vector2.from_angle(angle)*(65+(i%5)*28)*strength,"life":1.1,"total":1.1,"r":5.0+i%4,"spin":angle})
	rings.append({"p":center,"age":0.0,"radius":24.0})

func combo(value: int, caption: String) -> void:
	if value not in [3,5,8] and value < 11: return
	tier = 1 if value<5 else (2 if value<8 else (3 if value<11 else 4))
	praise = caption
	praise_age = 0
	_sync_praise()
	burst(praise_area.get_center(), 6+tier*4, 1+tier*.1)

func win(caption: String, star: bool) -> void:
	active = true
	age = 0
	duration = 1.5 if motion else 0.0
	praise = caption
	praise_age = 0
	tier = 4
	_sync_praise()
	target = Vector2(610,160) if star else Vector2(size.x/2,size.y*.26)
	burst(Vector2(size.x/2,size.y*.43),32,1.7)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not motion: call_deferred("skip")

func skip() -> void:
	if not active: return
	active = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	finished.emit()
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		skip()
		accept_event()

func _process(dt: float) -> void:
	age += dt
	praise_age += dt
	if is_instance_valid(praise_label):
		praise_label.visible = praise_age<1.1
		praise_label.modulate.a = clampf((1.1-praise_age)*4,0,1)
	for p in particles:
		p.life -= dt
		p.p += p.v*dt
		p.v.y += 115*dt
	for ring in rings: ring.age += dt
	particles = particles.filter(func(p): return p.life>0)
	rings = rings.filter(func(p): return p.age<.45)
	if active and age>=duration: skip()
	if not particles.is_empty() or not rings.is_empty() or praise_age<1.2 or active: queue_redraw()
	elif not get_meta("clean",false): queue_redraw();set_meta("clean",true)
	if not particles.is_empty() or active or praise_age<1.2: set_meta("clean",false)

func _draw() -> void:
	if active and not reduced_flash and motion and age<.25:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,.84,.53,.22*(1-age/.25)))
	for p in particles:
		var outline := PackedVector2Array()
		for j in 10: outline.append(p.p+Vector2.from_angle(j*PI/5+p.spin)*p.r*(1.0 if j%2==0 else .42))
		draw_colored_polygon(outline,Color(.98,.54,.18,particle_alpha(p)))
		outline.append(outline[0])
		draw_polyline(outline,Color(1,.94,.68,particle_alpha(p)),1.5,true)
	for ring in rings:
		draw_arc(ring.p,ring.radius+ring.age*70,0,TAU,64,Color(1,.94,.68,(1-ring.age/.45)*.95),4,true)
	if tier>=3 and praise_age<.85 and motion and not reduced_flash:
		var color:=Color(1,.79,.42,(.85-praise_age)*.16)
		draw_rect(Rect2(0,0,10,size.y),color)
		draw_rect(Rect2(size.x-10,0,10,size.y),color)
	if active and target.x>size.x*.7:
		var t: float = clampf(age/duration,0,1)
		var center: Vector2 = Vector2(size.x/2,size.y*.43).lerp(target,t*t)
		var star := PackedVector2Array()
		for i in 10: star.append(center+Vector2.from_angle(-PI/2+i*PI/5)*16*(1.0 if i%2==0 else .43))
		draw_colored_polygon(star,Color("ffd079"))
		if face!=null: draw_string(face,target+Vector2(18,9),"+1",HORIZONTAL_ALIGNMENT_LEFT,-1,26,Color("1d5260"))
