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
var calendar_cells: Array[Rect2] = []
var milestone_rects: Array[Rect2] = []
var calendar_rows: int = 0
var timezone_bias_minutes: int = 100000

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

# Presentation only: the daily ledger and its date keys remain UTC.
func reset_clock() -> String:
	var bias: int=timezone_bias_minutes if timezone_bias_minutes!=100000 else int(Time.get_time_zone_from_system().bias)
	var minute: int=posmod(bias,1440)
	return "%02d:%02d"%[int(minute/60),minute%60]

func _ready() -> void:
	size=Vector2(720,tall)
	mouse_filter=Control.MOUSE_FILTER_STOP
	label(s("daily_calendar"),Rect2(40,44,640,60),34)
	label(s("daily_rule_local")%reset_clock(),Rect2(60,112,600,98),24)
	var date: Dictionary=Time.get_datetime_dict_from_unix_time(now)
	label("%04d · %02d"%[date.year,date.month],Rect2(70,218,580,46),29)
	var first: int=logbook.unix_for("%04d-%02d-01"%[date.year,date.month])
	var next_month: int=logbook.unix_for("%04d-%02d-01"%[date.year+1 if date.month==12 else date.year,1 if date.month==12 else date.month+1])
	var days: int=int((next_month-first)/86400)
	var weekday: int=int(Time.get_datetime_dict_from_unix_time(first).weekday)
	calendar_rows=ceili(float(weekday+days)/7)
	var extra: float=maxf(0,tall-1280)
	var row_height: float=56+extra*.55/calendar_rows
	for i in 7:label(s("daily_weekdays").split("|")[i],Rect2(55+i*88,272,82,30),22)
	for day in range(1,days+1):
		var index: int=weekday+day-1
		var key: String=logbook.key_for(first+(day-1)*86400)
		var rect:=Rect2(55+(index%7)*88,310+int(index/7)*row_height,82,row_height-5)
		calendar_cells.append(rect)
		var mark: String="✓" if key in logbook.visits else ("·" if key in logbook.done else "")
		var item:=label(str(day)+mark,rect,25)
		if key==logbook.key_for(now):item.add_theme_color_override("font_color",Color("bd5337"))
	var streak_top: float=310+calendar_rows*row_height+14
	label(s("daily_streak")%logbook.current_streak(now),Rect2(40,streak_top,640,48),29)
	var milestone_top: float=streak_top+62
	var milestone_height: float=172+extra*.45
	for i in logbook.MILESTONES.size():
		var entry: Array=logbook.MILESTONES[i]
		var owned: bool=str(entry[1]) in logbook.rewards
		var card:=Rect2(52+i*158,milestone_top,142,milestone_height)
		milestone_rects.append(card)
		var art:=TextureRect.new()
		art.texture=load("res://assets/expansion/"+str(entry[1])+".png")
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.position=card.position+Vector2(35,9)
		art.size=Vector2(72,72+extra*.22)
		art.modulate.a=1.0 if owned else .65
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(art)
		label(("✓ " if owned else "")+s(str(entry[1])),Rect2(card.position+Vector2(4,milestone_height-86),Vector2(134,50)),22)
		label(s("daily_milestone_day")%int(entry[0]),Rect2(card.position+Vector2(4,milestone_height-37),Vector2(134,32)),24)
	var shells_top: float=milestone_top+milestone_height+12
	label(s("daily_shells")%logbook.shells,Rect2(40,shells_top,640,44),25)
	var actions_top: float=shells_top+58
	var claimable: bool=not logbook.key_for(now) in logbook.visits
	button("claim",s("daily_claim") if claimable else s("daily_claimed"),Rect2(110,actions_top,500,82),func():claim_requested.emit(),claimable)
	controls.claim.disabled=not claimable
	button("play",s("daily_title")+("  ✓" if logbook.done_today(now) else ""),Rect2(110,actions_top+92,500,82),func():play_requested.emit(),not claimable)
	button("close",s("dismiss"),Rect2(110,actions_top+184,500,82),func():close_requested.emit())
	if claimable:controls.claim.grab_focus()
	else:controls.play.grab_focus()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(.15,.4,.45,.3))
	PaperSkin.draw_on(self,Rect2(28,24,664,tall-48))
	for rect in calendar_cells:PaperSkin.draw_on(self,rect)
	for rect in milestone_rects:PaperSkin.draw_on(self,rect)
