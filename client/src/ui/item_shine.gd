extends Control
# Ánh sáng ở đầu thẻ chi tiết (KiemTheMobile#447): hình món sáng lên, một vệt lướt từ đó qua tên, rồi sáng lần lượt từng sao và chớp cạnh mức
# cường hóa. Xong thì nghỉ hết nhịp: lúc nghỉ node ẩn, không vẽ, không _process, chỉ còn một Timer, như glint.gd.
const BEAT := 5.0                                            # giây, từ lần chạy này tới lần chạy sau
const RUN := 2.6                                             # giây chạy trong mỗi nhịp
const FIRST := 0.6                                           # chờ sau khi mở thẻ
const GLOW := Vector2(0.45,0.4)                              # giữa và nửa bề rộng, tính bằng giây: hình món sáng
const SWEEP := Vector2(0.55,1.35)                            # vệt vào và ra
const STARS := Vector2(1.1,2.1)                              # sao đầu và sao cuối sáng
const FLASH := Vector2(2.2,0.3)                              # chớp cạnh mức cường hóa
const GOLD := Color(1.0,0.78,0.36)

static var blob:GradientTexture2D                            # đốm sáng tròn, dùng chung
var icon := Rect2()
var name_area := Rect2()
var stars:Control
var spark := Vector2.INF                                     # tâm của chớp, INF là không có
var elapsed := 0.0
var playing := false
var timer := Timer.new()

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	material = CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	timer.one_shot = true
	timer.timeout.connect(begin)
	add_child(timer)
	if not blob:
		blob = GradientTexture2D.new()
		blob.width = 64
		blob.height = 64
		blob.fill = GradientTexture2D.FILL_RADIAL
		blob.fill_from = Vector2(0.5,0.5)
		blob.fill_to = Vector2(1,0.5)
		blob.gradient = Gradient.new()
		blob.gradient.offsets = [0,0.35,1]
		blob.gradient.colors = [Color.WHITE,Color(1,1,1,0.4),Color(1,1,1,0)]

func _ready():
	rest()

func play(on:bool):
	if playing==on:
		return
	playing = on
	rest()
	if on:
		timer.start(FIRST)
	else:
		timer.stop()

func rest():
	hide()
	set_process(false)

func begin():
	elapsed = 0.0
	show()
	queue_redraw()
	set_process(true)

func _process(delta:float):
	elapsed += delta
	if elapsed<RUN:
		queue_redraw()
	else:
		rest()
		timer.start(BEAT-RUN)

# Độ sáng 0..1 quanh thời điểm giữa.
func bell(middle:float,half:float) -> float:
	var x := (elapsed-middle)/half
	return pow(cos(x*PI/2),2) if absf(x)<1 else 0.0

func spot(center:Vector2,extent:Vector2,color:Color,strength:float):
	if strength>0.01:
		draw_texture_rect(blob,Rect2(center-extent/2,extent),false,Color(color,strength))

func _draw():
	var warm := bell(GLOW.x,GLOW.y)
	spot(icon.get_center(),icon.size*1.5,GOLD,warm*0.9)
	spot(icon.get_center(),icon.size*0.8,Color.WHITE,warm*0.35)
	var way := inverse_lerp(SWEEP.x,SWEEP.y,elapsed)
	if way>0 and way<1:
		var strength := sin(way*PI)
		var from := Vector2(icon.end.x-20,name_area.end.y)
		var at := from.lerp(Vector2(name_area.end.x,name_area.end.y),ease(way,0.7))
		spot(at,Vector2(240,16),GOLD,strength)
		spot(at,Vector2(120,6),Color.WHITE,strength)
		spot(at,Vector2(150,name_area.size.y*1.6),GOLD,strength*0.35)
	if stars and stars.visible:
		var count:int = stars.full+int(stars.half)
		var side:float = 22*stars.scale.x
		for i in count:
			var strength := bell(lerpf(STARS.x,STARS.y,i/maxf(count-1,1)),0.24)
			if strength>0:
				var center:Vector2 = stars.position+Vector2(i*24+11,12)*stars.scale
				if stars.drawn:
					draw_texture_rect(stars.drawn[int(i==stars.full)],Rect2(center-Vector2.ONE*side/2,Vector2.ONE*side),false,Color(1,1,1,strength*0.8))
				spot(center,Vector2.ONE*side*1.7,GOLD,strength*0.75)
	if spark!=Vector2.INF:
		var strength := bell(FLASH.x,FLASH.y)
		spot(spark,Vector2(34,34)*strength,GOLD,strength)
		spot(spark,Vector2(56,5),Color.WHITE,strength)
		spot(spark,Vector2(5,56),Color.WHITE,strength)
