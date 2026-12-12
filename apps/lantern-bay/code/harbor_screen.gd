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
signal construction_requested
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
	if mode!="construction":button("settings","",Rect2(612,24,84,84),func():settings_requested.emit(),false,"gear")
	if mode == "construction": _construction()
	elif mode == "collection": _collection()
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
	item.autowrap_mode = TextServer.AUTOWRAP_OFF
	item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	item.clip_text=true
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
	var zoom: float=1.18
	scene.scale=Vector2.ONE*zoom
	scene.position=Vector2(-64.8,-38)
	for child in get_children():
		if child is TextureRect and child!=scene:
			child.scale=scene.scale;child.position=child.position*zoom+scene.position
	# The island remains the scene. Navigation floats over it, never inside a dashboard.
	plate(Rect2(24,28,142,70))
	label("★ %d"%state.balance(),Rect2(30,33,130,60),28)
	if int(get_meta("shells",0))>0:
		plate(Rect2(180,28,142,70))
		var badge:=preload("res://code/shell_badge.gd").new()
		badge.amount=int(get_meta("shells"));badge.face=face_font;badge.position=Vector2(187,34);badge.size=Vector2(128,56);add_child(badge)
	label(s("title"),Rect2(72,126,576,72),48)
	label(s("chapter"+str(chapter_index)),Rect2(72,208,576,44),28)
	var claimable: bool=bool(get_meta("claimable",false))
	var build_ready: bool=state.built<3 and state.balance()>=int(state.settings.jobs[state.built].cost)
	var icon_y: float=348
	icon_entry("daily",s("r4_checkin"),Vector2(24,icon_y),"calendar",func():daily_requested.emit(),claimable)
	icon_entry("construction",s("r4_build"),Vector2(568,icon_y),"build",func():construction_requested.emit(),build_ready)
	var site: int=mini(state.built,2)
	var site_name: String=s("r5_pier_name" if site==0 else "site_short"+str(site)) if chapter_index==0 else s(state.settings.jobs[site].title)
	var detail_key: String="r5_build_done" if state.built>=3 else ("r5_build_ready" if build_ready else "r5_build_missing")
	var site_caption: String=s(detail_key)%site_name if detail_key!="r5_build_missing" else s(detail_key)%[site_name,int(state.settings.jobs[site].cost)-state.balance()]
	# Store screenshot 2026-11-30: the island art covered the left of "Pier · ready to build"; keep it right of the
	# lighthouse and above the scene art.
	var site_status:=label(site_caption,Rect2(396,icon_y+126,300,36),22)
	site_status.z_index=2
	while site_status.get_theme_font_size("font_size")>16 and face_font.get_string_size(site_caption,HORIZONTAL_ALIGNMENT_LEFT,-1,site_status.get_theme_font_size("font_size")).x>296:
		site_status.add_theme_font_size_override("font_size",site_status.get_theme_font_size("font_size")-1)
	site_status.name="HomeBuildStatus"
	site_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var title: String=s("r4_build") if build_ready else s("r4_depart")
	var detail: String=s(state.settings.jobs[state.built].title) if build_ready else s("r4_stop")%state.ordinal(state.next_stage(best))
	if mid_round and not build_ready:detail=s("r4_stop")%state.ordinal(resume_stage) if resume_stage>=0 else s("continue_game")
	if state.next_stage(best)>=40 and not build_ready:detail=s("journey")
	var action:=button("play",title,Rect2(84,tall-330,552,128),func():
		if build_ready:construction_requested.emit()
		else:play_requested.emit(),true)
	action.subtitle=detail
	action.add_theme_font_size_override("font_size",38)
	action.grab_focus()
	label(s("completed")%best.size(),Rect2(60,tall-192,600,36),24)
	for entry in [["home","r4_harbor","home"],["nav_route","r4_route","route"],["looks","looks","cards"],["shop","shop","shop"]]:
		var id: String=entry[0]
		var i: int=["home","nav_route","looks","shop"].find(id)
		var nav:=button(id,"",Rect2(24+i*174,tall-128,150,104),func():_nav(id))
		nav.shape="nav";nav.symbol=entry[2];nav.caption=s(entry[1]);nav.selected=id=="home"
		nav._update_skin()

func icon_entry(id: String, caption: String, at: Vector2, symbol: String, callback: Callable, badge: bool=false) -> void:
	var item:=button(id,"",Rect2(at,Vector2(128,124)),callback,false,symbol)
	item.shape="tile";item.caption=caption;item.set_meta("badge",badge);item._update_skin()

func _nav(id: String) -> void:
	match id:
		"home":home_requested.emit()
		"nav_route":voyage_requested.emit()
		"looks":collection_requested.emit()
		"shop":shop_requested.emit()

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
	if not is_instance_valid(job_action):return
	job_action.primary=true
	job_action.shape="pill"
	job_action._update_skin()

func _activate_site() -> void:
	if selected_site<state.built:collection_requested.emit()
	elif selected_site>state.built:_site_info(state.built)
	elif state.balance()>=int(state.settings.jobs[selected_site].cost):build_requested.emit(selected_site)
	else:play_requested.emit()

func _construction() -> void:
	plate(Rect2(28,(tall-680)/2,664,680))
	var top: float=(tall-680)/2
	label(s("r4_build"),Rect2(100,top+28,520,52),34)
	button("close","",Rect2(600,top+12,88,88),func():home_requested.emit(),false,"close")
	for i in 3:
		var target: int=i
		button("site"+str(i),"",Rect2(54+i*208,top+116,196,112),func():_site_info(target))
		label(s("site_short"+str(i)) if chapter_index==0 else s(state.settings.jobs[i].title),Rect2(62+i*208,top+120,180,56),24)
		label("✓" if i<state.built else ("+" if i==state.built else "-"),Rect2(62+i*208,top+179,180,36),24)
	job_title=label("",Rect2(62,top+258,596,48),32)
	job_description=label("",Rect2(62,top+318,596,64),24)
	job_action=button("build","",Rect2(90,top+472,540,112),_activate_site,true)
	job_action.grab_focus()
	button("rules","",Rect2(600,top+376,88,88),func():rules_requested.emit(),false,"info")
	selected_site=mini(state.built,2)
	_refresh_site()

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
	button("shop",s("shop"),Rect2(372,y(1191),320,84),func(): shop_requested.emit())

func _shop() -> void:
	button("home","",Rect2(24,28,84,84),func():home_requested.emit(),false,"back")
	label(s("shop_title"),Rect2(118,27,478,54),34)
	var tips: Array=products.filter(func(product):return product.get("role","")=="tip")
	# The "no charges" line is only true while nothing is purchasable.
	var live: bool=tips.any(func(product):return product.get("available",false))
	label(s("shop_tip_note") if live else s("r4_shop_beta"),Rect2(30,126,660,48),24)
	for i in tips.size():
		var product: Dictionary=tips[i]
		var top: float=230+i*202
		plate(Rect2(24,top,672,180))
		var art:=TextureRect.new()
		art.texture=load("res://assets/expansion/"+str(product.preview)+".png")
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.position=Vector2(36,top+12);art.size=Vector2(134,156)
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(art)
		label(s(product.title_key),Rect2(178,top+28,304,44),28)
		label(s("r4_decor_"+str(i)),Rect2(178,top+80,304,44),22)
		var ready: bool=product.get("available",false) and product.get("content_ready",false) and not str(product.get("localized_price","")).is_empty()
		if ready:
			var id: String=str(product.id)
			button("purchase" if i==0 else "purchase_"+id,str(product.localized_price),Rect2(494,top+46,184,88),func():purchase_requested.emit(id),i==0)
		else:
			label(s("r4_soon"),Rect2(490,top+46,188,88),23).add_theme_color_override("font_color",Color("688785"))
	restore_label=label("",Rect2(42,tall-224,636,64),23)
	var restore:=button("restore",s("restore_purchases"),Rect2(110,tall-122,500,82),func():restore_requested.emit())
	restore.shape="link";restore._update_skin();restore.grab_focus()

func restore_status() -> void:
	restore_label.text=s("r4_restore_unavailable")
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
	veil.scale=scene.scale;veil.position=scene.position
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
	if mode=="home" and controls.has("construction") and controls.construction.get_meta("badge",false):
		controls.construction.surface.position.y=sin(time*2)*2 if motion else 0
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
