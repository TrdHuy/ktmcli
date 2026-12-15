extends ColorRect

const Countdown = preload("res://ui/countdown.gd")

var panel := Panel.new()
var notice := RichTextLabel.new()
var clock := Label.new()
var buttons := []
var events := []
var last_second := -1
var elapsed := 0.0
var expired := false

func _ready():
	hide()
	color = Color("0a0c1180")
	add_child(panel)
	panel.size = Vector2(650,310)
	panel.add_child(notice)
	notice.position = Vector2(30,24)
	notice.size = Vector2(590,115)
	notice.add_theme_font_size_override("normal_font_size",22)
	panel.add_child(clock)
	clock.position = Vector2(0,150)
	clock.size = Vector2(650,50)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.add_theme_font_size_override("font_size",25)
	for i in 3:
		var choice := Button.new()
		choice.text = ["Về thành","Hồi sinh tại chỗ","Dùng thuốc hồi sinh"][i]
		choice.position = Vector2(19+i*207,222)
		choice.size = Vector2(198,60)
		choice.pressed.connect(choose.bind(i+1))
		panel.add_child(choice)
		buttons.append(choice)

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func update_prompt(change:Dictionary):
	if change.is_empty():
		return
	if change.has("close"):
		if visible and OS.is_debug_build():
			print("REVIVAL_CLOSED")
		hide()
		events.clear()
		return
	if not visible:
		elapsed = 0
		expired = false
		show()
	notice.text = RegEx.create_from_string("</?(?:color|size|b|i)(?:=[^>]+)?>").sub(change.message,"",true)
	buttons[1].disabled = not change.allowed
	_process(0)
	if OS.is_debug_build():
		print("REVIVAL_OPEN ",change.allowed)

func choose(method:int):
	if visible and method in [1,2,3] and not buttons[method-1].disabled:
		events.append({"op":"revive","method":method})

func _process(dt:float):
	if not visible or expired:
		return
	elapsed += dt
	var left := maxi(0,300-floori(elapsed))
	if left!=last_second:
		last_second = left
		clock.text = "Tự động về thành sau %s"%Countdown.display(left)
	if elapsed>=301:
		expired = true
		choose(1)
