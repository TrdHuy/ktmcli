extends Button

var hint := false:
	set(value):
		if hint!=value:
			hint = value
			queue_redraw()
var picture:Texture2D
var mark:Texture2D
var caption := PackedStringArray()

var kit = null
var brush:Texture2D                                          # nét mực sau nhãn

func _ready():
	clip_text = true
	focus_mode = FOCUS_NONE
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_theme_font_size_override("font_size",21)

func set_art(image:Texture2D,indicator:Texture2D,title:String,fallback:String):
	picture = image
	mark = indicator
	caption = title.split("\n")
	accessibility_name = title.replace("\n"," ")
	text = "" if picture else fallback
	for key in ["normal","hover","pressed","disabled"]:
		if picture:
			add_theme_stylebox_override(key,StyleBoxEmpty.new())
		else:
			remove_theme_stylebox_override(key)
	queue_redraw()

# Chỗ của hình mới trong nút.
func frame() -> Rect2:
	var extent := picture.get_size()*(size.y-24)/picture.get_height()
	return Rect2(Vector2((size.x-extent.x)/2,0),extent)

func _draw():
	if picture:
		var tint := Color.WHITE
		if disabled:
			tint = Color("c8c8c880")
		elif button_pressed:
			tint = Color("c8c8c8")
		if kit:                                              # hình mới không vuông hẳn và chừa chỗ cho chữ ở dưới
			draw_texture_rect(picture,frame(),false,tint)
			draw_texture_rect(brush,Rect2(-8,size.y-38,size.x+16,38),false)
			kit.inscribe(self,caption[0],Vector2(-10,size.y-9),size.x+20,27,Color(kit.CREAM,tint.a))
		else:
			draw_texture_rect(picture,Rect2((size-Vector2.ONE*size.x)/2,Vector2.ONE*size.x),false,tint)
		var font := get_theme_font("font")
		for i in (0 if kit else caption.size()):
			var point := Vector2(0,size.y-5-(caption.size()-1-i)*24)
			draw_string_outline(font,point,caption[i],HORIZONTAL_ALIGNMENT_CENTER,size.x,20,5,Color.BLACK)
			draw_string(font,point,caption[i],HORIZONTAL_ALIGNMENT_CENTER,size.x,20,Color("e2b32e"))
	if hint:
		if mark:
			draw_texture_rect(mark,Rect2(size.x-32,0,32,32),false)
		else:
			draw_circle(Vector2(size.x-16,16),12,Color("d82c27"))

func change(action:int):
	match action:
		0,1,2,3,4:
			visible = action!=1
			disabled = action in [1,3]
			hint = action==4
