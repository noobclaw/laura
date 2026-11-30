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

var panel_rect: Rect2
var week_keys: Array=[]
var info_open: bool=false
func _ready() -> void:
	size=Vector2(720,tall);mouse_filter=Control.MOUSE_FILTER_STOP
	var height: float=minf(740,tall*.58)
	panel_rect=Rect2(28,(tall-height)/2,664,height)
	var top: float=panel_rect.position.y
	label(s("daily_calendar"),Rect2(50,top+22,430,60),34)
	var badge:=preload("res://code/shell_badge.gd").new()
	badge.amount=logbook.shells;badge.face=face;badge.position=Vector2(466,top+32);badge.size=Vector2(116,48);add_child(badge)
	button("close","",Rect2(594,top+8,88,88),func():close_requested.emit())
	controls.close.symbol="close";controls.close.shape="circle";controls.close._update_skin()
	label(s("r4_daily_note"),Rect2(62,top+104,512,44),24)
	button("info","",Rect2(594,top+86,88,88),func():
		info_open=not info_open
		controls.info.tooltip_text=s("daily_rule_local")%reset_clock()
		var line: Label=get_node("DailyInfo")
		line.visible=info_open)
	controls.info.symbol="info";controls.info.shape="circle";controls.info._update_skin()
	var info:=label(s("daily_rule_local")%reset_clock(),Rect2(46,top+height-174,628,42),22)
	info.name="DailyInfo";info.hide()
	var date: Dictionary=Time.get_datetime_dict_from_unix_time(now)
	var today: int=logbook.unix_for(logbook.key_for(now))
	var first: int=today-int(date.weekday)*86400
	calendar_rows=1
	for i in 7:
		var key: String=logbook.key_for(first+i*86400)
		week_keys.append(key)
		var rect:=Rect2(48+i*90,top+190,84,116)
		calendar_cells.append(rect)
		label(s("daily_weekdays").split("|")[i],Rect2(rect.position+Vector2(0,8),Vector2(84,32)),22)
		label("✓" if key in logbook.visits else str(Time.get_datetime_dict_from_unix_time(first+i*86400).day),Rect2(rect.position+Vector2(0,48),Vector2(84,56)),30).add_theme_color_override("font_color",Color("bb573c") if key==logbook.key_for(now) else (Color("1d526066") if key>logbook.key_for(now) else Color("1d5260")))
	label(s("daily_streak")%logbook.current_streak(now),Rect2(50,top+336,620,44),26)
	for i in logbook.MILESTONES.size():
		var entry: Array=logbook.MILESTONES[i]
		var at:=Vector2(140+i*158,top+408)
		milestone_rects.append(Rect2(at-Vector2(34,20),Vector2(68,100)))
		var art:=TextureRect.new()
		art.texture=load("res://assets/expansion/"+str(entry[1])+".png")
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.position=at-Vector2(30,20);art.size=Vector2(60,60);art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		art.modulate.a=1 if str(entry[1]) in logbook.rewards else .65;add_child(art)
		label(str(entry[0]),Rect2(at+Vector2(-34,54),Vector2(68,34)),24)
	var claimable: bool=not logbook.key_for(now) in logbook.visits
	button("action",s("daily_claim") if claimable else s("r4_daily_play"),Rect2(90,top+height-116,540,88),func():
		if claimable:claim_requested.emit()
		else:play_requested.emit(),true)
	controls.action.grab_focus()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(.15,.4,.45,.3))
	PaperSkin.draw_on(self,panel_rect)
	for i in calendar_cells.size():
		var rect: Rect2=calendar_cells[i]
		PaperSkin.draw_on(self,rect,Color(1,1,1,.5) if week_keys[i]>logbook.key_for(now) else Color.WHITE)
		if week_keys[i]==logbook.key_for(now):draw_rect(rect.grow(-2),Color("dc8d62"),false,3)
	var left:=Vector2(66,panel_rect.position.y+442)
	var right:=Vector2(642,left.y)
	draw_line(left,right,Color("b1c2b2"),8,true)
	var streak: int=logbook.current_streak(now)
	var days: Array=[0,3,7,14,30]
	var nodes: Array=[66.0,140.0,298.0,456.0,614.0]
	var marker_x: float=614
	for i in range(1,days.size()):
		if streak<=days[i]:
			marker_x=lerpf(nodes[i-1],nodes[i],clampf(float(streak-days[i-1])/float(days[i]-days[i-1]),0,1));break
	draw_line(left,Vector2(marker_x,left.y),Color("3b7b77"),8,true)
	draw_circle(Vector2(marker_x,left.y),6,Color("3b7b77"))
