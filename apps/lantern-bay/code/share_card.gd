extends Node
signal completed(path: String)
var face: Font
var words: Dictionary
var background: Texture2D
var output_path: String=""
var stats: Dictionary
var share_url: String = ""
var viewport: SubViewport

func export_card() -> void:
	viewport=SubViewport.new()
	viewport.size=Vector2i(1080,1350)
	viewport.transparent_bg=false
	viewport.disable_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var art := TextureRect.new()
	art.texture=background if background!=null else load("res://assets/harbor/stage-3.png")
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.size=Vector2(1080,1350)
	viewport.add_child(art)
	_panel(Rect2(46,532,988,774),Color("fff1d8"),36)
	var icon := TextureRect.new()
	icon.texture=load("res://assets/branding/lantern-bay-icon-v2.png")
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.position=Vector2(80,64)
	icon.size=Vector2(128,128)
	viewport.add_child(icon)
	_panel(Rect2(232,64,768,128),Color(1,.96,.84,.94),28)
	_label(str(words.get("title","Lantern Bay")),Rect2(258,80,714,96),52)
	var harbor_card: bool=stats.get("kind","")=="harbor"
	_label(str(words.get("share_harbor_score","STOPS LIT UP") if harbor_card else words.get("share_score","SCORE")),Rect2(100,560,880,56),32)
	_label(str(stats.get("wins",0) if harbor_card else stats.score),Rect2(100,606,880,178),144,Color("b65138"))
	var keys: Array=["share_stop","share_chain","share_time","share_draws"]
	var values: Array=[str(stats.stage) if int(stats.stage)>0 else str(words.get("daily_title","Daily")),str(stats.longest),"%d:%02d"%[int(stats.seconds)/60,int(stats.seconds)%60],str(stats.draws)]
	if harbor_card:
		keys=["share_harbor_wins","share_harbor_buildings","share_harbor_chapter","share_harbor_shells"]
		values=[str(stats.get("wins",0)),str(stats.get("buildings",0)),str(stats.get("chapter",1)),str(stats.get("shells",0))]
	for i in 4:
		var x: float=100+(i%2)*452
		var y: float=800+(i/2)*140
		_panel(Rect2(x,y,428,126),Color("f7e3bc"),24)
		_stat_icon(i,Vector2(x+45,y+58))
		_label(str(words.get(keys[i],keys[i])),Rect2(x+88,y+12,318,42),28)
		_label(values[i],Rect2(x+88,y+50,318,64),48)
	var quote_key: String="share_quote_chain" if int(stats.longest)>=8 else ("share_quote_score" if int(stats.score)>=200 else "share_quote_calm")
	_label(str(words.get(quote_key,"A little voyage, a bright moment.")),Rect2(100,1092,880,100),34)
	_label(share_url if not share_url.is_empty() else str(words.get("title","Lantern Bay")),Rect2(100,1214,880,62),28)
	await get_tree().process_frame
	await get_tree().process_frame
	RenderingServer.force_draw()
	var image: Image=viewport.get_texture().get_image()
	var bytes: PackedByteArray=image.save_png_to_buffer()
	var path: String=output_path if not output_path.is_empty() else "user://lantern-bay-share.png"
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null: completed.emit("");return
	file.store_buffer(bytes)
	file.close()
	if not output_path.is_empty(): completed.emit(path); return
	completed.emit(path)

func _panel(rect: Rect2, color: Color, radius: int) -> void:
	var panel := Panel.new()
	panel.position=rect.position
	panel.size=rect.size
	var style := StyleBoxFlat.new()
	style.bg_color=color
	style.set_corner_radius_all(radius)
	panel.add_theme_stylebox_override("panel",style)
	viewport.add_child(panel)

func _stat_icon(kind: int, center: Vector2) -> void:
	var ink := Control.new()
	ink.draw.connect(func():
		var c := Color("b65138")
		ink.draw_circle(center,30,Color("fff3d8"))
		match kind:
			0:
				ink.draw_arc(center-Vector2(0,5),15,0,TAU,24,c,4,true)
				ink.draw_line(center+Vector2(-11,7),center+Vector2(0,24),c,4,true)
				ink.draw_line(center+Vector2(11,7),center+Vector2(0,24),c,4,true)
			1:
				for offset in [-9,9]: ink.draw_arc(center+Vector2(offset,0),12,0,TAU,24,c,4,true)
			2:
				ink.draw_arc(center,21,0,TAU,32,c,4,true)
				ink.draw_polyline(PackedVector2Array([center+Vector2(0,-13),center,center+Vector2(12,5)]),c,4,true)
			3:
				for offset in [-5,3]: ink.draw_rect(Rect2(center+Vector2(offset-13,offset-19),Vector2(27,38)),c,false,3,true)
	)
	viewport.add_child(ink)

func _label(value: String, rect: Rect2, pixels: int, color: Color=Color("1d5260")) -> Label:
	var label:=Label.new()
	label.text=value
	label.position=rect.position
	label.size=rect.size
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",face)
	while pixels>22 and face.get_multiline_string_size(value,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,pixels).y>rect.size.y: pixels-=1
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",color)
	viewport.add_child(label)
	return label
