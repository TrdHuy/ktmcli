extends Control

const Bar = preload("res://ui/loading_bar.gd")
const DOWNLOAD := "Đang tải tài nguyên bản đồ, xin chờ giây lát..."
const ACTORS := "Đang chuẩn bị hình nhân vật và quái..."
var textures := {}
var logo:Texture2D:
	set(image):
		logo = image
		queue_redraw()
var title := Label.new()
var message := Label.new()
var percent := Label.new()
var value := 0
var enable_debug := true

func _ready():
	mouse_filter = MOUSE_FILTER_STOP
	for caption in [title,message,percent]:
		add_child(caption)
		caption.mouse_filter = MOUSE_FILTER_IGNORE
	report({})

func layout(view:Vector2):
	if size==view:
		return
	size = view
	var ratio := Bar.scale_for(view)
	Bar.place(message,Bar.slider(view,242,1800,62),30,ratio)
	Bar.place(percent,Bar.slider(view,358,480,64),36,ratio,Color(1,0.84147394,0))
	Bar.place(title,Rect2(Vector2(0,view.y-80*ratio),Vector2(view.x-30*ratio,50*ratio)),28,ratio,Color.WHITE,HORIZONTAL_ALIGNMENT_RIGHT)
	queue_redraw()

func report(data:Dictionary):
	title.text = data.get("name","")
	var actors:bool = data.get("actors",false)
	var next := clampi(data.get("percent",value if actors else 0),0,100)
	if value!=next:
		value = next
		queue_redraw()
	if actors:
		message.text = ACTORS
		percent.text = ""
	else:
		message.text = data.get("message",DOWNLOAD) if enable_debug else DOWNLOAD
		percent.text = "%d%%"%value

func _draw():
	var screen := Rect2(Vector2.ZERO,size)
	draw_rect(screen,Color("181818"))
	if textures.get("map_back"):
		draw_texture_rect(textures.map_back,screen,false)
	if logo:
		draw_texture_rect(logo,Bar.slider(size,-180,331,278),false)
	Bar.draw_bar(self,textures,Bar.slider(size,299,1135,43),value)
