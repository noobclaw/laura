extends Control

const Rules = preload("res://code/round_rules.gd")
const Tabletop = preload("res://code/tabletop.gd")
const HarborButton = preload("res://code/harbor_button.gd")
const HarborSkin = preload("res://code/harbor_skin.gd")
const HarborProgress = preload("res://code/harbor_progress.gd")
const HarborScreen = preload("res://code/harbor_screen.gd")
const BayLocale = preload("res://code/bay_locale.gd")
const CommerceGateway = preload("res://code/commerce_gateway.gd")
const DailyLog = preload("res://code/daily_log.gd")
const Celebration = preload("res://code/celebration.gd")
const DailyScreen = preload("res://code/daily_screen.gd")
const DAILY_STAGE: int = -2
const INK = Color("1d5260")
const GOLD = Color("efc782")
const UI_TEXT = Color("1d5260")
const UI_SUBTLE = Color("346774")
const HAND = preload("res://assets/tutorial-hand.png")
var harbor = HarborProgress.new()
var later_chapters: Array = [preload("res://code/chapter_progress.gd").new(1),preload("res://code/chapter_progress.gd").new(2),preload("res://code/chapter_progress.gd").new(3)]
var selected_chapter: int = 0
var screen_mode: String = "board"
var shell_active: bool = true
var commerce = CommerceGateway.new()
var daily = DailyLog.new()
var review_policy = preload("res://code/review_policy.gd").new()
var daily_date: String = ""
var daily_result: Dictionary = {}
var ambient: Control
var celebration: Control
var settings_origin: String = "board"
var external_link_handler: Callable
var calendar_origin: String = "harbor"
var share_origin: String = "harbor"
var share_busy: bool = false
var share_exporter: Node
var web_share: RefCounted
var share_status: Label
var share_path: String = ""
var calendar_tick: float = 0
var round_seconds: float = 0
var draws_used: int = 0
var clock_override: int = 0
var auto_home: bool = true
var last_award: bool = false
var logic = Rules.new()
var shapes: Array
var voyage: Array
var words: Dictionary
const TIP_REWARDS: Array = ["tip_lantern","tip_seagull","tip_sailboat"]
const RECEIPT_CAP: int = 200
var profile: Dictionary = {"language":"", "card_back":"shell", "music":true, "sound":true, "motion":true, "peek":false, "empty":false, "stage":0, "best":{}, "help_seen":false, "lesson_seen":false, "haptics":true, "reduce_flash":false, "tips":{}, "receipts":[]}
var stage: int = 0
var longest: int = 0
var painted: Control
var modal: Control
var score_label: Label
var chain_label: Label
var bank_label: Label
var stage_label: Label
var title_label: Label
var notice_label: Label
var tip_label: Label
var status_label: Label
var wild_label: Label
var goal_label: Label
var panel_buttons: Array = []
var music_player: AudioStreamPlayer
var voices: Array = []
var voice: int = 0
var application_in_background: bool = false
var flights: Array = []
var sparkles: Array = []
var pulse: float = 0.0
var highlight: int = -1
var highlight_time: float = 0.0
var tile_rects: Array = []
var back_texture: Texture2D = preload("res://assets/harbor-soft.png")
var font: Font
var title_font: Font
var bg: TextureRect
var elapsed: float = 0.0
var save_path: String = "user://voyage.json"
var effects: Dictionary = {}
var reveal_glow: Dictionary = {}
var view_height: float = 1280
var lesson_data: Dictionary
var lesson_step: int = -1
var held_round: RefCounted
var held_longest: int = 0
var guide_label: Label
var tabletop: SubViewport
var table_picture: TextureRect
var guide_rect := Rect2()
var guide_pointer := Vector2.ZERO
var guide_back: ColorRect

func _learning() -> bool:
	return lesson_step >= 0

func _lesson_target() -> int:
	if not _learning() or lesson_step >= lesson_data.steps.size(): return -2
	return int(lesson_data.steps[lesson_step].target)

func s(key: String) -> String:
	return words.get(profile.language, words.zh).get(key, key)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	shapes = JSON.parse_string(FileAccess.get_file_as_string("res://data/shapes.json"))
	voyage = JSON.parse_string(FileAccess.get_file_as_string("res://data/journey.json"))
	words = JSON.parse_string(FileAccess.get_file_as_string("res://data/strings.json"))
	lesson_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/lesson.json"))
	if "--audit" in OS.get_cmdline_user_args(): save_path = "user://audit.json"
	if "--tutorial-audit" in OS.get_cmdline_user_args(): save_path = "user://tutorial-audit.json"
	if "--art-audit" in OS.get_cmdline_user_args(): save_path = "user://art-audit.json"
	if "--chapter-audit" in OS.get_cmdline_user_args(): save_path = "user://chapter-audit.json"
	font = BayLocale.face("zh")
	title_font = font
	bg = TextureRect.new()
	bg.texture = back_texture
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	var sea_material := ShaderMaterial.new()
	sea_material.shader=preload("res://code/harbor_backdrop.gdshader")
	bg.material=sea_material
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	ambient=preload("res://code/harbor_ambient.gd").new()
	add_child(ambient)
	tabletop = Tabletop.new()
	add_child(tabletop)
	tabletop.card_landed.connect(func(center: Vector2):
		if is_instance_valid(celebration): celebration.landing(center,_base_rect().size.x))
	tabletop.final_card_settled.connect(_celebrate_win)
	table_picture = TextureRect.new()
	table_picture.texture = tabletop.get_texture()
	table_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	table_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(table_picture)
	painted = Control.new()
	painted.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painted.custom_minimum_size = Vector2(720, 1280)
	add_child(painted)
	painted.draw.connect(_paint)
	for name in ["pick", "draw", "undo", "invalid", "clear", "build", "tick", "victory"]:
		effects[name] = load("res://assets/" + name + ".wav")
	music_player = AudioStreamPlayer.new()
	music_player.stream = load("res://assets/baylight.wav")
	music_player.volume_db = -8
	add_child(music_player)
	music_player.finished.connect(func():
		if profile.music and not application_in_background: music_player.play())
	for i in 6:
		var player := AudioStreamPlayer.new()
		player.volume_db = -5
		add_child(player)
		voices.append(player)
	celebration = Celebration.new()
	celebration.face = font
	painted.add_child(celebration)
	celebration.finished.connect(_ending)
	var loaded: bool = false
	if FileAccess.file_exists(save_path):
		var raw: String = FileAccess.get_file_as_string(save_path)
		var saved = JSON.parse_string(raw)
		if saved is Dictionary and saved.get("preferences") is Dictionary:
			profile.merge(saved.preferences, true)
			_clean_profile()
			stage = clampi(int(profile.stage), DAILY_STAGE, 39)
			if saved.get("round") is Dictionary: loaded = logic.load_archive(saved.round, shapes)
			var saved_longest: Variant = saved.get("longest", 0)
			longest = clampi(int(saved_longest), 0, 52) if saved_longest is int or saved_longest is float else 0
		elif not raw.is_empty():
			# QA 2026-11-29: keep an unreadable save instead of silently overwriting all progress.
			DirAccess.copy_absolute(ProjectSettings.globalize_path(save_path), ProjectSettings.globalize_path(save_path + ".corrupt"))
	profile.language = BayLocale.normalize(profile.language if not str(profile.language).is_empty() else OS.get_locale())
	_apply_locale()
	profile.card_back = "compass" if profile.get("card_back") == "compass" else "shell"
	shell_active = profile.card_back == "shell"
	tabletop.set_shell_back(shell_active)
	harbor.restore(profile.get("harbor", {}), profile.best)
	var stored_chapters: Variant=profile.get("chapters",{})
	for i in 3:
		later_chapters[i].restore(stored_chapters.get(str(i+1),{}) if stored_chapters is Dictionary else {},profile.best)
	selected_chapter=clampi(maxi(stage,0)/10,0,3)
	daily.restore(profile.get("daily", {}))
	review_policy.restore(profile.get("review",{}),_now())
	commerce.products_loaded.connect(_on_products_loaded)
	commerce.purchase_succeeded.connect(_on_purchase_succeeded)
	commerce.purchase_failed.connect(func(product_id: String, _reason: String): _on_purchase_status(product_id,"shop_purchase_failed"))
	commerce.purchase_cancelled.connect(_on_purchase_status.bind("shop_purchase_cancelled"))
	commerce.purchase_pending.connect(_on_purchase_status.bind("shop_purchase_pending"))
	commerce.restored.connect(_on_restored)
	# Load prices early so the shop opens with them; also starts StoreKit's transaction listener on iOS.
	if commerce.native != null: commerce.load_products()
	daily_date = str(profile.get("daily_date", "")) if DailyLog.valid_key(profile.get("daily_date", "")) else ""
	if not loaded: _begin(maxi(stage, 0))
	_build_hud()
	resized.connect(_resize)
	_resize()
	_refresh()
	if profile.music: music_player.play()
	if auto_home: call_deferred("_harbor")
	elif not profile.lesson_seen: call_deferred("_help")
	elif loaded and logic.outcome != 0: call_deferred("_ending")
	call_deferred("_refresh")

# QA 2026-11-29: a hand-edited or damaged save must not crash typed calls (harbor.restore(best), shapes[form], normalize(language)).
func _clean_profile() -> void:
	var flags: Dictionary = {"music":true, "sound":true, "motion":true, "peek":false, "empty":false, "help_seen":false, "lesson_seen":false, "haptics":true, "reduce_flash":false}
	for key in flags:
		if not profile.get(key) is bool: profile[key] = flags[key]
	if not profile.get("language") is String: profile.language = ""
	if not profile.get("card_back") is String: profile.card_back = "shell"
	var saved_stage: Variant = profile.get("stage", 0)
	if not (saved_stage is int or saved_stage is float) or saved_stage != saved_stage: profile.stage = 0
	var saved_form: Variant = profile.get("form", 0)
	if not (saved_form is int or saved_form is float) or int(saved_form) != saved_form or int(saved_form) < 0 or int(saved_form) >= shapes.size():
		profile.form = 0
	else:
		profile.form = int(saved_form)
	var clean_best: Dictionary = {}
	if profile.get("best") is Dictionary:
		for key in profile.best:
			var value: Variant = profile.best[key]
			if str(key).is_valid_int() and int(str(key)) >= 0 and int(str(key)) < voyage.size() and (value is int or value is float) and value == value and value > 0 and value < 100000:
				clean_best[str(int(str(key)))] = int(value)
	profile.best = clean_best
	# Tips: count of each decoration delivered, plus the StoreKit transaction ids already delivered (no double grant).
	var clean_tips: Dictionary = {}
	if profile.get("tips") is Dictionary:
		for key in profile.tips:
			var count: Variant = profile.tips[key]
			if str(key) in TIP_REWARDS and (count is int or count is float) and count == count and count > 0 and count < 100000: clean_tips[str(key)] = int(count)
	profile.tips = clean_tips
	var clean_receipts: Array = []
	if profile.get("receipts") is Array:
		for receipt in profile.receipts:
			if receipt is String and not receipt.is_empty() and receipt.length() < 64: clean_receipts.append(receipt)
	profile.receipts = clean_receipts.slice(maxi(clean_receipts.size()-RECEIPT_CAP,0))

func _usable_rect() -> Rect2:
	var full := Rect2(Vector2.ZERO,size)
	if OS.get_name() != "iOS": return full
	var pixels := Vector2(DisplayServer.window_get_size())
	if pixels.x <= 0 or pixels.y <= 0: return full
	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0: return full
	var unit: Vector2 = size / pixels
	return Rect2(Vector2(safe.position)*unit,Vector2(safe.size)*unit).intersection(full)

func _resize() -> void:
	if size.x <= 0 or size.y <= 0: return
	bg.size = size
	bg.material.set_shader_parameter("height_ratio",size.y/(size.x*16.0/9.0))
	var usable: Rect2 = _usable_rect()
	var factor: float = minf(usable.size.x / 720.0, usable.size.y / 1280.0)
	var next_height: float = maxf(1280,usable.size.y/factor)
	painted.scale = Vector2.ONE * factor
	painted.position = usable.position + Vector2((usable.size.x-720*factor)/2,0)
	var card_pixels: float = float(DisplayServer.window_get_size().x) * 720 * factor / size.x
	tabletop.configure(next_height, card_pixels)
	ambient.position=painted.position
	ambient.scale=painted.scale
	ambient.size=Vector2(720,next_height)
	table_picture.position = painted.position
	table_picture.size = Vector2(720,next_height)*factor
	if not is_equal_approx(next_height,view_height):
		var previous_screen: String = screen_mode
		view_height = next_height
		_close()
		_build_hud()
		if _learning() and logic.outcome == 1: call_deferred("_lesson_ending")
		elif previous_screen == "harbor": call_deferred("_harbor")
		elif previous_screen == "collection": call_deferred("_collection")
		elif previous_screen == "shop": call_deferred("_shop")
		elif previous_screen == "voyage": call_deferred("_map")
		elif logic.outcome != 0 and not _learning(): call_deferred("_ending")
	_sync_tabletop()
	_guide_layout()
	painted.queue_redraw()

func _y(y: float) -> float:
	return y*view_height/1280

func _style(fill: Color, line: Color, radius: int = 18) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.shadow_color = Color(0,0,0,0)
	box.shadow_size = 0
	box.shadow_offset = Vector2.ZERO
	return box

func _button(text: String, rect: Rect2, callback: Callable, parent: Control = painted, primary: bool = false) -> Button:
	var button := HarborButton.new()
	button.text=text
	button.clip_text=true
	button.caption=text
	button.face_font=font
	button.primary=primary
	button.shape="pill" if primary else "plate"
	button.position=rect.position
	button.size=rect.size
	button.add_theme_font_override("font",font)
	button.add_theme_font_size_override("font_size",26 if rect.size.x < 250 else 24)
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color","font_hover_pressed_color"]:
		button.add_theme_color_override(state,Color(0,0,0,0))
	button.pressed.connect(func(): _sound("tick"); callback.call())
	parent.add_child(button)
	return button

func _label(text: String, rect: Rect2, size_px: int = 22, color: Color = UI_TEXT, parent: Control = painted) -> Label:
	var label := Label.new()
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.set_meta("intended_area", rect)
	label.set_meta("base_pixels", size_px)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	_fit_label(label)
	return label

func _fit_label(label: Label) -> void:
	var area: Rect2 = label.get_meta("intended_area")
	if area.size.x <= 0 or area.size.y <= 0: return
	var pixels: int = label.get_meta("base_pixels")
	while pixels > 18 and font.get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_CENTER,area.size.x,pixels).y > area.size.y:
		pixels -= 1
	label.add_theme_font_size_override("font_size",pixels)
	while pixels > 18 and label.get_minimum_size().y > area.size.y:
		pixels -= 1
		label.add_theme_font_size_override("font_size",pixels)

# QA r3: a live status line keeps to one line ("10 oder Q spielen · Joker ×1" wrapped its count onto a second line).
func _fit_line(label: Label, smallest: int = 18) -> void:
	var area: Rect2 = label.get_meta("intended_area")
	var pixels: int = label.get_meta("base_pixels")
	while pixels > smallest and font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x > area.size.x - 8:
		pixels -= 1
	label.add_theme_font_size_override("font_size",pixels)

func _draw_rect() -> Rect2:
	var zoom: float=1+clampf((view_height-1280)/1500,0,.20)
	var card_size:=Vector2(132,176)*zoom
	return Rect2(Vector2(228-card_size.x/2,_y(804)),card_size)

func _base_rect() -> Rect2:
	var rect: Rect2=_draw_rect()
	return Rect2(Vector2(471-rect.size.x/2,rect.position.y),rect.size)

func _layout_cards() -> Array:
	var result: Array=[]
	if _learning():
		for p in [Vector2(206,338),Vector2(145,436),Vector2(266,436),Vector2(477,345),Vector2(127,602),Vector2(477,602)]:
			result.append(Rect2(Vector2(p.x,_y(p.y)),Vector2(120,160)))
	else:
		var shape: Dictionary=logic.geometry
		var max_x: float=1
		var max_y: float=1
		for p in shape.points:
			max_x=maxf(max_x,float(p[0]))
			max_y=maxf(max_y,float(p[1]))
		var row_step: float=minf(78,234/max_y)
		for p in shape.points:
			result.append(Rect2(Vector2(18+float(p[0])*580/max_x,_y(338+float(p[1])*row_step)),Vector2(104,144)))
	return result

func _sync_tabletop() -> void:
	if not is_instance_valid(tabletop) or logic.origin.is_empty(): return
	tile_rects = _layout_cards()
	tabletop.sync(logic,tile_rects,_draw_rect(),_base_rect(),profile.peek and not _learning(),profile.motion)

func _icon_button(name: String, rect: Rect2, callback: Callable, caption: String="", enabled: bool=true) -> Button:
	var button = _button(caption,rect,callback)
	button.shape="circle"
	button.symbol=name
	button.tooltip_text=s("return_harbor" if name=="back" else ("settings" if name=="gear" else name))
	button.disabled=not enabled
	button.add_theme_font_size_override("font_size",23)
	button.call_deferred("_update_skin")
	return button

func _build_hud() -> void:
	for child in painted.get_children():
		if child != celebration: child.queue_free()
	title_label=_label("",Rect2(128,_y(24),464,56),36);title_label.visible=false
	title_label.add_theme_font_override("font",font)
	stage_label=_label("",Rect2(128,_y(24),464,56),32)
	_icon_button("back",Rect2(22,_y(12),84,84),_finish_lesson if _learning() else _harbor)
	_icon_button("gear",Rect2(614,_y(12),84,84),_settings)
	score_label=_label("",Rect2(180,_y(112),360,58),36)
	chain_label=_label("",Rect2(184,_y(244),352,44),25)
	bank_label=_label("",Rect2(0,0,1,1),22);bank_label.visible=false
	status_label=_label("",Rect2(0,0,1,1),21);status_label.hide()
	goal_label=_label(s("clear_goal"),Rect2(40,_y(292),640,34),23,UI_SUBTLE)
	notice_label=_label("",Rect2(40,_y(292),640,36),23,INK)
	notice_label.hide()
	guide_label=null
	guide_back=null
	if _learning():
		score_label.hide()
		chain_label.hide()
		bank_label.visible=false
		status_label.hide()
		goal_label.hide()
		notice_label.hide()
		guide_back=ColorRect.new()
		guide_back.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var glaze:=ShaderMaterial.new()
		glaze.shader=preload("res://code/porcelain.gdshader")
		glaze.set_shader_parameter("clay",Color("f9edcf"))
		glaze.set_shader_parameter("radius",35.0)
		guide_back.material=glaze
		painted.add_child(guide_back)
		guide_label=_label("",Rect2(),27)
		guide_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var reserve: Rect2=_draw_rect()
	var base_area: Rect2=_base_rect()
	_button(s("draw"),Rect2(reserve.position+Vector2(-17,reserve.size.y+18),Vector2(reserve.size.x+34,82)),_draw_card,painted,true)
	# QA r3: 290 px wide, centred on the base card, clear of the draw button even on tall screens (zoom 1.2).
	tip_label=_label("",Rect2(base_area.get_center().x-145,base_area.end.y+17,290,54),27)
	wild_label=_label("",Rect2(base_area.position+Vector2(base_area.size.x-60,2),Vector2(60,40)),24)
	if _learning():
		_icon_button("undo",Rect2(66,_y(1100),88,120),_undo,s("undo"),false)
		_icon_button("hint",Rect2(218,_y(1100),88,120),_lesson_hint)
		_icon_button("retry",Rect2(370,_y(1100),88,120),_help,s("retry"))
		var skip = _button(s("lesson_exit"),Rect2(510,_y(1114),184,80),_finish_lesson)
		skip.shape="link"
		skip.call_deferred("_update_skin")
	else:
		_icon_button("undo",Rect2(90,_y(1100),88,120),_undo)
		_icon_button("hint",Rect2(316,_y(1100),88,120),_hint)
		_icon_button("retry",Rect2(542,_y(1100),88,120),_confirm_retry)
	_refresh()

func _guide_layout() -> void:
	if not _learning() or guide_label==null: return
	var phase: int=mini(lesson_step,6)
	var origins: Array=[Vector2(115,252),Vector2(178,252),Vector2(270,252),Vector2(118,252),Vector2(258,630),Vector2(80,488),Vector2(316,488)]
	var origin: Vector2=origins[phase]
	guide_rect=Rect2(origin.x,_y(origin.y),354,70)
	if phase==4: guide_rect.size=Vector2(204,108)
	guide_back.position=guide_rect.position
	guide_back.size=guide_rect.size
	guide_back.material.set_shader_parameter("extent",guide_rect.size)
	guide_label.position=guide_rect.position+Vector2(15,8)
	guide_label.size=guide_rect.size-Vector2(30,16)
	guide_label.text=s("lesson_short"+str(phase))
	guide_label.set_meta("intended_area", Rect2(guide_label.position,guide_label.size))
	_fit_label(guide_label)
	var target: int=_lesson_target()
	var target_rect: Rect2=tile_rects[target] if target>=0 else _draw_rect()
	guide_pointer=Vector2(target_rect.position.x+16,target_rect.position.y-10)
	painted.queue_redraw()

func _lesson_hint() -> void:
	if not _learning(): return
	highlight_time=1.5
	painted.queue_redraw()

func _begin(index: int) -> void:
	last_award = false
	round_seconds = 0
	draws_used = 0
	stage = index
	profile.stage = index
	var spec: Dictionary
	if stage == DAILY_STAGE:
		spec = daily.deal_for(DailyLog.key_for(_now()))
		daily_date = str(spec.date)
		profile.daily_date = daily_date
		daily_result = {}
	elif stage < 0:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var form: int = int(profile.get("form",0))
		var pack: Array = range(52)
		for i in range(51,0,-1):
			var j: int = rng.randi_range(0,i)
			var temp = pack[i]
			pack[i] = pack[j]
			pack[j] = temp
		var field: Array = []
		for i in shapes[form].points.size(): field.append(pack.pop_back())
		var head: Array = []
		if not profile.empty: head.append(pack.pop_back())
		pack.reverse()
		spec = {"shape":form,"field":field,"reserve":pack,"head":head,"empty":profile.empty,"seed":rng.seed}
	else: spec = voyage[stage]
	logic.begin(spec, shapes[int(spec.shape)])
	longest = 0
	tabletop.clear_motion()
	flights.clear()
	sparkles.clear()
	highlight = -1
	_close()
	if is_instance_valid(notice_label): _notice("")
	_refresh()
	_save()

func _refresh() -> void:
	if not is_instance_valid(score_label): return
	DisplayServer.window_set_title(s("title")+" · 1.0.0")
	var score_text: String = s("score") + "  " + str(logic.bank)
	if score_label.text!=score_text and profile.motion:
		score_label.pivot_offset=score_label.size/2
		var tween:=score_label.create_tween()
		tween.tween_property(score_label,"scale",Vector2.ONE*1.08,.08)
		tween.tween_property(score_label,"scale",Vector2.ONE,.14)
	score_label.text = score_text
	chain_label.text = s("r4_combo")%[logic.run,logic.run*logic.run]
	chain_label.visible=logic.run>=2 and not _learning()
	bank_label.text = s("bank") % (logic.run * logic.run)
	title_label.text=s("chapter0") if _learning() else (s("daily_title") if stage==DAILY_STAGE else (s("classic") if stage<0 else s("chapter"+str(stage/10))))
	stage_label.text=s("daily_title") if stage==DAILY_STAGE else (s("classic") if stage<0 else s("r4_stop") % harbor.ordinal(stage))
	if _learning():
		stage_label.text = s("lesson_progress") % mini(lesson_step+1,7)


	goal_label.text=s("chapter_tip0")
	goal_label.visible=notice_label.text.is_empty() and stage>=0 and harbor.ordinal(stage)<=3 and logic.run<2 and not _learning()
	bank_label.hide();status_label.hide();title_label.hide()
	status_label.text=""
	if logic.surface.is_empty():tip_label.text=s("any")
	else:
		var r: int=int(logic.surface.back())%13
		tip_label.text=s("pick")%[_rank(posmod(r-1,13)),_rank((r+1)%13)]
	tip_label.visible=_learning() or (stage>=0 and stage<10) or bool(profile.peek)
	wild_label.text="★×%d"%logic.wilds if logic.wilds>0 and not _learning() else ""
	_fit_line(tip_label)
	_sync_tabletop()
	_guide_layout()
	painted.queue_redraw()

	for child in painted.get_children():
		if child is Label and child.has_meta("intended_area"): _fit_label(child)

func _rank(index: int) -> String:
	return ["2","3","4","5","6","7","8","9","10","J","Q","K","A"][index]

func _notice(message: String) -> void:
	notice_label.text=message
	notice_label.visible=not message.is_empty() and not _learning()
	goal_label.visible=message.is_empty() and stage>=0 and harbor.ordinal(stage)<=3 and logic.run<2 and not _learning()
	status_label.visible=false

func _sound(kind: String, pitch: float = 1.0) -> void:
	if not profile.sound: return
	var player: AudioStreamPlayer = voices[voice % voices.size()]
	voice += 1
	player.stream = effects[kind]
	player.pitch_scale = pitch
	player.play()

func _input(event: InputEvent) -> void:
	preload("res://code/input_focus.gd").observe(event,get_tree())

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(modal): return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE: _draw_card()
		elif event.keycode == KEY_Z: _undo()
		elif event.keycode == KEY_H: _hint()
	if event is InputEventMouseMotion:
		var point_2d: Vector2 = (event.position-painted.position)/painted.scale
		var slot: int = tabletop.hit(point_2d)
		tabletop.hover_slot = slot if slot>=0 and logic.exposed(slot) else -1
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point_2d: Vector2 = (event.position-painted.position)/painted.scale
		if _draw_rect().grow(10).has_point(point_2d):
			_draw_card()
			return
		var slot: int = tabletop.hit(point_2d)
		if slot>=0: _pick(slot)

func _pick(index: int) -> void:
	if logic.outcome != 0: return
	if _learning() and index != _lesson_target():
		_notice(s("lesson_follow"))
		_sound("invalid")
		return
	if not logic.exposed(index):
		tabletop.reject(index)
		_notice(s("blocked"))
		_sound("invalid")
		return
	var card: int = int(logic.origin.field[index])
	var spot: Vector2 = tile_rects[index].position
	var previously_open: Array = []
	for i in logic.origin.field.size():
		if logic.exposed(i): previously_open.append(i)
	var used_wild: bool = false
	if not logic.play(index):
		used_wild = logic.play_wild(index)
	if not used_wild and logic.vanished & (1 << index) == 0:
		tabletop.reject(index)
		_notice(s("wrong"))
		_sound("invalid")
		highlight = index
		highlight_time = .5
		return
	tabletop.fly_card(index,logic.outcome==1 and not _learning())
	longest = maxi(longest, logic.run)
	_haptic(15)
	celebration.motion = profile.motion
	celebration.reduced_flash = profile.get("reduce_flash",false)
	celebration.size = Vector2(720,view_height)
	celebration.face = font
	celebration.praise_area = Rect2(32,_y(162),656,66)
	celebration.combo(logic.run,s("combo_praise"+str(1 if logic.run<5 else (2 if logic.run<8 else (3 if logic.run<11 else 4)))))
	for i in logic.origin.field.size():
		if logic.exposed(i) and i not in previously_open: reveal_glow[i] = .4
	if profile.motion:
		flights.append({"from":spot,"to":_base_rect().position,"age":0.0,"value":card})
		for i in 8:
			sparkles.append({"p":spot+Vector2(40,55),"v":Vector2.from_angle(float(i)*TAU/8)*70,"life":.65})
	pulse = 1.0 if profile.motion else 0.0
	_sound("pick", 1.0 + minf(logic.run,10)*.035)
	if logic.wild_earned: _notice(s("wild_earned"))
	elif used_wild: _notice(s("wild_used"))
	else: _notice((s("combo") % [logic.run,logic.run*logic.run]) if logic.run>=3 else "")
	highlight = -1
	_after_move()

func _draw_card() -> void:
	if _learning() and _lesson_target() != -1:
		_notice(s("lesson_follow"))
		_sound("invalid")
		return
	if logic.deal():
		draws_used += 1
		_haptic(15)
		tabletop.fly_draw(int(logic.surface.back()))
		_sound("draw")
		_notice("")
		highlight = -1
		_after_move()
	elif logic.outcome == 0: _notice(s("wild_hint") if logic.wild_ready() and logic.available().is_empty() else s("nodraw"))

func _after_move() -> void:
	_recount_chain()
	if _learning():
		lesson_step += 1
		_notice("")
		_refresh()
		if logic.outcome == 1:
			_sound("clear")
			call_deferred("_lesson_ending")
		_save()
		return
	_refresh()
	if logic.outcome == 1:
		if stage >= 0:
			var key: String = str(stage)
			profile.best[key] = maxi(int(profile.best.get(key,0)), logic.bank)
			last_award = _chapter_state(stage/10).grant(stage)
			selected_chapter = clampi(stage/10,0,3)
		elif stage == DAILY_STAGE:
			daily_result = daily.record_win(daily_date, logic.bank, _now(), _trial_offer())
		_sound("victory")
		_haptic(60)
		if not profile.motion: call_deferred("_celebrate_win")
	elif logic.outcome == -1: call_deferred("_ending")
	_save()

func _undo() -> void:
	if _learning(): return
	if logic.step_back():
		_recount_chain()
		tabletop.clear_motion()
		flights.clear()
		sparkles.clear()
		_sound("undo")
		_notice("")
		_close()
		_refresh()
		_save()

func _recount_chain() -> void:
	longest = logic.run
	for checkpoint in logic.rewind:
		longest = maxi(longest,int(checkpoint.run))

func _hint() -> void:
	if _learning(): return
	var options: Array = logic.available()
	if options.is_empty(): _notice(s("hintdraw") if not logic.reserve.is_empty() else (s("wild_hint") if logic.wild_ready() else s("nodraw")))
	else:
		highlight = int(options.front())
		highlight_time = 3.0
		_notice(s("hintpick"))
	painted.queue_redraw()

func _process(dt: float) -> void:
	elapsed += dt
	ambient.motion=profile.motion
	ambient.visible=screen_mode=="board"
	calendar_tick += dt
	if calendar_tick>=1:
		calendar_tick=0
		if screen_mode=="calendar" and is_instance_valid(modal) and DailyLog.key_for(modal.now)!=DailyLog.key_for(_now()): call_deferred("_daily_calendar")
	if screen_mode=="board" and not is_instance_valid(modal) and logic.outcome==0 and not application_in_background: round_seconds += dt
	bg.material.set_shader_parameter("motion_time",elapsed if profile.motion else 0.0)
	pulse = maxf(0,pulse-dt*4)
	if is_instance_valid(chain_label):
		chain_label.pivot_offset = chain_label.size/2
		chain_label.scale = Vector2.ONE*(1+pulse*.08)
	for key in reveal_glow.keys():
		reveal_glow[key] -= dt
		if reveal_glow[key]<=0: reveal_glow.erase(key)
	highlight_time = maxf(0,highlight_time-dt)
	for flight in flights: flight.age += dt
	flights = flights.filter(func(f): return f.age < .25)
	for part in sparkles:
		part.p += part.v * dt
		part.life -= dt
	sparkles = sparkles.filter(func(p): return p.life > 0)
	if profile.motion or not flights.is_empty() or highlight_time > 0: painted.queue_redraw()

func _paint() -> void:
	if profile.motion:
		for i in 2:
			var bird := Vector2(130+i*420+sin(elapsed*.18+i)*16,_y(155)+sin(elapsed*.34+i)*3)
			painted.draw_arc(bird+Vector2(-5,0),6,PI*1.15,PI*1.85,10,Color(.96,.97,.87,.65),1.6,true)
			painted.draw_arc(bird+Vector2(5,0),6,PI*1.15,PI*1.85,10,Color(.96,.97,.87,.65),1.6,true)
	var cap: float=_y(55)
	for center_x in [203.0,517.0]:
		var wave:=PackedVector2Array()
		for i in 21: wave.append(Vector2(center_x-15+i*1.5,cap+sin(i*PI/10)*2.7))
		painted.draw_polyline(wave,Color(INK,.7),1.8,true)
	if _learning():
		for i in 7:
			var center:=Vector2(282+i*26,_y(216))
			painted.draw_circle(center+Vector2(0,1.8),6.6,Color("8caa9d66"))
			painted.draw_circle(center,6.6,Color("fff2d4"))
			painted.draw_circle(center,4.8,Color("f27d56") if i==mini(lesson_step,6) else Color("f8eccf"))
		if guide_rect.has_area():
			var tail: PackedVector2Array=_guide_tail()
			painted.draw_colored_polygon(tail,Color("f9edcf"))
			painted.draw_polyline(tail,Color("f9edcf"),1.2,true)
	if not logic.reserve.is_empty():
		var counter: Vector2=_draw_rect().end+Vector2(-24,-19)
		HarborSkin.draw_on(painted,Rect2(counter-Vector2(18,18),Vector2(44,36)))
		_text(str(logic.reserve.size()),counter+Vector2(-7,7),25,UI_TEXT)
	if _learning() and _lesson_target()>=-1:
		var target: int=_lesson_target()
		var outline: PackedVector2Array=tabletop.polygon(target) if target>=0 else PackedVector2Array([_draw_rect().position,_draw_rect().position+Vector2(_draw_rect().size.x,0),_draw_rect().end,_draw_rect().position+Vector2(0,_draw_rect().size.y)])
		if outline.size()==4:
			var pulse_light: float=.88+sin(elapsed*4)*.12 if profile.motion else 1.0
			var point: Vector2=outline[0].lerp(outline[2],.66)
			outline=_rounded_contour(outline)
			painted.draw_polyline(outline,Color(1,.62,.32,.10*pulse_light),15,true)
			painted.draw_polyline(outline,Color(1,.54,.25,.55*pulse_light),8,true)
			painted.draw_polyline(outline,Color("ffe3ad"),3,true)
			var bob: float=sin(elapsed*3)*3 if profile.motion else 0.0
			painted.draw_texture_rect(HAND,Rect2(point-Vector2(32,30-bob),Vector2(154,154)),false)
	if highlight>=0 and highlight_time>0:
		var outline: PackedVector2Array=tabletop.polygon(highlight)
		if not outline.is_empty():
			outline.append(outline[0])
			painted.draw_polyline(outline,Color("f27d56"),3,true)
	for flight in tabletop.flights:
		if flight.trail.size()>1:
			painted.draw_polyline(PackedVector2Array(flight.trail),Color(1,.9,.65,.3),8,true)
	for part in sparkles: painted.draw_circle(part.p,5,Color(1,.85,.5,minf(1,part.life*2)))

func _guide_tail() -> PackedVector2Array:
	var a:=Vector2(clampf(guide_pointer.x,guide_rect.position.x+42,guide_rect.end.x-42),guide_rect.end.y-7)
	var b: Vector2=guide_pointer
	var gap: float=maxf(4,b.y-a.y)
	var c: Vector2=a+Vector2(-18,gap*.44)
	var d: Vector2=b+Vector2(-5,-gap*.32)
	if mini(lesson_step,6)==4:
		a.x=guide_rect.get_center().x
		c=a+Vector2(0,gap*.93)
		d=b+Vector2(126,-3)
	var left:=PackedVector2Array()
	var right:=PackedVector2Array()
	for j in 20:
		var t: float=j/20.0
		var center: Vector2=a.bezier_interpolate(c,d,b,t)
		var ahead: Vector2=a.bezier_interpolate(c,d,b,minf(1,t+.01))
		var direction: Vector2=(ahead-center).normalized()
		var normal:=Vector2(-direction.y,direction.x)
		var width: float=12*pow(1-t,1.25)
		left.append(center+normal*width)
		right.append(center-normal*width)
	left.append(b)
	right.reverse()
	left.append_array(right)
	return left

func _rounded_contour(corners: PackedVector2Array) -> PackedVector2Array:
	var path:=PackedVector2Array()
	var rx: float=8/corners[0].distance_to(corners[1])
	var ry: float=8/corners[0].distance_to(corners[3])
	var centers: Array=[Vector2(1-rx,ry),Vector2(1-rx,1-ry),Vector2(rx,1-ry),Vector2(rx,ry)]
	for corner in 4:
		for i in 9:
			var angle: float=-PI/2+corner*PI/2+i*PI/16
			var uv: Vector2=centers[corner]+Vector2(cos(angle)*rx,sin(angle)*ry)
			path.append(corners[0]*(1-uv.x)*(1-uv.y)+corners[1]*uv.x*(1-uv.y)+corners[2]*uv.x*uv.y+corners[3]*(1-uv.x)*uv.y)
	path.append(path[0])
	return path

func _text(text: String, pos: Vector2, size_px: int, color: Color) -> void:
	painted.draw_string(font,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,color)


func _panel(title: String, height: float) -> Control:
	_close()
	_board_chrome(false)
	modal = Control.new()
	modal.size = Vector2(720,view_height)
	painted.add_child(modal)
	var shade := ColorRect.new()
	shade.color = Color(.12,.30,.36,.28)
	shade.size = Vector2(720,view_height)
	modal.add_child(shade)
	var panel := Panel.new()
	panel.position = Vector2(44,(view_height-height)/2)
	panel.size = Vector2(632,height)
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	panel.draw.connect(func(): HarborSkin.draw_on(panel,Rect2(Vector2.ZERO,panel.size)))
	modal.add_child(panel)
	_label(title,Rect2(18,22,596,60),30,INK,panel).name="PanelTitle"
	return panel

# QA r4: a corner icon (close or share) sits at x 540-624, so the title keeps clear of both corners and stays on one line.
func _title_clear_of_corner(panel: Control) -> void:
	var title: Label=panel.get_node_or_null("PanelTitle")
	if title==null: return
	var area:=Rect2(100,22,432,60)
	title.set_meta("intended_area",area)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.clip_text=true
	_fit_line(title)
	title.position=area.position;title.size=area.size
	title.custom_minimum_size=Vector2.ZERO
	title.reset_size();title.position=area.position;title.size=area.size

func _panel_close(panel: Control, callback: Callable) -> Button:
	var item:=_button("",Rect2(panel.size.x-92,8,84,84),callback,panel)
	item.symbol="close";item.shape="circle";item.name="CloseIcon";item.tooltip_text=s("dismiss")
	item._update_skin()
	_title_clear_of_corner(panel)
	return item

func _list_row(caption: String, rect: Rect2, callback: Callable, parent: Control) -> Button:
	var item:=_button(caption,rect,callback,parent)
	item.shape="row";item.set_meta("list_row",true);item._update_skin()
	return item

func _board_chrome(visible_chrome: bool) -> void:
	for node in painted.get_children():
		if node is Label or node is BaseButton:node.modulate.a=1.0 if visible_chrome else 0.0
		if node is BaseButton:node.focus_mode=Control.FOCUS_ALL if visible_chrome else Control.FOCUS_NONE

func _close() -> void:
	_board_chrome(true)
	screen_mode = "board"
	if is_instance_valid(table_picture): table_picture.show()
	if is_instance_valid(tabletop): tabletop.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if is_instance_valid(modal):
		modal.queue_free()
	modal = null

func _help() -> void:
	if not _learning():
		held_round = logic
		held_longest = longest
	logic = Rules.new()
	logic.begin(lesson_data.spec,lesson_data.geometry)
	lesson_step = 0
	longest = 0
	tabletop.clear_motion()
	flights.clear()
	sparkles.clear()
	reveal_glow.clear()
	highlight = -1
	_close()
	_build_hud()
	_refresh()
	_save()

func _finish_lesson() -> void:
	if not _learning(): return
	logic = held_round
	held_round = null
	longest = held_longest
	lesson_step = -1
	profile.lesson_seen = true
	profile.help_seen = true
	tabletop.clear_motion()
	flights.clear()
	sparkles.clear()
	reveal_glow.clear()
	_close()
	_build_hud()
	_refresh()
	_save()
	if logic.outcome != 0: call_deferred("_ending")

func _lesson_ending() -> void:
	if not _learning() or logic.outcome != 1: return
	var panel: Control = _panel(s("lesson_won"),560)
	_label(s("lesson_summary"),Rect2(40,108,552,246),24,UI_TEXT,panel).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(s("lesson_resume"),Rect2(76,376,480,66),_finish_lesson,panel,true).grab_focus()
	_button(s("lesson_replay"),Rect2(156,468,320,58),_help,panel)

func _apply_locale() -> void:
	TranslationServer.set_locale(profile.language)
	font = BayLocale.face(profile.language)
	title_font = font

func _language() -> void:
	var panel := _panel(s("locale_title"), 824)
	screen_mode = "language"
	var options := BayLocale.choices()
	for i in options.size():
		var option: Dictionary = options[i]
		var code: String = option.id
		var caption: String = ("✓ " if profile.language == code else "") + option.name
		_button(caption,Rect2(42+(i%2)*282,110+int(i/2)*116,266,88),func(): _select_language(code),panel,profile.language==code)
	_panel_close(panel,_settings).grab_focus()

func _select_language(code: String) -> void:
	profile.language = BayLocale.normalize(code)
	_apply_locale()
	_close()
	_build_hud()
	_refresh()
	_save()
	_language()

func _settings() -> void:
	if screen_mode not in ["settings","language"]:settings_origin=screen_mode
	var panel: Control=_panel(s("settings"),view_height-16)
	screen_mode="settings"
	_panel_close(panel,_return_settings_origin).grab_focus()
	var scroll:=ScrollContainer.new()
	scroll.position=Vector2(30,98);scroll.size=Vector2(572,panel.size.y-142)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var list:=Control.new();list.custom_minimum_size=Vector2(552,1260);scroll.add_child(list)
	var language_name: String=""
	for option in BayLocale.choices():
		if option.id==profile.language:language_name=option.name
	_list_row(s("language")+" · "+language_name+" ›",Rect2(0,0,552,88),_language,list).name="LanguageRow"
	var top: float=88
	for group in [["r4_sound",["music","sound","haptics","motion","reduce_flash"]],["r4_gameplay",["peek","empty"]]]:
		top+=24
		var heading:=_label(s(group[0]),Rect2(0,top,552,36),26,UI_SUBTLE,list)
		heading.name="SettingsSection_"+group[0]
		heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		top+=44
		for key_value in group[1]:
			var key: String=key_value
			var text:=_label(s("r4_empty") if key=="empty" else s(key),Rect2(4,top,430,88),26,INK,list)
			text.autowrap_mode=TextServer.AUTOWRAP_OFF;text.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
			var toggle:=preload("res://code/harbor_toggle.gd").new()
			toggle.name="Toggle_"+key;toggle.position=Vector2(438,top);toggle.size=Vector2(106,88)
			toggle.button_pressed=bool(profile.get(key,false));toggle.tooltip_text=s(key)
			list.add_child(toggle)
			toggle.toggled.connect(func(value: bool):
				_sound("tick");profile[key]=value
				if key=="music":
					if profile.music and not application_in_background:music_player.play()
					else:music_player.stop()
				if key=="sound" and not profile.sound:
					for player in voices:player.stop()
				_save();_refresh();_sync_tabletop())
			top+=88
	top+=24
	var more:=_label(s("r4_more"),Rect2(0,top,552,36),26,UI_SUBTLE,list)
	more.name="SettingsSection_r4_more"
	more.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	top+=44
	for entry in [["help","HelpButton",_help],["share","ShareButton",_share],["review_action","ReviewButton",_feedback],["support_action","SupportButton",_support]]:
		var row:=_list_row(s(entry[0])+" ›",Rect2(0,top,552,88),entry[2],list);row.name=entry[1]
		row.add_theme_font_size_override("font_size",26);top+=88
	list.custom_minimum_size.y=top
	_label(s("version"),Rect2(30,panel.size.y-44,572,32),20,UI_SUBTLE,panel)

func _return_settings_origin() -> void:
	var destination: String = settings_origin
	_close()
	if destination=="harbor": _harbor()
	elif destination=="collection": _collection()
	elif destination=="shop": _shop()
	elif destination=="voyage": _map()
	elif logic.outcome!=0: _ending()

func _confirm_retry() -> void:
	var panel: Control = _panel(s("again"),340)
	_label(s("confirm"),Rect2(42,90,548,90),21,UI_TEXT,panel).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_close(panel,_back_from_retry)
	_button(s("yes"),Rect2(76,212,480,88),func():
		logic.retry()
		longest = 0
		tabletop.clear_motion()
		flights.clear()
		sparkles.clear()
		_close()
		_refresh()
		_save(),panel,true).grab_focus()

# QA 2026-11-29: cancelling "retry" from a win/loss panel used to leave a finished board with no panel.
func _now() -> int:
	return clock_override if clock_override > 0 else int(Time.get_unix_time_from_system())

# The garden trial is only offered once the paid theme really exists (store.json content_ready).
func _trial_offer() -> bool:
	for product in commerce.settings.products:
		if product.id == "garden_theme": return bool(product.get("content_ready", false))
	return false

func _back_from_retry() -> void:
	_close()
	if logic.outcome != 0 and not _learning(): _ending()

func _map(chapter: int=-1) -> void:
	if chapter>=0:selected_chapter=clampi(chapter,0,3)
	_close()
	screen_mode="voyage"
	var screen=preload("res://code/voyage_screen.gd").new()
	screen.face=font
	screen.words=words.get(profile.language,words.zh)
	screen.best=profile.best
	screen.route=harbor.settings.chapter_route+range(10,40)
	screen.chapter=selected_chapter
	screen.current_stage=stage
	screen.tall=view_height
	screen.motion=profile.motion
	screen.ui_clicked.connect(func():_sound("tick"))
	screen.home_requested.connect(_harbor)
	screen.chapter_requested.connect(_map)
	screen.stage_requested.connect(_start_stop)
	screen.daily_requested.connect(func():_start_stop(DAILY_STAGE))
	screen.classic_requested.connect(_free_menu)
	modal=screen
	painted.add_child(screen)
	table_picture.hide()
	tabletop.render_target_update_mode=SubViewport.UPDATE_DISABLED

func _start_stop(index: int) -> void:
	if not profile.lesson_seen:
		_begin(index)
		_help()
	else:_begin(index)

func _free_menu() -> void:
	var panel: Control = _panel(s("classic"),700)
	var names: Array = [s("form0"),s("form1"),s("form2"),s("form3")]
	for i in 4:
		var choice: int = i
		var option:=_button(names[i],Rect2(65,110+i*96,502,88),func():
			profile.form = choice
			_free_menu(),panel)
		option.selected=int(profile.get("form",0))==i;option._update_skin()
	_button(s("fresh"),Rect2(65,532,502,88),func(): _begin(-1),panel,true).grab_focus()
	_panel_close(panel,_map)

func _ending() -> void:
	var won: bool=logic.outcome==1
	var panel: Control=_panel(s("won" if won else "lost"),minf(550,view_height*.43))
	screen_mode="ending"
	_label(str(logic.bank),Rect2(44,92,544,100),78,INK,panel).name="ResultScore"
	_label(s("r4_longest")%longest,Rect2(30,198,572,52),26,UI_SUBTLE,panel)
	var chapter_state: RefCounted=_chapter_state(clampi(maxi(stage,0)/10,0,3))
	var can_build: bool=won and stage>=0 and stage<40 and chapter_state.built<3 and chapter_state.balance()>=int(chapter_state.settings.jobs[chapter_state.built].cost)
	var onward: Callable=func():
		if stage==39:_map()
		elif stage>=0:_begin(harbor.following(stage))
		else:_begin(-1)
	var build: Callable=func():selected_chapter=clampi(stage/10,0,3);_construction()
	var primary: Callable=(build if can_build else onward) if won else _undo
	var primary_key: String=("r4_go_build" if can_build else "next") if won else "undo"
	if won and stage==DAILY_STAGE:
		primary=_daily_calendar;primary_key="daily_calendar"
	var main:=_button(s(primary_key),Rect2(76,panel.size.y-194,480,96),primary,panel,true)
	main.name="ResultPrimary";main.grab_focus()
	var secondary:=_button(s("next") if can_build else s("return_harbor"),Rect2(126,panel.size.y-88,380,80),onward if can_build else _harbor,panel)
	secondary.shape="link";secondary.name="ResultSecondary";secondary._update_skin()
	if won:
		var share:=_button("",Rect2(540,8,84,84),_share,panel)
		share.symbol="share";share.shape="circle";share.tooltip_text=s("share");share.name="ResultShare";share._update_skin()
		_title_clear_of_corner(panel)
	if won and stage>=0 and stage<40:
		var capsule:=Control.new()
		capsule.position=Vector2(280,_y(172));capsule.size=Vector2(160,64);capsule.mouse_filter=Control.MOUSE_FILTER_IGNORE
		capsule.draw.connect(func():HarborSkin.draw_on(capsule,Rect2(Vector2.ZERO,capsule.size)))
		modal.add_child(capsule)
		var balance:=_label("★ %d"%chapter_state.balance(),Rect2(280,_y(172),160,64),28,INK,modal)
		balance.name="ResultStarBalance"
		if last_award:
			var star:=_label("+1 ★",Rect2(280,panel.position.y+220,160,52),32,INK,modal)
			star.name="StarFlight"
			if profile.motion:
				var tween:=star.create_tween()
				tween.tween_property(star,"position",Vector2(280,_y(172)),.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tween.parallel().tween_property(star,"modulate:a",0.0,.65)
				tween.tween_callback(star.queue_free)
			else:star.queue_free()

func _harbor(previous: int = -1) -> void:
	selected_chapter=_progress_chapter()
	_open_harbor_screen("home")
	if previous >= 0: modal.reveal(previous)
	_maybe_review()

func _collection() -> void:
	_open_harbor_screen("collection")

func _open_harbor_screen(mode: String) -> void:
	_close()
	screen_mode = "harbor" if mode == "home" else mode
	var screen := HarborScreen.new()
	screen.face_font = font
	screen.text = words.get(profile.language, words.zh)
	screen.state = _chapter_state(selected_chapter)
	screen.chapter_index = selected_chapter
	screen.decorations = daily.rewards.duplicate()
	screen.tall = view_height
	screen.mode = mode
	screen.motion = profile.motion
	screen.shell_selected = shell_active
	screen.products = commerce.catalog()
	screen.best = profile.best
	screen.resume_stage = stage
	screen.mid_round = logic.outcome == 0 and not logic.rewind.is_empty()
	screen.resume_requested.connect(_harbor_resume)
	screen.play_requested.connect(_harbor_play)
	screen.voyage_requested.connect(_map)
	screen.build_requested.connect(_build_site)
	screen.collection_requested.connect(_collection)
	screen.home_requested.connect(_harbor)
	screen.appearance_requested.connect(_set_card_back)
	screen.shop_requested.connect(_shop)
	screen.ui_clicked.connect(func(): _sound("tick"))
	screen.purchase_requested.connect(_request_purchase)
	screen.restore_requested.connect(_restore_purchases)
	screen.settings_requested.connect(_settings)
	screen.daily_requested.connect(_daily_calendar)
	screen.share_requested.connect(_share)
	screen.chapter_requested.connect(_select_chapter)
	screen.construction_requested.connect(_construction)
	screen.set_meta("shells",daily.shells)
	screen.set_meta("claimable",not daily.key_for(_now()) in daily.visits)
	screen.rules_requested.connect(_home_rules)
	modal = screen
	painted.add_child(screen)
	table_picture.hide()
	tabletop.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_save()

func _construction() -> void:
	_open_harbor_screen("construction")

func _home_rules() -> void:
	var panel:=_panel(s("home_rules"),590)
	screen_mode="home_rules"
	var explanation:=_label(s("star_rule") if selected_chapter==0 else s("chapter_job_desc_%d"%selected_chapter),Rect2(44,106,544,190),26,UI_TEXT,panel)
	explanation.size=Vector2(544,190)
	for i in 4:
		var index: int=i
		var tab:=_button(s("chapter_tab")%(i+1),Rect2(30+i*146,428,134,88),func():_select_chapter(index),panel)
		tab.selected=i==selected_chapter;tab._update_skin()
	_panel_close(panel,_construction).grab_focus()

func _build_site(expected: int) -> void:
	if not _chapter_state(selected_chapter).build(expected): return
	_save()
	_sound("build")
	if screen_mode=="construction":
		_construction()
		modal.reveal(expected)
	else:_harbor(expected)

func _harbor_resume() -> void:
	_close()
	_refresh()
	if logic.outcome != 0: _ending()

func _harbor_play() -> void:
	if not profile.lesson_seen:
		_help()
		return
	if logic.outcome == 0 and not logic.rewind.is_empty():
		_harbor_resume()
	else:
		var target: int = _chapter_state(selected_chapter).next_stage(profile.best)
		if target>=40: _map()
		else: _begin(target)

func _set_card_back(active: bool) -> void:
	shell_active = active
	profile.card_back = "shell" if active else "compass"
	tabletop.set_shell_back(active)
	_save()
	_collection()
	_notice(s("shell_on") if active else s("compass_on"))

func _shop() -> void:
	if not commerce.catalog_requested: commerce.load_products()
	_open_harbor_screen("shop")

func _request_purchase(product_id: String) -> void:
	var result: Dictionary=commerce.purchase(product_id)
	if screen_mode=="shop" and is_instance_valid(modal):
		modal.restore_label.text=s("shop_purchase_waiting") if result.status=="started" else s("shop_no_payment")

func _restore_purchases() -> void:
	var result: Dictionary = commerce.restore_purchases()
	if result.status == "not_configured" and is_instance_valid(modal) and screen_mode == "shop":
		modal.restore_status()

func _shop_message(key: String) -> void:
	if screen_mode=="shop" and is_instance_valid(modal) and is_instance_valid(modal.restore_label): modal.restore_label.text=s(key)

func _on_products_loaded(_products: Array) -> void:
	# Reopen the shop so buttons pick up StoreKit's localized prices.
	if screen_mode=="shop" and is_instance_valid(modal): _open_harbor_screen("shop")

# Delivery happens once per verified StoreKit transaction; the id is saved with the reward in the same write.
func _on_purchase_succeeded(product_id: String, transaction: Dictionary) -> void:
	if not profile.get("tips") is Dictionary: profile.tips={}
	if not profile.get("receipts") is Array: profile.receipts=[]
	var receipt: String=str(transaction.get("transaction_id",""))
	if not receipt.is_empty() and receipt in profile.receipts:
		if commerce.play != null and _save(): commerce.play.finish(receipt)
		return
	var reward: String=""
	for product in commerce.settings.products:
		if product.id==product_id: reward=str(product.get("reward",""))
	if not reward in TIP_REWARDS: return
	profile.tips[reward]=int(profile.tips.get(reward,0))+1
	if not receipt.is_empty():
		profile.receipts.append(receipt)
		profile.receipts=profile.receipts.slice(maxi(profile.receipts.size()-RECEIPT_CAP,0))
	if commerce.play != null:
		if not _save():
			profile.tips[reward] -= 1
			profile.receipts.erase(receipt)
			_notice(s("save_failed"))
			return
		commerce.play.finish(receipt)
	else:
		_save()
	_shop_message("shop_thanks_"+reward)
	_notice(s("shop_thanks_"+reward))

func _on_purchase_status(product_id: String, key: String) -> void:
	_shop_message(key)

func _on_restored(result: Dictionary) -> void:
	if str(result.get("status",""))=="not_configured": return
	_shop_message("shop_restore_done" if not result.get("entitlements",[]).is_empty() else "shop_restore_nothing")

func _save() -> bool:
	profile.harbor = harbor.archive()
	profile.chapters = {}
	for i in 3: profile.chapters[str(i+1)] = later_chapters[i].archive()
	profile.daily = daily.archive()
	profile.review = review_policy.archive()
	var round_to_save: RefCounted = held_round if _learning() else logic
	var data: Dictionary = {"preferences":profile,"round":round_to_save.archive(),"longest":held_longest if _learning() else longest}
	var file := FileAccess.open(save_path+".tmp",FileAccess.WRITE)
	if file == null:
		push_warning("Lantern Bay save failed: %s" % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	var moved: Error = DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path+".tmp"),ProjectSettings.globalize_path(save_path))
	if moved != OK: push_warning("Lantern Bay save rename failed: %s" % moved)
	return moved == OK

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		application_in_background = true
		if is_instance_valid(music_player): music_player.stream_paused = true
		for player in voices:
			if is_instance_valid(player): player.stop()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		application_in_background = false
		if is_instance_valid(music_player):
			music_player.stream_paused = not profile.music
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_instance_valid(painted): _save()

func _haptic(milliseconds: int) -> void:
	if profile.get("haptics",true) and not application_in_background:
		Input.vibrate_handheld(milliseconds)

func _celebrate_win() -> void:
	if logic.outcome!=1 or screen_mode!="board" or is_instance_valid(modal): return
	celebration.size=Vector2(720,view_height)
	celebration.face=font
	celebration.praise_area=Rect2(32,_y(162),656,66)
	celebration.motion=profile.motion
	celebration.reduced_flash=profile.get("reduce_flash",false)
	painted.move_child(celebration,painted.get_child_count()-1)
	celebration.win(s("victory_praise"),last_award)

func _daily_calendar() -> void:
	if screen_mode!="calendar": calendar_origin=screen_mode
	_close()
	screen_mode="calendar"
	_board_chrome(false)
	var screen := DailyScreen.new()
	screen.face=font
	screen.words=words.get(profile.language,words.zh)
	screen.logbook=daily
	screen.now=_now()
	screen.tall=view_height
	screen.ui_clicked.connect(func(): _sound("tick"))
	screen.close_requested.connect(_return_calendar_origin)
	screen.play_requested.connect(func(): _begin(DAILY_STAGE))
	screen.claim_requested.connect(_claim_daily)
	modal=screen
	painted.add_child(screen)

func _return_calendar_origin() -> void:
	var origin: String=calendar_origin
	_close()
	if origin=="harbor": _harbor()
	elif origin=="collection": _collection()
	elif origin=="shop": _shop()
	elif origin=="voyage": _map()
	elif logic.outcome!=0:_ending()

func _claim_daily() -> void:
	var before: Dictionary=daily.archive()
	var result: Dictionary=daily.claim_visit(_now())
	if result.status=="claimed":
		if not _save():
			daily.restore(before)
			_notice(s("save_failed"))
			return
		_sound("build")
		_haptic(30)
	_daily_calendar()

func _progress_chapter() -> int:
	for i in 40:
		if not profile.best.has(str(i)): return i/10
	return 3

func _share() -> void:
	if share_busy:return
	share_busy=true
	share_origin=screen_mode
	share_exporter=preload("res://code/share_card.gd").new()
	share_exporter.face=font
	share_exporter.share_url=str(commerce.settings.get("share_url",""))
	# QA r3: the card shows the player's progress chapter, not the chapter last browsed on the voyage map.
	var progress_chapter: int=_progress_chapter()
	share_exporter.background=load("res://assets/harbor/stage-%d.png"%harbor.built) if progress_chapter==0 else load("res://assets/expansion/chapter-%d-base.png"%(progress_chapter+1))
	share_exporter.words=words.get(profile.language,words.zh)
	var home_card: bool=screen_mode in ["harbor","collection","shop"] or (screen_mode=="settings" and settings_origin in ["harbor","collection","shop"])
	share_exporter.stats={"stage":harbor.ordinal(stage) if stage>=0 else 0,"score":logic.bank,"longest":longest,"seconds":int(round_seconds),"draws":draws_used,"kind":"harbor" if home_card else "round","wins":profile.best.size(),"buildings":harbor.built+later_chapters[0].built+later_chapters[1].built+later_chapters[2].built,"chapter":progress_chapter+1,"shells":daily.shells}
	add_child(share_exporter)
	share_exporter.completed.connect(_share_prepared,CONNECT_ONE_SHOT)
	share_exporter.export_card()

func _share_prepared(path: String) -> void:
	share_path=path
	if OS.has_feature("web") and not path.is_empty():
		web_share=preload("res://code/web_share.gd").new()
		web_share.closed.connect(_share_cleanup)
		web_share.present(FileAccess.get_file_as_bytes(path),words.get(profile.language,words.zh),_share_summary())
		return
	var panel: Control=_panel(s("share"),1050)
	screen_mode="share"
	if not path.is_empty():
		var picture:=TextureRect.new()
		picture.name="SharePreview"
		# Claude 2026-11-30: expand_mode must be set before size, or the rect is clamped
		# to the 1080x1350 texture and the preview spills over the panel and its buttons.
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture=ImageTexture.create_from_image(Image.load_from_file(path))
		picture.position=Vector2(105,100)
		picture.size=Vector2(422,528)
		panel.add_child(picture)
	var summary:=_label(_share_summary(),Rect2(40,640,552,64),28,UI_TEXT,panel)
	summary.size=Vector2(552,64)
	summary.name="ShareSummary"
	share_status=_label(s("share_ready") if not path.is_empty() else s("share_failed"),Rect2(40,710,552,58),23,UI_TEXT,panel)
	var native_ready: bool=Engine.has_singleton("SharePlugin") or Engine.has_singleton("LanternNative")
	var action: Button=_button(s("share_send") if OS.get_name()=="iOS" else s("share_save"),Rect2(60,780,512,82),_send_share,panel,true)
	action.disabled=path.is_empty() or (OS.get_name()=="iOS" and not native_ready)
	if OS.get_name()=="iOS" and not native_ready:share_status.text=s("share_native_unavailable")
	_panel_close(panel,_return_share)

func _send_share() -> void:
	if share_path.is_empty():return
	if Engine.has_singleton("SharePlugin"):
		var adapter: Object=Engine.get_singleton("SharePlugin")
		var completed_handler: Callable=_native_share_completed if adapter.has_signal("share_canceled") else _native_share_presented
		for entry in [["share_completed",completed_handler],["share_canceled",_native_share_cancelled],["share_failed",_native_share_failed]]:
			var signal_name: String=entry[0]
			var handler: Callable=entry[1]
			if adapter.has_signal(signal_name) and not adapter.is_connected(signal_name,handler):adapter.connect(signal_name,handler)
		var error: Variant=adapter.call("share",{"title":s("title"),"subject":s("title"),"content":str(commerce.settings.get("share_url","")),"mime_type":"image/png","file_path":ProjectSettings.globalize_path(share_path)})
		if error is int and error!=OK:share_status.text=s("share_failed")
		return
	if Engine.has_singleton("LanternNative"):
		var adapter: Object=Engine.get_singleton("LanternNative")
		if adapter.has_method("share_image"):
			adapter.call("share_image",ProjectSettings.globalize_path(share_path))
			share_status.text=s("share_waiting")
			return
	if OS.get_name()=="iOS":share_status.text=s("share_native_unavailable");return
	var dialog:=FileDialog.new()
	dialog.use_native_dialog=true
	dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE
	dialog.access=FileDialog.ACCESS_FILESYSTEM
	dialog.current_file="lantern-bay.png"
	dialog.filters=PackedStringArray(["*.png ; PNG"])
	add_child(dialog)
	dialog.file_selected.connect(func(destination: String):
		var result: Error=Image.load_from_file(share_path).save_png(destination)
		if is_instance_valid(share_status):share_status.text=s("share_saved") if result==OK else s("share_failed")
		dialog.queue_free())
	dialog.canceled.connect(func():
		if is_instance_valid(share_status):share_status.text=s("share_cancelled")
		dialog.queue_free())
	dialog.popup_centered_ratio(.75)

func _native_share_presented() -> void:
	if is_instance_valid(share_status):share_status.text=s("share_waiting")

func _native_share_completed(_activity: String="") -> void:
	if is_instance_valid(share_status):share_status.text=s("share_sent")
func _native_share_cancelled() -> void:
	if is_instance_valid(share_status):share_status.text=s("share_cancelled")
func _native_share_failed(_error: String="") -> void:
	if is_instance_valid(share_status):share_status.text=s("share_failed")

func _share_cleanup() -> void:
	share_busy=false
	if is_instance_valid(share_exporter):share_exporter.queue_free()
	share_exporter=null

func _return_share() -> void:
	var origin: String=share_origin
	_share_cleanup()
	_close()
	if origin=="harbor":_harbor()
	elif origin=="collection":_collection()
	elif origin=="shop":_shop()
	elif origin=="voyage":_map()
	elif origin=="settings":
		screen_mode="settings"
		_settings()
	elif logic.outcome!=0:_ending()

func _share_summary() -> String:
	if not is_instance_valid(share_exporter):return ""
	var stats: Dictionary=share_exporter.stats
	if stats.get("kind","")=="harbor":return s("share_summary_harbor")%[stats.wins,stats.buildings]
	return s("share_summary_round")%[stats.score,stats.longest]

func _open_external_link(url: String) -> void:
	if external_link_handler.is_valid():external_link_handler.call(url)
	else:OS.shell_open(url)

func _support() -> void:
	_open_external_link("https://256btc.com/support/")

func _feedback() -> void:
	var url: String=str(commerce.settings.get("review_url",""))
	if bool(commerce.settings.get("store_public",false)) and (url.begins_with("https://apps.apple.com/") or url.begins_with("https://www.taptap.io/") or url=="https://play.google.com/store/apps/details?id=com.laura.lanternbay"):
		_open_external_link(url)
		return
	var origin: String=screen_mode
	var panel: Control=_panel(s("review_action"),490)
	screen_mode="feedback"
	var explanation: Label=_label(s("review_preview"),Rect2(44,110,544,220),24,UI_TEXT,panel)
	explanation.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	explanation.size=Vector2(544,220)
	explanation.name="ReviewExplanation"
	_panel_close(panel,func():
		_close()
		if origin=="settings":
			screen_mode="settings"
			_settings()
		else:_harbor())

func _chapter_state(index: int) -> RefCounted:
	return harbor if index<=0 else later_chapters[clampi(index,1,3)-1]

func _select_chapter(index: int) -> void:
	selected_chapter=clampi(index,0,3)
	_construction()

func _maybe_review() -> void:
	if screen_mode!="harbor" or application_in_background or logic.outcome!=1: return
	if not review_policy.eligible(_now(),profile.best.size(),harbor.built>0,profile.best.size()>=40): return
	# The native adapter must explicitly report support; never fake a system prompt. Apple decides whether the
	# sheet appears (never in TestFlight), so this only asks; it is not gated on store_public any more.
	var adapter: Object=_review_adapter()
	if adapter==null: return
	review_policy.mark_requested(_now())
	if _save(): adapter.call("launch_review_flow" if adapter.has_method("launch_review_flow") else "request_review")

func _review_adapter() -> Object:
	for name in ["InappReviewPlugin","LanternNative"]:
		if Engine.has_singleton(name):
			var adapter: Object=Engine.get_singleton(name)
			if adapter.has_method("launch_review_flow") or adapter.has_method("request_review"): return adapter
	return null
