extends SceneTree
# Số bản hiện ở góc màn đăng nhập và trong bảng Thiết Lập (KiemTheMobile#313): đúng chữ đã ghi lúc đóng gói, nằm trọn một dòng,
# không đè nút, ô nhập hay chữ khác. Tablet 16:10, điện thoại 21:9 và Fold màn trong.
const View = preload("res://src/ui/view.gd")
const BuildName = preload("res://src/ui/build_name.gd")
const SIZES := [Vector2i(1920,1200),Vector2i(2520,1080),Vector2i(2504,2256)]
const LONGEST := "1.0.0.3-dev333-35b61929"
var failures := 0

func _initialize():
	verify.call_deferred()

func check(good:bool,what:String):
	if not good:
		failures += 1
		print("SCRIPT ERROR ",root.size," ",what)

# Phần chữ thật sự chiếm, theo toạ độ màn hình.
func ink(label:Label) -> Rect2:
	var span:Vector2 = label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size"))
	var left:float = label.size.x-span.x if label.horizontal_alignment==HORIZONTAL_ALIGNMENT_RIGHT else 0.0
	return label.get_global_transform()*Rect2(left,(label.size.y-span.y)/2,span.x,span.y)

func clear_of_others(build:Label,screen:Node,area:Rect2):
	var mine := ink(build)
	check(area.encloses(mine),"số bản ra ngoài: %s"%mine)
	for node:Control in screen.find_children("*","Control",true,false):
		if node==build or not node.is_visible_in_tree():
			continue
		if node is Label and node.text:
			check(not ink(node).intersects(mine),"đè chữ: "+node.text)
		elif node is BaseButton or node is Range or node is LineEdit or node is RichTextLabel:
			check(not node.get_global_rect().intersects(mine),"đè %s %s"%[node.get_class(),node.accessibility_name])

func verify():
	check(BuildName.text()=="Bản chạy từ mã nguồn","chạy từ mã nguồn mà hiện "+BuildName.text())
	ProjectSettings.set_setting(BuildName.SETTING,LONGEST)
	for size in SIZES:
		root.size = size
		var ui := View.new()
		root.add_child(ui)
		ui.startup.hide()
		ui.first_screen.hide()
		check(not ui.build.visible,"hiện số bản trước màn đăng nhập")
		for phase in ["guest","lost","authenticating"]:
			ui.show_session({"phase":phase,"role":0,"name":"","enabled":true})
			ui.layout(root.get_visible_rect().size,40)
			await process_frame
			check(ui.build.is_visible_in_tree() and ui.build.text=="Bản "+LONGEST,"thiếu số bản ở "+phase)
			check(ui.build.position.x>=40,"số bản nằm dưới tai thỏ")
			clear_of_others(ui.build,ui.form,root.get_visible_rect())
		ui.access.open("register")
		await process_frame
		clear_of_others(ui.build,ui.access,root.get_visible_rect())
		ui.show_session({"phase":"servers","role":0,"name":"","enabled":true,"servers":[],"recent":{}})
		check(not ui.build.visible,"số bản còn ở màn chọn máy chủ")
		var settings = ui.settings
		settings.show()
		settings.open([100,100,450,0,0,0,0,0,0,0,0,0,0,0,0])
		await process_frame
		check(settings.build.text=="Bản "+LONGEST and settings.build.get_line_count()==1,"số bản trong Thiết Lập: "+settings.build.text)
		clear_of_others(settings.build,settings.panel,settings.panel.get_global_rect())
		ui.free()
	ProjectSettings.set_setting(BuildName.SETTING,null)
	print("FAILED %d"%failures if failures else "PASS build name on the login screen and in the settings panel")
	quit(mini(failures,1))
