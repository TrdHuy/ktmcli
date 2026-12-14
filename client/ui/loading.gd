extends Control

var textures := {}
var title := Label.new()
var message := Label.new()
var percent := Label.new()
var value := 0

func _ready():
	for caption in [title,message,percent]:
		add_child(caption)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.add_theme_constant_override("outline_size",6)
	title.add_theme_color_override("font_color",Color("ffdf92"))

func layout(view:Vector2):
	if size==view:
		return
	size = view
	var factor := minf(view.x/1920,view.y/1080)
	for caption in [title,message,percent]:
		caption.size = Vector2(view.x,64*factor)
		caption.add_theme_font_size_override("font_size",maxi(12,roundi((42 if caption==title else 26)*factor)))
	title.position.y = view.y-280*factor
	message.position.y = view.y-205*factor
	percent.position.y = view.y-105*factor
	queue_redraw()

func report(data:Dictionary):
	title.text = data.get("name","")
	var next := clampi(data.get("percent",0),0,100)
	if value!=next:
		value = next
		queue_redraw()
	var actors:bool = data.get("actors",false)
	message.text = "Đang chuẩn bị hình nhân vật và quái..." if actors else "Đang tải tài nguyên bản đồ, xin chờ giây lát..."
	percent.text = "" if actors else "%d%%"%value

func _draw():
	var screen := Rect2(Vector2.ZERO,size)
	draw_rect(screen,Color("13161c"))
	if not textures.has("map_back"):
		return
	draw_texture_rect(textures.map_back,screen,false)
	var factor := minf(size.x/1920,size.y/1080)
	var width := 960*factor
	var start := Vector2((size.x-width)/2,size.y-127*factor)
	draw_texture_rect(textures.map_track,Rect2(start,Vector2(width,25*factor)),false)
	var length := (width-8*factor)*value/100
	draw_texture_rect(textures.map_fill,Rect2(start+Vector2(4,4)*factor,Vector2(length,17*factor)),false)
	draw_texture_rect(textures.map_handle,Rect2(start+Vector2(length-51*factor,factor),Vector2(110,23)*factor),false)
