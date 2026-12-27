extends Control

const Bar = preload("loading_bar.gd")
const STARTING := "Đang tải dữ liệu, xin chờ giây lát..."
const READING := "Đang đọc dữ liệu, xin đợi giây lát..."
const CONFIG := "Tải xuống dữ liệu hoàn tất..."
var background:Texture2D
var config_logo:Texture2D:
	set(image):
		if image!=config_logo:
			config_logo = image
			queue_redraw()
var textures := {}
var download_art := {}
var ink := {}                                                # hình Thủy Mặc có sẵn trong máy từ lần trước, dùng tới khi vào màn đăng nhập
var bars := []
var caption := preload("atlas_image.gd").new()
const CAPTIONS := [Vector2(-588,129),Vector2(255.5,129),Vector2(-588,226)]
var downloading := true
var current := 0
var total := 0
var lines := []
var last_bytes_ms := -1
var download_announced := false

func _ready():
	mouse_filter = MOUSE_FILTER_STOP
	for i in 4:
		var line := Label.new()
		line.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(line)
		lines.append(line)

func layout(view:Vector2):
	if size!=view:
		size = view
		arrange()

func caption_rect(offset:Vector2) -> Rect2:
	var ratio := Bar.scale_for(size)
	return Rect2(size/2+offset*ratio,caption.extent(Vector2(353,36))*ratio)

func dress(images:Dictionary):
	ink = images
	bars = [Bar.ink(ink.tien_do_khung),Bar.ink(ink.tien_do_ruot)] if ink else []
	queue_redraw()

func prepare_download(images:Dictionary):
	caption.enable(images,"role_intro_loading_title.png")
	download_art = {
		"back":images.get("role_intro_first.png"),"logo":images.get("role_intro_logo.png"),
		"map_track":images.get("role_intro_loading_bg.png"),
		"map_fill":images.get("role_intro_loading_fill.png"),
		"map_handle":images.get("role_intro_loading_thumb.png")
	}
	queue_redraw()

func arrange():
	if size.x<=0 or size.y<=0:
		return
	var ratio := Bar.scale_for(size)
	if downloading:
		Bar.place(lines[0],Rect2(size/2+Vector2(-555.34,129)*ratio,Vector2(799.7,36)*ratio),26,ratio,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
		Bar.place(lines[1],Rect2(0,size.y/2-25*ratio,size.x,50*ratio),30,ratio,Color(0.979161,1,0))
		Bar.place(lines[2],Rect2(size/2+Vector2(288.16,129)*ratio,Vector2(568.81,36)*ratio),26,ratio,Color(0.9866247,1,0),HORIZONTAL_ALIGNMENT_LEFT)
		Bar.place(lines[3],Rect2(size/2+Vector2(-555.34,226)*ratio,Vector2(568.81,36)*ratio),26,ratio,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
	else:
		Bar.place(lines[0],Rect2(size-Vector2(280.5,66)*ratio,Vector2(129.63,32)*ratio),26,ratio,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
		Bar.place(lines[1],Bar.slider(size,230,1720,54),28,ratio)
		Bar.place(lines[2],Bar.slider(size,320.89,400,52),28,ratio,Color(1,0.99752736,0))
		Bar.place(lines[3],Rect2(size-Vector2(150.87,66)*ratio,Vector2(150.87,32)*ratio),26,ratio,Color(1,0.86085176,0),HORIZONTAL_ALIGNMENT_LEFT)
	for i in ([1] if downloading else [1,2]) if ink else []:  # các dòng khác nằm trên vệt mực hoặc mặt nước tối
		Bar.write_ink(lines[i],ratio)
	if ink and not downloading:
		for i in [0,3]:
			lines[i].add_theme_color_override("font_color",Color("f6e7c1"))
			lines[i].add_theme_constant_override("outline_size",roundi(8*ratio))
	queue_redraw()

static func amount(bytes:int) -> String:
	var unit := 1099511627776
	for suffix in ["TB","GB","MB","KB"]:
		var raw := float(bytes)*100/unit
		var rounded := floori(raw)
		if raw-rounded>0.5 or (raw-rounded==0.5 and rounded%2==1):
			rounded += 1
		if rounded>100:
			return ("%.2f"%(rounded/100.0)).rstrip("0").rstrip(".")+suffix
		unit >>= 10
	return str(bytes)+"B"

func release():
	hide()
	background = null
	config_logo = null
	caption.disable()
	download_art = {}
	textures = {}
	last_bytes_ms = -1
	download_announced = false

func display(data:Dictionary):
	if data.phase in ["idle","checking","error"]:
		release()
		return
	var updating:bool = data.phase not in ["config","ready"]
	var changed:bool = not visible or background!=data.get("background") or downloading!=updating
	show()
	background = data.get("background")
	downloading = updating
	if not downloading:
		caption.disable()
		download_art = {}
	if changed:
		arrange()
	if downloading:
		update_download(data.progress,Time.get_ticks_msec(),data.get("opening_zip",false))
	else:
		lines[0].text = "Phiên bản:"
		# The version label shows the resource code. Named builds retain
		# their full identity, while the QA catalogs spell a number as vN.
		var code:String = data.version.trim_prefix("v")
		if not code.is_valid_int() or code.begins_with("-") or code.begins_with("+"):
			code = data.version
		lines[3].text = "%d_%s"%[data.app,code]
		var progress:int = data.get("percent",100)
		var description := CONFIG if data.phase=="ready" else (READING if progress else STARTING)
		report_config(progress,data.get("message",description))

func report_config(progress:int,description:String):
	current = clampi(progress,0,100)
	lines[1].text = description
	lines[2].text = "%d%%"%current
	queue_redraw()

func update_download(meter:Dictionary,now:int,opening:=false):
	var file := str(meter.file).get_slice("?",0).get_file()
	lines[0].text = "Đang phân tích dữ liệu..." if file.is_empty() else "Đang tải: %s."%file
	# Keep the final archive caption during activation and the success delay.
	if opening or (meter.files>0 and meter.complete==meter.files and file.get_extension().to_lower()=="zip"):
		lines[0].text = "Đang giải nén %s."%file
	if last_bytes_ms<0 or now-last_bytes_ms>=500:
		last_bytes_ms = now
		lines[1].text = "Tổng số đã tải: %s/%s"%[amount(meter.done),amount(meter.total)]
	var progress := clampi(meter.percent,0,100)
	var completed := clampi(int(meter.complete*100.0/meter.files),0,100) if meter.files>0 else 0
	if current!=progress or total!=completed:
		current = progress
		total = completed
		queue_redraw()
	lines[2].text = "Tiến độ: %d%% | Tốc độ: %s/s"%[current,amount(meter.speed)]
	lines[3].text = "Tổng số đã tải: %d/%d"%[meter.complete,meter.files]
	if ink:
		queue_redraw()

func finish_download(data:Dictionary) -> bool:
	if download_announced or data.phase not in ["config","ready"] or data.get("reason","")!="":
		return false
	var meter:Dictionary = data.progress
	if meter.files<=0 or meter.complete!=meter.files:
		return false
	download_announced = true
	show()
	downloading = true
	update_download(meter,Time.get_ticks_msec())
	lines[1].text = "Tải tài nguyên thành công!"
	arrange()
	return true

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("13161c"))
	if ink:
		return draw_ink()
	var art:Dictionary = download_art if downloading and download_art else textures
	var backdrop:Texture2D = art.get("back") if downloading and art.get("back") else background
	if backdrop:
		draw_texture_rect(backdrop,Rect2(Vector2.ZERO,size),false)
	var logo:Texture2D = art.get("logo") if downloading else config_logo
	if logo:
		draw_texture_rect(logo,Bar.intro_logo(size),false)
	if downloading:
		var ratio := Bar.scale_for(size)
		if caption.texture:
			for offset in CAPTIONS:
				draw_texture_rect(caption.texture,caption_rect(offset),false)
		Bar.draw_bar(self,art,Bar.download_track(size,192),current,true,false,ratio)
		Bar.draw_bar(self,art,Bar.download_track(size,289),total,true,false,ratio)
	else:
		Bar.draw_bar(self,textures,Bar.slider(size,284,1207,39),current,false)

func draw_ink():
	Bar.draw_scene(self,ink.nen_tai)
	Bar.draw_logo(self,ink.logo)
	if not downloading:
		Bar.draw_ink(self,bars[0],bars[1],Bar.slider(size,284,1207,39),current)
		return
	if caption.texture:
		for i in CAPTIONS.size():                            # vệt mực dài theo chữ, chữ sáng không được tràn ra nền sáng
			var plate := caption_rect(CAPTIONS[i])
			var line:Label = lines[[0,2,3][i]]
			var width := line.get_theme_font("font").get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,line.get_theme_font_size("font_size")).x
			plate.size.x = maxf(plate.size.x,(line.position.x-plate.position.x+width)/0.85)
			draw_texture_rect(caption.texture,plate,false)
	Bar.draw_ink(self,bars[0],bars[1],Bar.download_track(size,192),current)
	Bar.draw_ink(self,bars[0],bars[1],Bar.download_track(size,289),total)
