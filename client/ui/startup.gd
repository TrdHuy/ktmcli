extends Control
var background:Texture2D
var downloading := true
var current := 0
var total := 0
var lines := []

func _ready():
	for i in range(4):
		var line := Label.new()
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_constant_override("outline_size",6)
		add_child(line)
		lines.append(line)

func layout(view:Vector2):
	if size==view:
		return
	size = view
	var scale_factor := minf(view.x/1920,view.y/1080)
	for i in range(4):
		var label:Label = lines[i]
		label.add_theme_font_size_override("font_size",maxi(11,roundi(24*scale_factor)))
		label.size = Vector2(view.x,36*scale_factor)
		label.position = Vector2(0,view.y-[300,250,195,100][i]*scale_factor)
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

func display(data:Dictionary):
	visible = data.phase not in ["idle","checking","error"]
	if not visible:
		background = null
		return
	background = data.background
	downloading = data.phase!="ready"
	var meter:Dictionary = data.progress
	current = meter.percent if downloading else 100
	total = int(meter.complete*100.0/meter.files) if meter.files>0 else 0
	if downloading:
		lines[0].text = "Đang tải xuống tài nguyên..." if meter.file.is_empty() else "Đang tải: %s."%meter.file
		lines[1].text = "Tổng số đã tải: %s/%s"%[amount(meter.done),amount(meter.total)]
		lines[2].text = "Tiến độ: %d%% | Tốc độ: %s/s"%[current,amount(meter.speed)]
		lines[3].text = "Tổng số đã tải: %d/%d"%[meter.complete,meter.files]
	else:
		lines[0].text = ""
		lines[1].text = "Đang tải dữ liệu, xin chờ giây lát..."
		lines[2].text = "100%"
		lines[3].text = "%d_%s"%[data.app,data.version]
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("13161c"))
	if background:
		draw_texture_rect(background,Rect2(Vector2.ZERO,size),false)
	var factor := minf(size.x/1920,size.y/1080)
	var width := 902*factor
	for i in range(2 if downloading else 1):
		var pos := Vector2((size.x-width)/2,size.y-(150-i*95)*factor)
		draw_rect(Rect2(pos,Vector2(width,20*factor)),Color("40382d"))
		draw_rect(Rect2(pos+Vector2(3,3)*factor,Vector2((width-6*factor)*(total if i else current)/100,14*factor)),Color("efc56e"))
