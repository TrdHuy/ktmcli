extends Control

const Bar = preload("loading_bar.gd")
const Fit = preload("fit_text.gd")
const DOWNLOAD := "Đang tải tài nguyên bản đồ, xin chờ giây lát..."
const ACTORS := "Đang chuẩn bị hình nhân vật và quái..."
const STAGES := {
	"unpack":[100,"Đang giải nén tài nguyên bản đồ..."],
	"initialize":[1,"Đang khởi tạo bản đồ"],
	"music":[10,"Đang đọc dữ liệu nhạc nền bản đồ"],
	"components":[20,"Đang đọc dữ liệu thành phần bản đồ"],
	"minimap":[95,"Đang đọc dữ liệu bản đồ thu nhỏ"],
	"complete":[100,"Đọc dữ liệu bản đồ hoàn tất"],
}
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

const ART := ["chung/tien_do_khung","chung/tien_do_ruot","hud/bien_ban_do","vao-game/nen_ban_do","vao-game/logo"]
var kit = null
var bars := []
var sign:StyleBox
var plaque := Rect2()
const NAME := [36,300]                                       # cỡ chữ lớn nhất và bề ngang lòng biển, theo khung 2230x1080

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	bars = [Bar.ink(kit.image(ART[0])),Bar.ink(kit.image(ART[1]))]
	sign = kit.box("hud/bien_ban_do")
	for label in [title,message,percent]:
		label.add_theme_font_override("font",kit.font(kit.TITLE if label==title else kit.TEXT))
		label.add_theme_color_override("font_outline_color",kit.EDGE)
	size = Vector2.ZERO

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
	if kit:
		Bar.place(message,Bar.slider(view,238,1800,62),38,ratio)
		Bar.place(percent,Bar.slider(view,362,480,64),42,ratio)
		plaque = Rect2(view-Vector2(420,120)*ratio,Vector2(390,96)*ratio)
		Bar.place(title,plaque.grow_individual((NAME[1]-390)*ratio/2,0,(NAME[1]-390)*ratio/2,0),NAME[0],ratio,kit.CREAM)
		fit_name()
		for label in [message,percent]:
			Bar.write_ink(label,ratio)
	queue_redraw()

# Tên dài thì chữ nhỏ lại, không chạm hai mép biển.
func fit_name():
	var largest := maxi(1,roundi(NAME[0]*Bar.scale_for(size)))
	title.add_theme_font_size_override("font_size",Fit.points(kit.font(kit.TITLE),title.text,Vector2(title.size.x,INF),largest,1,false))

func report(data:Dictionary):
	var town:String = data.get("name","")
	if title.text!=town:
		title.text = town
		if kit:
			fit_name()
	var actors:bool = data.get("actors",false)
	var stage:Array = STAGES.get(data.get("stage",""),[])
	var next := int(stage[0]) if stage else clampi(data.get("percent",value if actors else 0),0,100)
	if value!=next:
		value = next
		queue_redraw()
	if actors:
		message.text = ACTORS
		percent.text = ""
	else:
		var text:String = stage[1] if stage else data.get("message",DOWNLOAD)
		message.text = text if enable_debug else DOWNLOAD
		percent.text = "%d%%"%value

func _draw():
	var screen := Rect2(Vector2.ZERO,size)
	draw_rect(screen,Color("181818"))
	if kit:
		Bar.draw_scene(self,kit.image("vao-game/nen_ban_do"))
		Bar.draw_logo(self,kit.image("vao-game/logo"))
		Bar.draw_ink(self,bars[0],bars[1],Bar.slider(size,299,1135,43),value)
		if title.text:
			draw_style_box(sign,plaque)
		return
	if textures.get("map_back"):
		draw_texture_rect(textures.map_back,screen,false)
	if logo:
		draw_texture_rect(logo,Bar.slider(size,-180,331,278),false)
	Bar.draw_bar(self,textures,Bar.slider(size,299,1135,43),value)
