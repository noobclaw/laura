extends Control
signal ui_clicked
signal close_requested
signal play_requested
signal claim_requested
const PaperSkin = preload("res://code/harbor_skin.gd")
const ButtonSkin = preload("res://code/harbor_button.gd")
var face: Font
var words: Dictionary
var logbook: RefCounted
var now: int
var tall: float = 1280
var controls: Dictionary = {}

func s(key: String) -> String: return str(words.get(key,key))

func label(value: String, rect: Rect2, pixels: int = 24) -> Label:
	var item := Label.new()
	item.text=value
	item.position=rect.position
	item.size=rect.size
	item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_override("font",face)
	while pixels>18 and face.get_multiline_string_size(value,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,pixels).y>rect.size.y: pixels-=1
	item.add_theme_font_size_override("font_size",pixels)
	item.add_theme_color_override("font_color",Color("1d5260"))
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(item)
	while pixels>18 and item.get_minimum_size().y>rect.size.y:
		pixels-=1
		item.add_theme_font_size_override("font_size",pixels)
	item.size=rect.size
	return item

func button(id: String, caption: String, rect: Rect2, callback: Callable, primary: bool = false) -> void:
	var item := ButtonSkin.new()
	item.text=caption
	item.caption=caption
	item.face_font=face
	item.add_theme_font_size_override("font_size",26)
	item.primary=primary
	item.position=rect.position
	item.size=rect.size
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		item.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		item.add_theme_color_override("font_"+state+"_color",Color.TRANSPARENT)
	item.add_theme_color_override("font_color",Color.TRANSPARENT)
	item.pressed.connect(func(): ui_clicked.emit(); callback.call())
	add_child(item)
	controls[id]=item

func _ready() -> void:
	size=Vector2(720,tall)
	mouse_filter=Control.MOUSE_FILTER_STOP
	queue_redraw()
	label(s("daily_calendar"),Rect2(40,50,640,60),34)
	label(s("daily_calendar_rule"),Rect2(60,120,600,96),23)
	var date: Dictionary = Time.get_datetime_dict_from_unix_time(now)
	label("%04d · %02d · UTC" % [date.year,date.month],Rect2(70,234,580,50),29)
	var start: String = "%04d-%02d-01" % [date.year,date.month]
	for i in 7:
		label(s("daily_weekdays").split("|")[i],Rect2(55+i*88,286,82,28),18)
	var first: int = logbook.unix_for(start)
	var weekday: int = int(Time.get_datetime_dict_from_unix_time(first).weekday)
	for i in 42:
		var day: int = i-weekday+1
		var key: String = logbook.key_for(first+(day-1)*86400)
		if int(Time.get_datetime_dict_from_unix_time(first+(day-1)*86400).month)!=int(date.month): continue
		var pos := Vector2(55+(i%7)*88,318+int(i/7)*58)
		var mark: String = "✓" if key in logbook.visits else ("·" if key in logbook.done else "")
		var item := label(str(day)+mark,Rect2(pos,Vector2(82,52)),23)
		if key==logbook.key_for(now): item.add_theme_color_override("font_color",Color("d46647"))
	label(s("daily_streak") % logbook.current_streak(now),Rect2(40,688,640,48),29)
	label(s("daily_shells") % logbook.shells,Rect2(40,902,640,46),25)
	button("claim",s("daily_claimed") if logbook.key_for(now) in logbook.visits else s("daily_claim"),Rect2(110,tall-318,500,82),func(): claim_requested.emit(),true)
	controls.claim.disabled = logbook.key_for(now) in logbook.visits
	for i in logbook.MILESTONES.size():
		var entry: Array = logbook.MILESTONES[i]
		var owned: bool = str(entry[1]) in logbook.rewards
		var art:=TextureRect.new()
		art.texture=load("res://assets/expansion/"+str(entry[1])+".png")
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.position=Vector2(62+(i%2)*306,752+int(i/2)*72)
		art.size=Vector2(70,70)
		art.modulate.a=1.0 if owned else .6
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(art)
		label(("✓ " if owned else "")+s(str(entry[1])),Rect2(134+(i%2)*306,752+int(i/2)*72,214,46),23)
		label(str(entry[0]),Rect2(58+(i%2)*306,798+int(i/2)*72,296,26),18)
	button("play",s("daily_title")+("  ✓" if logbook.done_today(now) else ""),Rect2(110,tall-220,500,82),func(): play_requested.emit(),true)
	button("close",s("dismiss"),Rect2(110,tall-122,500,82),func(): close_requested.emit())

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(.15,.4,.45,.3))
	PaperSkin.draw_on(self,Rect2(28,24,664,tall-48))
	for i in 42: PaperSkin.draw_on(self,Rect2(55+(i%7)*88,318+int(i/7)*58,82,52))
