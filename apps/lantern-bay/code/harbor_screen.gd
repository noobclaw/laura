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
signal rules_requested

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
var selected_site: int = 0
var job_title: Label
var job_description: Label
var job_status: Label
var job_action: Button

func s(key: String) -> String:
	return str(text.get(key, key))

func y(value: float) -> float:
	return value + maxf(0, tall - 1280) if value >= 800 else value

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(720, tall)
	scene = _scene(GARDEN if mode in ["collection","shop"] else (SCENES[state.built] if chapter_index==0 else load("res://assets/expansion/chapter-%d-base.png" % (chapter_index+1))))
	if mode=="home":
		var atmosphere=preload("res://code/harbor_ambient.gd").new()
		atmosphere.harbor=true
		atmosphere.motion=motion
		atmosphere.size=size
		add_child(atmosphere)
	button("settings","",Rect2(612,24,84,84),func(): settings_requested.emit(),false,"gear")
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
	label(s("title"),Rect2(190,26,410,58),34)
	plate(Rect2(24,28,152,70))
	label(s("star_balance_one" if state.balance()==1 else "star_balance") % state.balance(),Rect2(30,33,140,60),25)
	label(s("home_tagline"),Rect2(72,102,576,40),22)
	for i in 4:
		var index: int=i
		var tab:=button("chapter"+str(i),s("chapter_tab")%(i+1),Rect2(24+i*174,160,150,82),func(): chapter_requested.emit(index))
		tab.selected=i==chapter_index
		tab._update_skin()
	label(s("chapter"+str(chapter_index)),Rect2(130,252,460,48),31)
	plate(Rect2(126,622,468,60))
	label((s("harbor_progress") if chapter_index==0 else s("later_progress")) % [state.claimed.size(),state.built],Rect2(140,630,440,42),22)
	for i in 3:
		var target: int=i
		button("site"+str(i),"",Rect2(24+i*232,704,208,96),func(): _site_info(target))
		label(s("site_short"+str(i)) if chapter_index==0 else s(state.settings.jobs[i].title),Rect2(34+i*232,712,188,44),20)
		label(s("site_built") if i<state.built else (s("site_next") if i==state.built else s("site_later")),Rect2(34+i*232,760,188,30),18)
	plate(Rect2(24,y(820),672,220))
	job_title=label("",Rect2(44,y(834),632,42),28)
	job_description=label("",Rect2(52,y(880),616,52),21)
	job_action=button("build","",Rect2(114,y(942),492,82),_activate_site,true)
	selected_site=mini(state.built,2)
	_refresh_site()
	var caption: String
	if mid_round: caption=s("resume_stop") % state.ordinal(resume_stage) if resume_stage>=0 else s("continue_game")
	elif state.next_stage(best)<(chapter_index+1)*10:caption=s("play_stop")%state.ordinal(state.next_stage(best))
	else:caption=s("sail_on")
	button("voyage",s("journey"),Rect2(24,y(1044),242,88),func(): voyage_requested.emit())
	button("play",caption,Rect2(286,y(1044),410,88),func(): play_requested.emit(),true).grab_focus()
	_sync_home_primary()
	for entry in [["daily","nav_checkin"],["looks","looks"],["shop","shop"],["share","share"]]:
		var id: String=entry[0]
		var index: int=["daily","looks","shop","share"].find(id)
		button(id,s(entry[1]),Rect2(24+index*174,y(1150),150,84),func(): _utility(id))
	var rules:=button("rules","",Rect2(612,610,84,84),func(): rules_requested.emit(),false,"info")
	rules.text=s("home_rules")

func _utility(id: String) -> void:
	match id:
		"daily":daily_requested.emit()
		"looks":collection_requested.emit()
		"shop":shop_requested.emit()
		"share":share_requested.emit()

func _site_info(index: int) -> void:
	selected_site=clampi(index,0,2)
	_refresh_site()
	job_action.grab_focus()

func _refresh_site() -> void:
	var job: Dictionary=state.settings.jobs[selected_site]
	job_title.text=s(job.title)
	job_description.text=s("site_complete_desc") if selected_site<state.built else (s(job.description) if selected_site==state.built else s("site_locked_desc"))
	var caption: String
	if selected_site<state.built:caption=s("site_visit")
	elif selected_site>state.built:caption=s("site_show_next")
	elif state.balance()>=int(job.cost):caption=s("build_cost")%int(job.cost)
	else:caption=s("site_play_missing_one" if int(job.cost)-state.balance()==1 else "site_play_missing")%(int(job.cost)-state.balance())
	job_action.text=caption
	job_action.caption=caption
	_sync_home_primary()
	job_action.call_deferred("_update_skin")
	for label_item in [job_title,job_description]:
		var pixels: int=28 if label_item==job_title else 21
		while pixels>18 and face_font.get_multiline_string_size(label_item.text,HORIZONTAL_ALIGNMENT_CENTER,label_item.size.x,pixels).y>label_item.size.y:pixels-=1
		label_item.add_theme_font_size_override("font_size",pixels)

func _sync_home_primary() -> void:
	var can_build: bool=selected_site==state.built and selected_site<state.settings.jobs.size() and state.balance()>=int(state.settings.jobs[selected_site].cost)
	job_action.primary=can_build
	job_action.shape="pill" if can_build else "plate"
	job_action._update_skin()
	if controls.has("play"):
		controls.play.primary=not can_build
		controls.play.shape="plate" if can_build else "pill"
		controls.play._update_skin()

func _activate_site() -> void:
	if selected_site<state.built:collection_requested.emit()
	elif selected_site>state.built:_site_info(state.built)
	elif state.balance()>=int(state.settings.jobs[selected_site].cost):build_requested.emit(selected_site)
	else:play_requested.emit()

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
	var footer_top: float=tall-294
	var product_bottom: float=footer_top-130
	var card_height: float=(product_bottom-224-24)/3
	for i in tips.size():
		var product: Dictionary=tips[i]
		var top: float=224+i*(card_height+12)
		plate(Rect2(30,top,660,card_height))
		var art:=TextureRect.new()
		art.texture=load("res://assets/expansion/"+str(product.preview)+".png")
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.position=Vector2(46,top+(card_height-170)/2)
		art.size=Vector2(152,170)
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(art)
		label(s(product.title_key),Rect2(208,top+12,452,42),27)
		label(s(product.description_key),Rect2(210,top+54,448,60),22)
		var ready: bool=product.get("available",false) and product.get("content_ready",false) and not str(product.get("localized_price","")).is_empty()
		var id: String=str(product.id)
		var caption: String=str(product.localized_price) if ready else s("shop_not_open")
		var buy:=button("purchase" if i==0 else "purchase_"+id,caption,Rect2(210,top+card_height-92,450,82),func():purchase_requested.emit(id),true)
		buy.disabled=not ready
		buy.call_deferred("_update_skin")
	set_meta("last_product_bottom",product_bottom)
	var preview_top: float=product_bottom+18
	plate(Rect2(30,preview_top,660,100))
	for i in 2:
		var art:=TextureRect.new()
		art.texture=BACKS[i]
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.position=Vector2(52+i*70,preview_top+10)
		art.size=Vector2(60,80)
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(art)
	button("looks",s("shop_looks"),Rect2(216,preview_top+9,456,82),func():collection_requested.emit())
	restore_label=label(s("shop_no_payment"),Rect2(48,footer_top+8,624,96),23)
	var restore:=button("restore",s("restore_purchases"),Rect2(110,tall-122,500,82),func():restore_requested.emit())
	restore.shape="link"
	restore._update_skin()
	restore.grab_focus()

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
