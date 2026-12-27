# Nhân vật chuyển động ở màn chọn và tạo: hiện ra từ mực loang một lần, rồi đứng thở lặp mãi. Một tấm tranh được
# live_role.gdshader uốn theo đồng hồ, nên màn bao nhiêu Hz thì có bấy nhiêu hình mỗi giây và vòng lặp luôn dài như nhau.
# Hình và số đo dựng ở repo Sketch, UI/ThuyMac/nhan-vat-dong.
extends Node2D

var data := {}
var time := 0.0
var body := Node2D.new()
var petals := Node2D.new()
var paint := ShaderMaterial.new()
var seeds := []

func _init():
	hide()
	set_process(false)
	paint.shader = preload("live_role.gdshader")
	body.material = paint
	body.draw.connect(draw_body)
	petals.draw.connect(draw_petals)
	add_child(body)
	add_child(petals)
	var random := RandomNumberGenerator.new()
	random.seed = 3
	for i in 11:
		seeds.append({"at":Vector2(random.randf_range(-330,120),random.randf_range(150,1150)),
			"speed":Vector2(random.randf_range(420,700),random.randf_range(120,300)),
			"angle":random.randf_range(0,TAU),"delay":random.randf_range(0,0.35)})

func start(next:Dictionary):
	data = next
	for part in ["body","charm","noise"]:
		paint.set_shader_parameter(part,data["image_"+part])
	for i in 4:
		paint.set_shader_parameter(["body_one","body_two","charm_one","charm_two"][i],data.waves[i])
	for key in ["frame","body","charm","field"]:
		var row:Array = data[key]
		paint.set_shader_parameter(key+"_box",Vector4(row[0],row[1],row[2],row[3]))
	paint.set_shader_parameter("center",Vector2(data.center[0],data.center[1]))
	# Gốc của node là gót chân.
	body.position = -Vector2(data.foot[0],data.foot[1])
	petals.position = body.position
	body.queue_redraw()
	replay()
	show()

func stop():
	hide()
	set_process(false)
	data = {}
	for key in ["body","charm","noise","body_one","body_two","charm_one","charm_two"]:
		paint.set_shader_parameter(key,null)

func replay():
	seek(0.0)
	set_process(true)

func _process(delta:float):
	# Giữ đồng hồ nhỏ để đứng lâu ở màn này vẫn mượt.
	var next := time+delta
	seek(next if next<data.reveal+data.loop else data.reveal+fmod(next-data.reveal,data.loop))

func seek(value:float):
	time = value
	var angle:float = TAU*(time-data.reveal)/data.loop
	paint.set_shader_parameter("wave",Vector4(cos(angle),sin(angle),cos(2*angle),sin(2*angle)))
	paint.set_shader_parameter("progress",clampf(time/data.reveal,0,1))
	petals.visible = time<data.reveal
	petals.queue_redraw()

func place(view:Vector2,ratio:float):
	# Nền kéo theo cả chiều cao màn, nên chân cũng theo chiều cao; nếu không, màn cao như tablet sẽ tụt khỏi mặt sân.
	position = Vector2(view.x/2,view.y*(1-data.base/1080.0))
	scale = Vector2.ONE*(data.stand/data.height*ratio)

func draw_body():
	if data:
		body.draw_rect(Rect2(data.frame[0],data.frame[1],data.frame[2],data.frame[3]),Color.WHITE)

func draw_petals():
	if not data:
		return
	var part:float = time/data.reveal
	for petal in seeds:
		var age:float = part-petal.delay
		var alpha := smoothstep(0.0,0.15,age)*(1-smoothstep(0.68,0.94,part))
		if alpha<=0.01:
			continue
		var width := 13*(0.35+0.65*absf(sin(petal.angle+7*part)))
		var edge := PackedVector2Array()
		for i in 20:
			var turn := TAU*i/20
			edge.append(Vector2(20*cos(turn),width*sin(turn)*(1-0.35*cos(turn))))
		petals.draw_set_transform(petal.at+Vector2(petal.speed.x*age*1.3,petal.speed.y*age+30*sin(petal.angle+8*part)),petal.angle+4*part)
		petals.draw_colored_polygon(edge,Color(0.84,0.36,0.41,0.92*alpha))
		edge.append(edge[0])
		petals.draw_polyline(edge,Color(0.47,0.14,0.2,0.8*alpha),2,true)
