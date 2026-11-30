extends CheckButton
const FocusCue = preload("res://code/input_focus.gd")
# Native toggle semantics and keyboard activation; project-owned canvas rendering.
func _ready() -> void:
	add_to_group("input_focus_cues")
	for state in ["normal","hover","pressed","focus","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var pixel:=Image.create(1,1,false,Image.FORMAT_RGBA8)
	pixel.fill(Color.TRANSPARENT)
	var blank:=ImageTexture.create_from_image(pixel)
	for icon in ["checked","unchecked","checked_disabled","unchecked_disabled"]:
		add_theme_icon_override(icon,blank)
	toggled.connect(func(_value):queue_redraw())
	focus_entered.connect(queue_redraw);focus_exited.connect(queue_redraw)
func _draw() -> void:
	var track:=StyleBoxFlat.new()
	track.bg_color=Color("3b7b77") if button_pressed else Color("b4c6ba")
	track.set_corner_radius_all(24)
	draw_style_box(track,Rect2(8,22,90,46))
	draw_circle(Vector2(75 if button_pressed else 31,45),18,Color("fff3d8"))
	if FocusCue.visible_for(self):draw_rect(Rect2(1,10,104,68),Color("ee8d63"),false,2)
