extends Node
signal completed(path: String)
var face: Font
var words: Dictionary
var background: Texture2D
var output_path: String=""
var stats: Dictionary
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
	var wash := ColorRect.new()
	wash.color=Color(1,.96,.84,.92)
	wash.position=Vector2(60,60)
	wash.size=Vector2(960,480)
	viewport.add_child(wash)
	var icon := TextureRect.new()
	icon.texture=load("res://assets/branding/lantern-bay-icon-v2.png")
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.position=Vector2(102,94)
	icon.size=Vector2(144,144)
	viewport.add_child(icon)
	_label(str(words.get("title","Lantern Bay")),Rect2(270,100,690,130),50)
	_label(str(words.get("share_stats","%d · %d · %d · %d · %d")) % [stats.stage,stats.score,stats.longest,stats.seconds,stats.draws],Rect2(110,266,860,220),36)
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
	if OS.has_feature("web"):
		var encoded: String=Marshalls.raw_to_base64(bytes)
		var script: String="""(async()=>{const a=atob('%s');const u=Uint8Array.from(a,c=>c.charCodeAt(0));const f=new File([u],'lantern-bay.png',{type:'image/png'});const download=()=>{const x=document.createElement('a');x.href=URL.createObjectURL(f);x.download=f.name;x.click();setTimeout(()=>URL.revokeObjectURL(x.href),1000)};try{if(navigator.canShare&&navigator.canShare({files:[f]})){await navigator.share({files:[f]})}else{download()}}catch(e){download()}})()""" % encoded
		JavaScriptBridge.eval(script)
	else:
		var dialog:=FileDialog.new()
		dialog.use_native_dialog=true
		dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE
		dialog.access=FileDialog.ACCESS_FILESYSTEM
		dialog.current_file="lantern-bay-share.png"
		dialog.filters=PackedStringArray(["*.png ; PNG"])
		add_child(dialog)
		dialog.file_selected.connect(func(destination: String):
			var error: Error=image.save_png(destination)
			completed.emit(destination if error==OK else ""))
		dialog.canceled.connect(func(): completed.emit(""))
		dialog.popup_centered_ratio(.75)
		return
	completed.emit(ProjectSettings.globalize_path(path))

func _label(value: String, rect: Rect2, pixels: int) -> void:
	var label:=Label.new()
	label.text=value
	label.position=rect.position
	label.size=rect.size
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font",face)
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",Color("1d5260"))
	viewport.add_child(label)
