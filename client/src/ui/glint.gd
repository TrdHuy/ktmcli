extends Control
# Vệt sáng lướt qua hình của một hint_button.gd, xong thì nghỉ hết nhịp rồi chạy lại (KiemTheMobile#300).
# Lúc nghỉ chỉ còn một Timer: node ẩn, không vẽ, không _process. Vẽ ở node con nên `material` của nút để trống cho hiệu ứng nhấn.
const Light = preload("glint.gdshader")
const RUN := 0.069                                           # phần của nhịp dành cho vệt chạy
const PATH := Vector2(-0.4,1.4)                              # tâm vệt lúc vào và lúc ra, ngoài hẳn hình

var picture:Texture2D                                        # hình của nút và chỗ của nó, top_functions.gd khai lúc mặc bộ hình
var area:Rect2
var beat:float                                               # giây, từ lần chạy này tới lần chạy sau
var first:float                                              # giây chờ trước lần chạy đầu
var elapsed := 0.0
var timer := Timer.new()
var playing := false

func _init(seconds:float,wait:float):
	beat = seconds
	first = wait
	mouse_filter = MOUSE_FILTER_IGNORE
	material = ShaderMaterial.new()
	material.shader = Light
	timer.one_shot = true
	timer.timeout.connect(begin)
	add_child(timer)

func _ready():
	rest()                                                   # Godot tự bật _process khi node vào cây

func play(on:bool):
	if playing==on:
		return
	playing = on
	rest()
	if on:
		timer.start(first)
	else:
		timer.stop()

func rest():
	hide()
	set_process(false)

func begin():
	elapsed = 0.0
	place()
	show()
	queue_redraw()
	set_process(true)

func place():
	material.set_shader_parameter("at",lerpf(PATH.x,PATH.y,ease(elapsed/(beat*RUN),0.75)))

func _process(delta:float):
	elapsed += delta
	if elapsed<beat*RUN:
		place()
	else:
		rest()
		timer.start(beat*(1.0-RUN))

func _draw():
	if picture:
		draw_texture_rect(picture,area,false)
