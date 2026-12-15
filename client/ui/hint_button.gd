extends Button

var hint := false:
	set(value):
		if hint!=value:
			hint = value
			queue_redraw()
var picture:Texture2D
var mark:Texture2D
var caption := PackedStringArray()

func set_art(image:Texture2D,indicator:Texture2D,title:String,fallback:String):
	picture = image
	mark = indicator
	caption = title.split("\n")
	accessibility_name = title.replace("\n"," ")
	text = "" if picture else fallback
	var width := 0.0
	if picture:
		var font := get_theme_font("font")
		for line in caption:
			width = maxf(width,40+font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x)
	custom_minimum_size.x = width
	queue_redraw()

func _draw():
	if picture:
		var tint := Color.WHITE if not disabled else Color(1,1,1,0.45)
		var font := get_theme_font("font")
		var wide := size.x-40.0
		draw_texture_rect(picture,Rect2(2,(size.y-36)/2,36,36),false,tint)
		for i in caption.size():
			var point := Vector2(39,size.y/2+4+(i-(caption.size()-1)*0.5)*15)
			draw_string(font,point,caption[i],HORIZONTAL_ALIGNMENT_CENTER,wide,12,tint)
	if hint:
		if mark:
			draw_texture_rect(mark,Rect2(25,0,15,15),false)
		else:
			var center := Vector2(size.x-6,6)
			draw_circle(center,6,Color("ffe5ac"))
			draw_circle(center,4.5,Color("d82c27"))

func change(action:int):
	match action:
		0,1,2,3,4:
			visible = action!=1
			disabled = action in [1,3]
			hint = action==4
