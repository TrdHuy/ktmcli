extends Control

const Bar = preload("res://ui/loading_bar.gd")
const STARTING := "Đang tải dữ liệu, xin chờ giây lát..."
const READING := "Đang đọc dữ liệu, xin đợi giây lát..."
const CONFIG := "Tải xuống dữ liệu hoàn tất..."
var background:Texture2D
var textures := {}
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

func arrange():
	if size.x<=0 or size.y<=0:
		return
	var ratio := Bar.scale_for(size)
	if downloading:
		Bar.place(lines[0],Rect2(size/2+Vector2(-555,129)*ratio,Vector2(795,36)*ratio),26,ratio,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
		Bar.place(lines[1],Bar.slider(size,0,1920,50),30,ratio,Color(0.979161,1,0))
		Bar.place(lines[2],Rect2(size/2+Vector2(288,129)*ratio,Vector2(570,36)*ratio),26,ratio,Color(0.9866247,1,0),HORIZONTAL_ALIGNMENT_LEFT)
		Bar.place(lines[3],Rect2(size/2+Vector2(-555,226)*ratio,Vector2(585,36)*ratio),26,ratio,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
	else:
		Bar.place(lines[0],Rect2(size-Vector2(280.5,70)*ratio,Vector2(130,40)*ratio),26,ratio,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
		Bar.place(lines[1],Bar.slider(size,230,1720,54),28,ratio)
		Bar.place(lines[2],Bar.slider(size,320.89,400,52),28,ratio,Color(1,0.99752736,0))
		Bar.place(lines[3],Rect2(size-Vector2(150.87,70)*ratio,Vector2(150.87,40)*ratio),26,ratio,Color(1,0.86085176,0),HORIZONTAL_ALIGNMENT_LEFT)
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
	if changed:
		arrange()
	if downloading:
		update_download(data.progress,Time.get_ticks_msec())
	else:
		lines[0].text = "Phiên bản:"
		lines[3].text = "%d_%s"%[data.app,data.version]
		var progress:int = data.get("percent",100)
		var description := CONFIG if data.phase=="ready" else (READING if progress else STARTING)
		report_config(progress,data.get("message",description))

func report_config(progress:int,description:String):
	current = clampi(progress,0,100)
	lines[1].text = description
	lines[2].text = "%d%%"%current
	queue_redraw()

func update_download(meter:Dictionary,now:int):
	var file := str(meter.file).get_slice("?",0).get_file()
	lines[0].text = "Đang phân tích dữ liệu..." if file.is_empty() else "Đang tải: %s."%file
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
	if background:
		draw_texture_rect(background,Rect2(Vector2.ZERO,size),false)
	if downloading:
		Bar.draw_bar(self,textures,Bar.slider(size,192,1157,30),current,true,false)
		Bar.draw_bar(self,textures,Bar.slider(size,289,1157,30),total,true,false)
	else:
		Bar.draw_bar(self,textures,Bar.slider(size,284,1207,39),current,false)
