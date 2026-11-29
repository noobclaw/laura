extends Control
signal ui_clicked

signal chapter_requested(index: int)
signal purchase_requested(product_id: String)
signal settings_requested
signal daily_requested
signal share_requested
signal resume_requested
signal play_requested
signal voyage_requested
signal build_requested(expected: int)
signal collection_requested
signal home_requested
signal appearance_requested(shell: bool)
signal shop_requested
signal restore_requested

const BUTTON = preload("res://code/harbor_button.gd")
const SKIN = preload("res://code/harbor_skin.gd")
const SCENES = [preload("res://assets/harbor/stage-0.png"), preload("res://assets/harbor/stage-1.png"), preload("res://assets/harbor/stage-2.png"), preload("res://assets/harbor/stage-3.png")]
const GARDEN = preload("res://assets/harbor/garden.png")
const BACKS = [preload("res://assets/card-back-compass.png"), preload("res://assets/harbor/card-back-shell.png")]
const INK = Color("1d5260")
var chapter_index: int = 0
var decorations: Array = []
var face_font: Font
var text: Dictionary
var state: RefCounted
var tall: float = 1280
var mode: String = "home"
var motion: bool = true
var shell_selected: bool = true
var products: Array = []
var restore_label: Label
var best: Dictionary
var resume_stage: int = 0
var mid_round: bool = false
var scene: TextureRect
var controls: Dictionary = {}
var particles: Array = []
var fx: Control
var time: float = 0

func s(key: String) -> String:
	return str(text.get(key, key))

func y(value: float) -> float:
	return value + maxf(0, tall - 1280) if value >= 800 else value

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(720, tall)
	scene = _scene(GARDEN if mode in ["collection","shop"] else (SCENES[state.built] if chapter_index==0 else load("res://assets/expansion/chapter-%d-base.png" % (chapter_index+1))))
	button("settings","",Rect2(610,110 if mode=="home" else 28,84,84),func(): settings_requested.emit(),false,"gear")
	if mode == "collection": _collection()
	elif mode == "shop": _shop()
	else: _home()
	fx = Control.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.draw.connect(_draw_particles)
	add_child(fx)

func _scene(texture: Texture2D) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size = Vector2(720, tall)
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://code/harbor_scene.gdshader")
	shader.set_shader_parameter("height_ratio", tall / 1280)
	image.material = shader
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(image)
	return image

func label(value: String, area: Rect2, pixels: int = 24) -> Label:
	var item := Label.new()
	item.text = value
	item.set_meta("intended_area", area)
	item.position = area.position
	item.size = area.size
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_override("font", face_font)
	while pixels > 18 and face_font.get_multiline_string_size(value,HORIZONTAL_ALIGNMENT_CENTER,area.size.x,pixels).y > area.size.y:
		pixels -= 1
	item.add_theme_font_size_override("font_size", pixels)
	item.add_theme_color_override("font_color", INK)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(item)
	while pixels > 18 and item.get_minimum_size().y > area.size.y:
		pixels -= 1
		item.add_theme_font_size_override("font_size",pixels)
	return item

func button(id: String, value: String, area: Rect2, callback: Callable, primary: bool = false, symbol: String = "") -> Button:
	var item := BUTTON.new()
	item.text = value
	item.caption = value
	item.face_font = face_font
	item.clip_text = true
	item.position = area.position
	item.size = area.size
	item.primary = primary
	item.shape = "pill" if primary else "plate"
	item.symbol = symbol
	if not symbol.is_empty(): item.shape = "circle"
	item.add_theme_font_override("font", face_font)
	item.add_theme_font_size_override("font_size", 26)
	for name in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		item.add_theme_stylebox_override(name, StyleBoxEmpty.new())
	for name in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color","font_hover_pressed_color"]:
		item.add_theme_color_override(name, Color.TRANSPARENT)
	item.pressed.connect(func(): ui_clicked.emit(); callback.call())
	add_child(item)
	controls[id] = item
	return item

func plate(area: Rect2) -> void:
	var paper := Control.new()
	paper.position = area.position
	paper.size = area.size
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.draw.connect(func(): SKIN.draw_on(paper, Rect2(Vector2.ZERO, paper.size)))
	add_child(paper)

func _home() -> void:
	if chapter_index>0:
		var names: Array=[["lemon-market","conservatory","lemon-cottage"],["shell-bridge","shell-stage","shell-workshop"],["sail-jetty","windmill","sailing-school"]][chapter_index-1]
		for i in state.built:
			var landmark:=TextureRect.new()
			landmark.texture=load("res://assets/expansion/"+names[i]+".png")
			landmark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			landmark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			landmark.size=Vector2(238,238)
			landmark.position=[Vector2(42,449),Vector2(240,309),Vector2(445,449)][i]
			landmark.mouse_filter=Control.MOUSE_FILTER_IGNORE
			add_child(landmark)
	for i in decorations.size():
		var art:=TextureRect.new()
		art.texture=load("res://assets/expansion/"+str(decorations[i])+".png")
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.position=Vector2(60+i*144,690)
		art.size=Vector2(114,114)
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(art)
	for i in 4:
		var index: int=i
		button("chapter"+str(i),str(i+1),Rect2(184+i*88,252,82,82),func(): chapter_requested.emit(index),i==chapter_index)
	button("resume", "", Rect2(24,28,84,84),func(): resume_requested.emit(), false, "back")
	label(s("harbor_title") if chapter_index==0 else s("chapter"+str(chapter_index)), Rect2(114,30,364,54), 36)
	plate(Rect2(516,28,180,70))
	label(s("star_balance") % state.balance(), Rect2(522,33,168,60), 27)
	label((s("harbor_progress") if chapter_index==0 else s("later_progress")) % [state.claimed.size(),state.built],Rect2(106,100,508,42),22)
	button("daily",s("daily_calendar"),Rect2(202,164,316,82),func(): daily_requested.emit())
	button("share",s("share"),Rect2(490,718,204,82),func(): share_requested.emit())
	var sites: Array = [Vector2(147,574),Vector2(334,350 if chapter_index==0 else 446),Vector2(541,533)]
	for i in 3:
		var number: String = "✓" if i < state.built else str(i+1)
		var target: int = i
		var item := button("site"+str(i),number,Rect2(sites[i],Vector2(84,84)),func(): _site_info(target))
		item.shape="pill"
		item.tooltip_text=s(state.settings.jobs[i].title)
		item.call_deferred("_update_skin")
	plate(Rect2(28,y(820),664,228))
	if state.built < 3:
		var job: Dictionary = state.settings.jobs[state.built]
		label(s(job.title),Rect2(55,y(832),610,44),30)
		label(s(job.description),Rect2(70,y(882),580,44),22)
		var enough: bool = state.balance() >= int(job.cost)
		var caption: String = s("build_cost") % int(job.cost) if enough else s("earn_missing") % (int(job.cost)-state.balance())
		var expected: int = state.built
		var action := button("build",caption,Rect2(127,y(947),466,84),func(): build_requested.emit(expected),true)
		action.disabled=not enough
		if not enough: action.call_deferred("_update_skin")
	else:
		label(s("harbor_complete"),Rect2(55,y(832),610,46),30)
		label(s("harbor_complete_desc") if chapter_index==0 else s("later_complete_desc"),Rect2(70,y(883),580,50),22)
		button("collection",s("see_collection"),Rect2(127,y(947),466,84),func(): collection_requested.emit(),true)
	var caption: String
	if mid_round: caption=s("resume_stop") % state.ordinal(resume_stage) if resume_stage >= 0 else s("close")
	elif state.next_stage(best) < (chapter_index+1)*10: caption=s("play_stop") % state.ordinal(state.next_stage(best))
	else: caption=s("sail_on")
	button("play",caption,Rect2(133,y(1062),454,84),func(): play_requested.emit(),true).grab_focus()
	button("voyage",s("back"),Rect2(24,y(1154),212,84),func(): voyage_requested.emit())
	button("looks",s("looks"),Rect2(254,y(1154),212,84),func(): collection_requested.emit())
	button("shop",s("shop"),Rect2(484,y(1154),212,84),func(): shop_requested.emit())
	label(s("star_rule") if chapter_index <= 0 else s("chapter_job_desc_%d" % chapter_index),Rect2(40,y(1240),640,38),18)

func _site_info(index: int) -> void:
	if index == state.built and state.balance() >= int(state.settings.jobs[index].cost):
		build_requested.emit(index)
	else:
		var item: Control = controls.get("build",controls.play)
		item.grab_focus()
		if motion:
			var tween := item.create_tween()
			tween.tween_property(item,"modulate",Color("ffcf8e"),.12)
			tween.tween_property(item,"modulate",Color.WHITE,.25)

func _collection() -> void:
	button("home","",Rect2(24,28,84,84),func(): home_requested.emit(),false,"back")
	label(s("collection_title"),Rect2(118,27,478,54),34)
	label(s("preview_only"),Rect2(92,94,536,40),21)
	for i in 2:
		var card := TextureRect.new()
		card.texture=BACKS[i]
		card.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		card.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		card.position=Vector2(160+i*282,y(814))
		card.size=Vector2(118,158)
		card.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(card)
		label(s("look_compass" if i==0 else "look_shell"),Rect2(104+i*282,y(977),230,32),20)
	plate(Rect2(28,y(1020),664,168))
	label(s("collection_desc"),Rect2(55,y(1030),610,55),21)
	button("appearance",s("use_compass") if shell_selected else s("use_shell"),Rect2(112,y(1094),496,84),func(): appearance_requested.emit(not shell_selected),true).grab_focus()
	button("home_bottom",s("return_harbor"),Rect2(28,y(1191),320,84),func(): home_requested.emit())
	button("shop",s("shop"),Rect2(372,y(1191),320,84),func(): shop_requested.emit())

func _shop() -> void:
	button("home","",Rect2(24,28,84,84),func(): home_requested.emit(),false,"back")
	label(s("shop_title"),Rect2(118,27,478,54),34)
	plate(Rect2(30,116,660,86))
	label(s("shop_optional"),Rect2(52,124,616,70),22)
	var tips: Array = products.filter(func(product): return product.get("role","")=="tip")
	for i in tips.size():
		var product: Dictionary = tips[i]
		var top: float = 224+i*244
		plate(Rect2(30,top,660,224))
		var art:=TextureRect.new()
		art.texture=load("res://assets/expansion/"+str(product.preview)+".png")
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.position=Vector2(46,top+25)
		art.size=Vector2(152,170)
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(art)
		label(s(product.title_key),Rect2(208,top+14,452,42),27)
		label(s(product.description_key),Rect2(210,top+58,448,60),22)
		var ready: bool=product.get("available",false) and product.get("content_ready",false) and not str(product.get("localized_price","")).is_empty()
		var id: String=str(product.id)
		var caption: String=str(product.localized_price) if ready else s("shop_not_open")
		var buy:=button("purchase" if i==0 else "purchase_"+id,caption,Rect2(210,top+128,450,82),func(): purchase_requested.emit(id),true)
		buy.disabled=not ready
		buy.call_deferred("_update_skin")
	restore_label=label(s("shop_no_payment"),Rect2(48,y(1000),624,118),23)
	button("restore",s("restore_purchases"),Rect2(28,y(1191),320,84),func(): restore_requested.emit()).grab_focus()
	button("looks",s("shop_looks"),Rect2(372,y(1191),320,84),func(): collection_requested.emit())

func restore_status() -> void:
	restore_label.text=s("restore_unavailable")
	var pixels: int=23
	while pixels>18 and face_font.get_multiline_string_size(restore_label.text,HORIZONTAL_ALIGNMENT_CENTER,624,pixels).y>118: pixels-=1
	restore_label.add_theme_font_size_override("font_size",pixels)

func reveal(previous: int) -> void:
	if not motion or previous == state.built: return
	if chapter_index>0:
		for i in 24:
			particles.append({"p":Vector2(360,580),"v":Vector2.from_angle(i*TAU/24)*120,"age":0.0,"rotation":float(i),"radius":6.0})
		return
	var veil := _scene(SCENES[previous])
	move_child(veil,1)
	var tween := create_tween()
	tween.tween_property(veil,"modulate:a",0.0,.7).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(veil.queue_free)
	var center: Vector2 = [Vector2(188,705),Vector2(360,377),Vector2(529,699)][previous]
	for i in 24:
		var angle: float = TAU*i/24
		particles.append({"p":center,"v":Vector2.from_angle(angle)*float(58+i%5*24),"age":0.0,"rotation":angle,"radius":float(4+i%3*2)})

func _process(dt: float) -> void:
	if motion: time+=dt
	if is_instance_valid(scene): scene.material.set_shader_parameter("motion_time",time if motion else 0.0)
	for part in particles:
		part.age+=dt
		part.p+=part.v*dt
		part.v.y+=55*dt
	particles=particles.filter(func(p): return p.age<1.35)
	if is_instance_valid(fx) and (not particles.is_empty() or fx.has_meta("dirty")):
		fx.queue_redraw()
		if particles.is_empty(): fx.remove_meta("dirty")
		else: fx.set_meta("dirty",true)

func _draw_particles() -> void:
	for part in particles:
		var outline:=PackedVector2Array()
		for i in 10:
			outline.append(part.p+Vector2.from_angle(-PI/2+i*PI/5+part.rotation)*part.radius*(1.0 if i%2==0 else .43))
		fx.draw_colored_polygon(outline,Color(1,.81,.42,clampf((1.35-part.age)*2,0,1)))
