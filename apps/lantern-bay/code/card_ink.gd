extends Control

const FACE = preload("res://assets/card-face-soft.png")
var value: int = -1
var compact: bool = false
var ink_font: Font
var symbol_font: Font = preload("res://assets/fonts/BayText.ttf")
var reverse: Texture2D

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	ink_font=preload("res://assets/fonts/BayRanks.ttf")
	if reverse == null:
		reverse=preload("res://assets/harbor/card-back-shell.png")

func glyph(text: String, baseline: Vector2, pixels: int, color: Color, symbol: bool = false) -> void:
	var face: Font = symbol_font if symbol else ink_font
	draw_string(face,baseline,text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,color)

func _draw() -> void:
	if ink_font == null: return
	var bounds := Rect2(0,0,192,272)
	if value < 0:
		if reverse != null: draw_texture_rect(reverse,bounds,false)
		else: draw_texture_rect(FACE,bounds,false)
		return
	draw_texture_rect(FACE,bounds,false)
	var suit: int=value/13
	var hue := Color("be4436") if suit in [1,2] else Color("184c5c")
	var rank: String=["2","3","4","5","6","7","8","9","10","J","Q","K","A"][value%13]
	var mark: String=["♣","♦","♥","♠"][suit]
	glyph(rank,Vector2(16,101),82 if compact and rank=="10" else 96,hue)
	if compact:
		glyph(mark,Vector2(19,203),80,hue,true)
	else:
		glyph(mark,Vector2(19,225),136,hue,true)
