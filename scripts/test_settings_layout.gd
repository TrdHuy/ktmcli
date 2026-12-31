extends SceneTree

# Bảng Thiết Lập phải đọc và bấm được đủ mọi mục ngay khi mở, không cần vuốt (KiemTheMobile#257): Fold màn trong,
# tablet 1920×1200, điện thoại 20:9 và 16:9.
const View = preload("res://src/ui/view.gd")
const SIZES := [Vector2i(2504,2256),Vector2i(1920,1200),Vector2i(2400,1080),Vector2i(1280,720)]
var ui
var failures := 0

func _initialize():
	verify.call_deferred()

func check(good:bool,what:String):
	if not good:
		failures += 1
		print("SCRIPT ERROR ",root.size," ",what)

func frames(count:=2):
	for i in count:
		await process_frame

func tap(control:Control):
	for pressed in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform()*(control.get_global_transform()*(control.size/2))
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames()

# Phần chữ thật sự chiếm, theo toạ độ màn hình.
func ink(label:Label) -> Rect2:
	var span:Vector2 = label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size"))
	return label.get_global_transform()*Rect2(0,(label.size.y-span.y)/2,span.x,span.y)

# Phần màn hình còn lại cho một nút sau khi mọi khung cắt hình ở trên nó đã cắt.
func window(control:Control) -> Rect2:
	var area := root.get_visible_rect()
	var node := control.get_parent()
	while node is Control:
		if node.clip_contents or node is ScrollContainer:
			area = area.intersection(node.get_global_rect())
		node = node.get_parent()
	return area.grow(0.5)

func labels(node:Node) -> Array:
	return node.find_children("*","Label",true,false).filter(func(item): return item.is_visible_in_tree() and item.text)

func layout():
	var settings = ui.settings
	var frame:Rect2 = settings.panel.get_global_rect()
	for label in labels(settings.panel):
		check(window(label).encloses(ink(label)),"chữ bị cắt: "+label.text)
		check(frame.encloses(ink(label)),"chữ ra ngoài khung: "+label.text)
		check(label.get_line_count()==1,"chữ xuống dòng: "+label.text)
	for tip in settings.panel.find_children("*","RichTextLabel",true,false):
		check(tip.get_content_height()<=tip.size.y,"lời khuyến nghị cao %d trong ô %d"%[tip.get_content_height(),tip.size.y])
	for button in settings.panel.find_children("*","Button",true,false):
		if button.is_visible_in_tree():
			check(window(button).encloses(button.get_global_rect()),"nút bị cắt: "+button.tooltip_text+button.accessibility_name)
	# Không ô nào nằm đè lên ô khác hay lên nút khác.
	var buttons:Array = settings.panel.find_children("*","Button",true,false).filter(func(item): return item.is_visible_in_tree())
	for i in buttons.size():
		for j in i:
			check(not buttons[i].get_global_rect().grow(-0.5).intersects(buttons[j].get_global_rect()),
				"hai nút chồng nhau: %s, %s"%[buttons[i].accessibility_name+buttons[i].text,buttons[j].accessibility_name+buttons[j].text])

# Bấm vào giữa từng ô: ô đó đổi, các ô khác giữ nguyên.
func taps():
	var settings = ui.settings
	for index in settings.OPTIONS:
		await tap(settings.controls[index])
		var on:Array = settings.OPTIONS.filter(func(i): return settings.controls[i].button_pressed)
		check(on==[index],"bấm ô '%s' thì bật %s"%[settings.TITLES[index],on])
		settings.controls[index].button_pressed = false
	settings.events.clear()
	for name in settings.feels:
		await tap(settings.feels[name])
	check(settings.events==[{"op":"save_feel","vibration":true,"calm":false},{"op":"save_feel","vibration":true,"calm":true}],
		"bấm Rung rồi Giảm chuyển động: %s"%[settings.events])
	check(not settings.OPTIONS.any(func(i): return settings.controls[i].button_pressed),"hai nút trên máy không đổi ô gửi server")

func verify():
	for size in SIZES:
		root.size = size
		ui = View.new()
		root.add_child(ui)
		ui.startup.hide()
		ui.first_screen.hide()
		await frames()
		ui.layout(root.get_visible_rect().size)
		var settings = ui.settings
		settings.show()
		var values := []
		for i in settings.controls.size():
			values.append(0)
		# Chữ dài nhất của các dòng có số.
		values[0] = 100
		values[1] = 100
		values[2] = 450
		settings.open(values)
		await frames()
		layout()
		await taps()
		ui.free()
	print("FAILED %d"%failures if failures else "PASS settings panel shows every caption without a swipe on four screens")
	quit(mini(failures,1))
