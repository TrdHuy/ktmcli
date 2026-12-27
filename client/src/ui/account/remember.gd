extends Button

# "Toggle Save Account Info" in UILoginGame.prefab: on by default, a 50 px red
# frame with a cream box and a black tick, then the yellow label. The dark plate
# behind the label is ours: the scene has the same bright tones as the text.
const Ink = preload("ink.gd")
const FRAME := Color(1,0.1857836,0)
const BOX := Color(1,0.901509,0.6933962)
const LABEL := Color(1,0.97120583,0)

func _init():
	toggle_mode = true
	button_pressed = true
	size = Vector2(309.2,50)
	position = Vector2(-314,60.6)
	focus_mode = Control.FOCUS_NONE
	text = "Ghi nhớ tài khoản"
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_theme_font_size_override("font_size",30)
	for key in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		add_theme_color_override(key,LABEL)
	var gap := preload("controls.gd").plate(70)
	gap.content_margin_right = 0
	gap.expand_margin_right = 12
	for key in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		add_theme_stylebox_override(key,gap)
	toggled.connect(func(_on): queue_redraw())

var ink:Theme

func dress(theme:Theme):
	ink = theme
	var width := maxf(size.x,get_minimum_size().x)
	var gap := StyleBoxEmpty.new()
	gap.content_margin_left = 66
	for key in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		add_theme_stylebox_override(key,gap)
	for key in Ink.COLORS:
		add_theme_color_override(key,Ink.ink(theme))
	add_theme_font_size_override("font_size",36)
	clip_text = true                                         # chữ to hơn không được làm vùng bấm dài ra
	size.x = width

func _draw():
	if ink:
		draw_texture_rect(Ink.image(ink,"o_tick_co" if button_pressed else "o_tick"),Rect2(0,0,50,50),false)
		return
	draw_rect(Rect2(0,0,50,50),FRAME)
	draw_rect(Rect2(4,4,42,42),BOX)
	if button_pressed:
		draw_polyline(PackedVector2Array([Vector2(11,26),Vector2(21,37),Vector2(40,13)]),Color.BLACK,6,true)
