extends SceneTree
# Bảng Hảo Hữu trên khung dựng từ prefab (KiemTheMobile#291).
const Window_ = preload("res://src/ui/friends_window.gd")
const Fixture = preload("prefab_fixture.gd")
const Service = preload("res://src/infra/network/friends.gd")
const Proto = preload("res://src/infra/network/proto.gd")
const SCHOOLS := {"7":{"Name":"Thiên Vương","Elemental":3}}
var failures := 0

# Bảng đã nhận bố cục mới ngay khi vào cây, để chạy lại các bài test hành vi của bảng cũ.
class Dressed extends "res://src/ui/friends.gd":
	static var plan := {}
	func _ready():
		super()
		dress(plan)

func _initialize():
	run.call_deferred()

func check(value:bool,label:String):
	if not value:
		failures += 1
		push_error("SCRIPT ERROR friends window: "+label)

static func plan(without:="") -> Dictionary:
	var made := Fixture.new()
	made.picture("Frame",[321,40,1588,999],{"anchor":[0.5,0.5,0.5,0.5]})
	made.button(Window_.CLOSE,[1488,0,100,100])
	for i in 3:
		made.toggle(Window_.TABS[i],[51+245*i,108,220,65])
	made.put(Window_.GRID,{"rect":[54,224,1480,600],"flow":{"kind":"grid","padding":[0,0,0,0],"gap":[20.0,20.0]}})
	made.toggle(Window_.FRIEND,[0,0,730,186],Window_.GRID,{"hidden":true})
	made.picture(Window_.FRIEND+Window_.FACE,[5,5,119,120])
	made.words(Window_.FRIEND+Window_.NAME,[171,43,424,39],{"wrap":true})
	made.words(Window_.FRIEND+Window_.ONLINE,[603,43,92,39],{"wrap":true})
	made.words(Window_.FRIEND+Window_.LEVEL,[289,103,72,39],{"wrap":true})
	made.words(Window_.FRIEND+Window_.SCHOOL,[428,103,266,39],{"wrap":true})
	made.button(Window_.QUICK,[1253,880,230,65])
	made.button(Window_.BACK,[51,890,48,44])
	made.words(Window_.PAGE,[101,887,112,50],{"align":["center","middle"]})
	made.button(Window_.FORWARD,[215,890,48,44])
	made.picture(Window_.ASK,[0,0,2230,1080],{"hidden":true,"anchor":[0,0,1,1]})
	made.picture(Window_.ASK_FRAME,[638,118,954,845],{"anchor":[0.5,0.5,0.5,0.5]})
	made.button(Window_.ASK_CLOSE,[861,-7,100,100])
	made.scroll(Window_.ASK_LIST,[59,161,840,517])
	made.picture(Window_.GUEST,[0,0,840,100],{"hidden":true})
	made.toggle(Window_.GUEST+Window_.TICK,[18,15,70,70],Window_.ASK_LIST)
	made.words(Window_.GUEST+Window_.NAME,[122,25,360,50],{"wrap":true})
	made.words(Window_.GUEST+Window_.SCHOOL,[486,25,210,50],{"wrap":true})
	made.words(Window_.GUEST+Window_.LEVEL,[719,25,81,50],{"wrap":true})
	made.button(Window_.ACCEPT,[249,729,230,65])
	made.button(Window_.REJECT,[530,729,230,65])
	made.picture(Window_.MENU,[1115,540,293,158],{"hidden":true})
	made.button(Window_.INFO,[0,23,293,58])
	made.button(Window_.REMOVE,[0,85,293,58])
	return made.layout(without)

func opened(kind) -> Control:
	var ui = kind.new()
	root.add_child(ui)
	ui.show()
	ui.layout(Vector2(root.size))
	return ui

func contacts(count:int,type:=0,from:=0) -> Array:
	return range(from,from+count).map(func(i): return {1:i+1,2:100+i,3:"Bạn %d"%i,4:10+i,5:7,6:int(i%2==0),10:type,14:2})

func text(ui,path:String) -> String:
	return ui.window.at(path).text

func names(ui) -> Array:
	return ui.window.slots.filter(func(slot): return ui.window.at(slot).is_visible_in_tree()).map(func(slot): return text(ui,slot+Window_.NAME))

func old_pack():
	for layout in [{},plan(Window_.QUICK),plan(Window_.ACCEPT),plan(Window_.FRIEND+Window_.FACE),plan(Window_.REMOVE)]:
		Dressed.plan = layout
		var ui = opened(Dressed)
		ui.receive({"open":true,"contacts":contacts(3),"requests":[]},SCHOOLS)
		check(ui.window==null and ui.panel.size==Vector2(890,564) and ui.lines.is_visible_in_tree() and ui.tabs[3].is_visible_in_tree(),"bảng cũ")
		ui.free()
	Dressed.plan = plan()

func people():
	var ui = opened(Dressed)
	var window = ui.window
	var face := ImageTexture.create_from_image(Image.create(16,16,false,Image.FORMAT_RGBA8))
	ui.receive({"open":true,"contacts":contacts(8)+contacts(1,1,20),"requests":[]},SCHOOLS,{"2":{"SpriteName":"a"}},{"a":face})
	await process_frame
	check(ui.panel.get_global_rect()==Rect2(Vector2.ZERO,root.size) and not ui.lines.is_visible_in_tree() and not ui.tabs[3].is_visible_in_tree(),"phủ màn hình, không còn tab Lời mời")
	check(names(ui)==ui.shown.map(func(row): return row[3]) and names(ui)[0]=="Bạn 0" and text(ui,Window_.PAGE)==ui.heading.text,"trang đầu %s %s"%[names(ui),text(ui,Window_.PAGE)])
	var first:String = window.slots[0]
	check(text(ui,first+Window_.LEVEL)=="10" and text(ui,first+Window_.SCHOOL)=="Thiên Vương" and text(ui,first+Window_.ONLINE)=="[ONL]" and text(ui,window.slots[1]+Window_.ONLINE)=="[OFF]","dòng bạn bè")
	check(window.at(first+Window_.SCHOOL).get_theme_color("font_color")==Color("8abdff") and window.at(first+Window_.FACE).texture==face,"màu phái và hình đại diện")
	check(not window.at(window.slots[0]).get_global_rect().intersects(window.at(window.slots[1]).get_global_rect()) and not window.at(window.slots[0]).get_global_rect().intersects(window.at(window.slots[2]).get_global_rect()),"các ô không chồng nhau")
	# Sang trang rồi mở menu của một người.
	await Fixture.tap(root,window.press(Window_.FORWARD))
	check(ui.page==2 and names(ui)==ui.shown.map(func(row): return row[3]) and window.press(Window_.FORWARD).disabled,"trang sau %s"%[names(ui)])
	await Fixture.tap(root,window.press(Window_.BACK))
	check(ui.page==1 and window.press(Window_.BACK).disabled,"về trang đầu")
	await Fixture.tap(root,window.press(window.slots[1]))
	await process_frame
	var spot:Vector2 = window.press(window.slots[1]).get_global_rect().get_center()
	check(ui.popup.visible and ui.popup.global_position.distance_to(spot)<2,"menu hiện chỗ vừa bấm: %s, %s"%[ui.popup.global_position,spot])
	await Fixture.tap(root,window.press(Window_.INFO))
	check(ui.popup.events==[{"op":"people","action":"info","role":101}] and not ui.popup.visible,"xem thông tin %s"%[ui.popup.events])
	ui.popup.events.clear()
	await Fixture.tap(root,window.press(window.slots[1]))
	await Fixture.tap(root,window.press(Window_.REMOVE))
	check(ui.popup.events==[{"op":"friends","action":"remove","db":2}],"xóa bạn %s"%[ui.popup.events])
	ui.popup.events.clear()
	await Fixture.tap(root,window.press(Window_.TABS[1]))
	check(ui.kind==1 and names(ui)==["Bạn 20"] or ui.kind==1 and names(ui)==ui.shown.map(func(row): return row[3]),"tab Chặn %s"%[names(ui)])
	check(range(3).map(func(i): return window.press(Window_.TABS[i]).button_pressed)==[false,true,false],"tab Chặn sáng")
	await Fixture.tap(root,window.press(Window_.TABS[1]))
	check(window.press(Window_.TABS[1]).button_pressed,"bấm lại tab đang mở thì tab vẫn sáng")
	await Fixture.tap(root,window.press(Window_.CLOSE))
	check(not ui.panel.visible,"đóng")
	ui.free()

# Nút Kết Bạn Nhanh đi hết đường tới gói tin gửi máy chủ.
func quick():
	var ui = opened(Dressed)
	var window = ui.window
	var book := Service.new()
	book.receive(142,PackedByteArray(),9)
	for role in [31,32,33]:
		book.receive(146,Proto.encode("role_data_mini",{2:role,3:"Khách %d"%role,5:7,7:role}),9)
	ui.receive(book.snapshot().merged({"open":true},true),SCHOOLS)
	await Fixture.tap(root,window.press(Window_.QUICK))
	await process_frame
	check(ui.pending.is_visible_in_tree() and window.at(Window_.ASK_FRAME).is_visible_in_tree(),"mở khung lời mời")
	check(window.guests.map(func(row): return text(ui,row+Window_.NAME))==["Khách 31","Khách 32","Khách 33"],"danh sách lời mời")
	var ticks := func(): return window.guests.map(func(row): return window.press(row+Window_.TICK).button_pressed)
	check(ticks.call()==[true,false,false],"chọn sẵn người đầu %s"%[ticks.call()])
	await Fixture.tap(root,window.at(window.guests[1]))
	check(ticks.call()==[false,true,false] and ui.pending.selected[2]==32,"chọn người thứ hai %s"%[ticks.call()])
	await Fixture.tap(root,window.press(Window_.ACCEPT))
	check(ui.events.size()==1 and book.request(ui.events[0],9)==[143,"-1:32:Khách 32:0"],"gửi thêm bạn %s"%[ui.events])
	ui.events.clear()
	book.receive(143,Proto.encode("friend_data",{1:8,2:32,3:"Khách 32",10:0}),9)
	ui.receive(book.snapshot(),SCHOOLS)
	check(window.guests.size()==2 and ui.pending.visible and names(ui)==ui.shown.map(func(row): return row[3]),"thêm xong thì bỏ khỏi lời mời")
	await Fixture.tap(root,window.press(Window_.REJECT))
	check(ui.events.size()==1 and book.request(ui.events[0],9)==[145,"31"],"gửi từ chối %s"%[ui.events])
	ui.events.clear()
	for role in [31,33]:
		book.receive(145,("9:%d"%role).to_utf8_buffer(),9)
	ui.receive(book.snapshot(),SCHOOLS)
	await Fixture.tap(root,window.press(Window_.ACCEPT))
	check(window.guests.is_empty() and ui.events.is_empty() and ui.pending.warning.is_visible_in_tree() and ui.pending.warning.text!="","hết lời mời thì nhắc chọn người")
	await Fixture.tap(root,window.press(Window_.ASK_CLOSE))
	check(not ui.pending.visible and ui.panel.visible,"đóng khung lời mời, bảng vẫn mở")
	ui.free()

func screens():
	var ui = opened(Dressed)
	ui.receive({"open":true,"contacts":contacts(6),"requests":[]},SCHOOLS)
	ui.select(3)
	for screen in [Vector2(1280,1153),Vector2(1280,800),Vector2(1560,720),Vector2(1280,720)]:
		ui.layout(screen)
		await process_frame
		for path in ["Frame",Window_.CLOSE,Window_.QUICK,Window_.ASK_FRAME,Window_.ACCEPT]:
			check(Rect2(Vector2.ZERO,screen).encloses(ui.window.at(path).get_global_rect()),"%s nằm trong %s"%[path,screen])
	ui.free()

func real_pack():
	var layout := Fixture.real("friend_box")
	if layout.is_empty():
		print("SKIP real friend_box layout")
		return
	var window := Window_.new()
	check(window.build(layout),"prefab thật còn đủ node")
	window.free()
	print("PASS real friend_box layout")

func run():
	root.size = Vector2i(1280,720)
	await process_frame
	old_pack()
	preload("res://tests/contact_details.gd").run(root,Dressed,Service,Proto)
	await people()
	await quick()
	await screens()
	real_pack()
	if failures==0:
		print("PASS friends window: old packs, tabs, pages, faces, menu, quick friend requests and screen sizes")
	quit(failures)
