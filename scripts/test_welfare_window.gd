extends SceneTree
# Bảng Phúc Lợi trên khung dựng từ prefab (KiemTheMobile#293). Không có gói thật thì chỉ thử việc chọn giữa hai bảng, phần
# còn lại cần đủ bố cục sáu tab của prefab.
const Window_ = preload("res://src/ui/welfare_window.gd")
const Fixture = preload("prefab_fixture.gd")
const Service = preload("res://src/infra/network/welfare.gd")
const Tabs = preload("res://src/infra/network/welfare_tabs.gd")
const Capture = preload("window_capture.gd")
const Proto = preload("res://src/infra/network/proto.gd")
const CONTENTS := Window_.TABS+"/Tab Contents"
var failures := 0

# Bảng đã nhận bố cục mới ngay khi vào cây, để chạy lại các bài test hành vi của bảng cũ.
class Dressed extends "res://src/ui/welfare.gd":
	static var plan := {}
	func _ready():
		super()
		dress(plan)

func _initialize():
	run.call_deferred()

func check(value:bool,label:String):
	if not value:
		failures += 1
		push_error("SCRIPT ERROR welfare window: "+label)

func plan(without:="") -> Dictionary:
	var made := Fixture.new()
	var content := Window_.TABS+"/Tab Headers/Viewport/Content"
	made.picture("Frame",[331,93,1567,894],{"anchor":[0.5,0.5,0.5,0.5]})
	made.button(Window_.CLOSE,[1452,-7,100,100])
	made.put(Window_.TABS,{"rect":[0,0,1567,894],"tabs":range(6).map(func(i): return {"header":content+"/Tab %d"%i,"content":CONTENTS+"/Tab %d"%i,"off":"a/off","on":"a/on"})})
	made.scroll(content,[109,123,314,725])
	for i in 6:
		var path := content+"/Tab %d"%i
		made.put(path,{"rect":[0,101*i,314,81],"toggle":{"on":false}})
		made.picture(path+"/Background",[0,0,314,81])
		made.picture(path+Window_.HINT,[282,0,32,32])
		made.put(CONTENTS+"/Tab %d"%i,{"rect":[0,0,1083,782]})
	return made.layout(without)

func opened() -> Control:
	var ui := Dressed.new()
	root.add_child(ui)
	ui.show()
	ui.layout(Vector2(root.size))
	return ui

func old_pack():
	# Gói #292 trở về trước có khung nhưng chưa có chỗ đặt của các tab.
	for layout in [{},plan(CONTENTS+"/Tab 3"),plan(Window_.CLOSE),plan(Window_.TABS+"/Tab Headers/Viewport/Content/Tab 3")]:
		Dressed.plan = layout
		var ui = opened()
		ui.open_window()
		check(ui.window==null and ui.panel.size==Vector2(900,480) and ui.close.is_visible_in_tree() and ui.tabs[850].is_visible_in_tree() and ui.recharge.position==Vector2(15,80),"bảng cũ")
		ui.free()
	var window := Window_.new()
	check(window.build(plan()),"đủ node thì dùng khung mới")
	window.free()

func behaviour():
	for name in ["welfare_slots","welfare_hints","welfare_tabs","recharge","milestones","monthly"]:
		var ui = opened()
		if name in ["milestones","monthly"]:
			load("res://tests/%s.gd"%name).check(ui)
		else:
			load("res://tests/%s.gd"%name).check(ui,(Tabs if name=="welfare_tabs" else Service).new(),Proto)
		ui.free()

# Sáu tab đều mở được bằng nút bên trái, nút và danh sách trong từng tab không chồng nhau.
func six_tabs():
	var ui = opened()
	var window = ui.window
	var driver := Tabs.new()
	ui.open_window()
	await process_frame
	check(ui.panel.get_global_rect()==Rect2(Vector2.ZERO,root.size) and not ui.close.is_visible_in_tree() and not ui.tabs[637].is_visible_in_tree(),"phủ cả màn hình, ẩn tab cũ")
	var data := Capture.welfare_packets([37,37,37,37,37,37,37,37])
	for code in [541,543,553,634,850,637]:
		var index:int = ui.tabs.keys().find(code)
		ui.events.clear()
		await Fixture.tap(root,window.press(window.tab(index).header))
		# Ưu đãi nạp đã hỏi máy chủ lúc mở bảng nên không hỏi lại.
		check(ui.kind==code and ui.events==([] if code==637 else [{"op":"welfare","action":"open","kind":code}]),"mở tab %d: %s"%[code,ui.events])
		driver.request({"action":"open","kind":code},9)
		driver.receive(code,Proto.encode(data[code][0],data[code][1]),12,[],100)
		ui.receive(driver.snapshot(100),{"37":{"Name":"Food"}})
		await process_frame
		await process_frame
		check(ui.pages[code].is_visible_in_tree() and ui.pages.values().filter(func(page): return page.is_visible_in_tree()).size()==1,"chỉ hiện nội dung tab %d"%code)
		check(range(6).map(func(i): return window.press(window.tab(i).header).button_pressed).find(true)==index,"nút tab %d sáng"%code)
		apart(ui.pages[code],"tab %d"%code)
	check(ui.hints[637].get_parent()==window.at(window.tab(0).header) and ui.hints[637].is_visible_in_tree() and not window.at(window.tab(0).header+Window_.HINT).visible,"chấm báo trên tab")
	for activity in ui.bonus_pages:
		ui.open_bonus(activity)
		await process_frame
		check(ui.bonus_pages[activity].cards.size()==(1 if activity==1 else 6),"mục nạp %d"%activity)
		apart(ui.pages[637],"mục nạp %d"%activity)
	await Fixture.tap(root,window.press(window.tab(0).header))
	check(window.press(window.tab(0).header).button_pressed,"bấm lại tab đang mở thì tab vẫn sáng")
	await Fixture.tap(root,window.press(Window_.CLOSE))
	check(not ui.panel.visible and ui.kind==0,"đóng")
	ui.free()

# Các nút và danh sách cùng cha không được chồng nhau.
func apart(node:Control,label:String):
	var shown := node.get_children().filter(func(child): return child is Control and child.visible)
	for child in shown:
		apart(child,label)
	var solid := shown.filter(func(child): return child is BaseButton or child is ScrollContainer or child is RichTextLabel)
	for i in solid.size():
		for j in i:
			check(not solid[i].get_rect().grow(-1).intersects(solid[j].get_rect().grow(-1)),"%s: %s chồng %s"%[label,solid[i].get_rect(),solid[j].get_rect()])

func run():
	root.size = Vector2i(1280,720)
	await process_frame
	old_pack()
	Dressed.plan = Fixture.real("welfare")
	if Dressed.plan:
		behaviour()
		await six_tabs()
	else:
		print("SKIP real welfare layout")
	if failures==0:
		print("PASS welfare window: old packs, six tabs, hints, rewards and spacing")
	quit(failures)
