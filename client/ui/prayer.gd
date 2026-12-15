extends Control

var launch := Button.new()
var panel := Panel.new()
var history := RichTextLabel.new()
var turns := Label.new()
var begin := Button.new()
var take := Button.new()
var arrow := Line2D.new()
var signs := []
var events := []

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.position = Vector2(930,180)
	launch.size = Vector2(126,45)
	launch.text = "Chúc phúc"
	launch.pressed.connect(request.bind(0))
	add_child(panel)
	panel.size = Vector2(840,500)
	panel.hide()
	var close := Button.new()
	for row in [[turns,28,14,490,48],[close,682,14,128,48],[begin,180,416,202,55],
			[take,430,416,202,55],[history,370,78,442,310]]:
		panel.add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	close.text = "Đóng"
	close.pressed.connect(panel.hide)
	begin.text = "Chúc phúc"
	take.text = "Nhận thưởng"
	begin.pressed.connect(request.bind(1))
	take.pressed.connect(request.bind(2))
	for i in 5:
		var tag := Label.new()
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.size = Vector2(90,32)
		tag.position = Vector2(137,211)+Vector2.UP.rotated(deg_to_rad(i*72+36))*135
		panel.add_child(tag)
		signs.append(tag)
	panel.add_child(arrow)
	arrow.position = Vector2(182,227)
	arrow.points = PackedVector2Array([Vector2.ZERO,Vector2(0,-103),Vector2(-9,-88),Vector2(9,-88),Vector2(0,-103)])
	arrow.width = 4
	arrow.default_color = Color("ffcf68")

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func request(action:int):
	events.append({"op":"prayer","action":action})

func point(angle:float,index:int):
	arrow.rotation_degrees = angle
	for i in signs.size():
		signs[i].modulate = Color("ffcf68") if index==i+1 else Color.WHITE

func display(data:Dictionary,text:String,labels:Array):
	if data.action==0:
		panel.show()
	for i in signs.size():
		signs[i].text = labels[i]
	turns.text = "Số lượt còn lại: %d"%data.left
	history.text = text
	begin.disabled = not data.start
	take.disabled = not data.claim

func lock():
	begin.disabled = true
	take.disabled = true
