extends SceneTree
# Bảng Tán Gẫu trên khung dựng từ prefab (KiemTheMobile#292).
const Window_ = preload("res://src/ui/chat_window.gd")
const Fixture = preload("prefab_fixture.gd")
const CONTROLS := preload("res://tests/chat_controls.gd")
var failures := 0

# Bảng đã nhận bố cục mới ngay khi vào cây, để chạy lại các bài test hành vi của bảng cũ.
class Dressed extends "res://src/ui/chat.gd":
	static var plan := {}
	func _ready():
		super()
		dress(plan)

func _initialize():
	run.call_deferred()

func check(value:bool,label:String):
	if not value:
		failures += 1
		push_error("SCRIPT ERROR chat window: "+label)

static func plan(without:="") -> Dictionary:
	var made := Fixture.new()
	made.picture("Frame",[321,40,1588,999],{"anchor":[0.5,0.5,0.5,0.5]})
	made.button(Window_.CLOSE,[1480,0,103,99])
	made.scroll(Window_.FILTERS,[43,104,348,710])
	made.toggle(Window_.FILTER,[0,0,348,94],Window_.FILTERS,{"hidden":true})
	made.words(Window_.FILTER+"/Text",[0,0,348,94],{"wrap":true,"style":["upper"]})
	made.scroll(Window_.MESSAGE.get_base_dir(),[473,145,1034,551])
	made.words(Window_.MESSAGE,[0,0,1034,0],{"wrap":true,"align":["fill","top"]})
	made.put(Window_.MESSAGES,{"hold":true})
	made.button(Window_.LOCATE,[473,696,308,60])
	made.put(Window_.DRAFT.get_base_dir(),{"rect":[450,784,774,155]})
	made.put(Window_.DRAFT,{"rect":[20,15,734,125],"clip":true})
	made.button(Window_.CHANNEL,[43,864,281,74])
	made.picture(Window_.CHANNEL+"/Background",[0,0,281,74])
	made.words(Window_.CHANNEL+"/Text",[0,0,281,74],{"wrap":true})
	made.button(Window_.STICKER,[344,864,74,74])
	made.button(Window_.VOICE,[1244,868,74,74])
	made.button(Window_.SEND,[1334,868,195,74])
	made.button(Window_.CLEAR,[1244,784,285,70])
	made.picture(Window_.PICKER,[364,333,500,554],{"hidden":true})
	made.button(Window_.PICKER_CLOSE,[404,0,96,87])
	made.scroll(Window_.CHOICES,[26,229,446,210])
	made.toggle(Window_.CHOICE,[0,0,446,70],Window_.CHOICES,{"hidden":true})
	made.words(Window_.CHOICE+"/Text",[32,14,414,36])
	made.put(Window_.RECIPIENT.get_base_dir(),{"rect":[156,456,220,68]})
	made.put(Window_.RECIPIENT,{"rect":[17,7,186,55],"clip":true})
	made.button(Window_.CONFIRM,[388,456,85,68])
	made.picture(Window_.STICKERS,[364,313,694,574],{"hidden":true})
	made.button(Window_.STICKERS_CLOSE,[598,0,96,87])
	made.put(Window_.STICKER_LIST,{"rect":[18,228,661,325],"hold":true})
	made.picture(Window_.RECORDER,[1351,338,500,554],{"hidden":true})
	made.button(Window_.RECORDER_CLOSE,[404,0,96,87])
	made.toggle(Window_.RECORD,[319,222,100,100])
	made.button(Window_.PLAY,[319,322,100,100])
	made.button(Window_.VOICE_SEND,[150,447,200,70])
	for path in [Window_.DRAFT,Window_.RECIPIENT]:
		made.words(path+"/Text",[0,0,186,55])
		made.words(path+"/Placeholder",[0,0,186,55])
	return made.layout(without)

func opened(kind) -> Control:
	var ui = kind.new()
	root.add_child(ui)
	ui.show()
	ui.me = "Self"
	ui.layout(Vector2(root.size))
	return ui

func text(ui,path:String) -> String:
	var node:Control = ui.window.at(path)
	return node.get_parsed_text() if node is RichTextLabel else node.text

func old_pack():
	for layout in [{},plan(Window_.LOCATE),plan(Window_.RECORD),plan(Window_.STICKER_LIST),plan(Window_.DRAFT)]:
		Dressed.plan = layout
		var ui = opened(Dressed)
		ui.open()
		check(ui.window==null and ui.panel.size==Vector2(876,550) and ui.lines.is_visible_in_tree() and ui.filters.is_visible_in_tree() and ui.draft.is_visible_in_tree(),"bảng cũ")
		check(ui.voice.launch.is_visible_in_tree() and ui.voice.record.text=="Ghi âm","ghi âm của bảng cũ")
		ui.free()
	Dressed.plan = plan()

func talk():
	var ui = opened(Dressed)
	var window = ui.window
	check(ui.take_voice().is_empty() and ui.events.is_empty(),"dựng khung không phát sự kiện")
	ui.set_stickers(ImageTexture.create_from_image(Image.create(512,320,false,Image.FORMAT_RGBA8)))
	ui.open()
	await process_frame
	check(ui.panel.get_global_rect()==Rect2(Vector2.ZERO,root.size) and not ui.filters.is_visible_in_tree(),"phủ cả màn hình")
	check(window.tabs.map(func(row): return text(ui,row+"/Text"))==["TẤT CẢ","LÂN CẬN","ĐỘI NGŨ","MÔN PHÁI","GIA TỘC","BANG HỘI","THẾ GIỚI","LIÊN MÁY CHỦ","ĐẶC BIỆT","MẬT","HỆ THỐNG"],"cột kênh %s"%[window.tabs.map(func(row): return text(ui,row+"/Text"))])
	for path in [Window_.DRAFT,Window_.RECIPIENT]:
		check(not window.at(path+"/Placeholder").visible and not window.at(path+"/Text").visible,"chữ mẫu của ô nhập đã ẩn")
	for pair in [["Xa",5],["Đội",4]]:
		ui.append({1:"Bạn",3:pair[0],4:pair[1]})
	check(ui.lines.is_visible_in_tree() and ui.lines.get_parsed_text()=="[Lân cận] Bạn: Xa\n[Đội ngũ] Bạn: Đội","tin nhắn %s"%ui.lines.get_parsed_text())
	await Fixture.tap(root,window.press(window.tabs[2]))
	check(ui.lines.get_parsed_text()=="[Đội ngũ] Bạn: Đội" and window.press(window.tabs[2]).button_pressed and not window.press(window.tabs[0]).button_pressed,"lọc kênh Đội ngũ")
	await Fixture.tap(root,window.press(Window_.LOCATE))
	check(ui.events==[{"op":"share_location"}],"gửi vị trí")
	ui.events.clear()
	# Gửi tin ở kênh Môn phái.
	check(text(ui,Window_.CHANNEL+"/Text")=="Lân cận" and window.press(Window_.SEND).disabled,"kênh gửi ban đầu")
	await Fixture.tap(root,window.press(Window_.CHANNEL))
	check(ui.picker.is_visible_in_tree() and not window.at(window.offers[7]).visible and window.press(window.offers[5]).button_pressed,"mở khung chọn kênh")
	await Fixture.tap(root,window.press(window.offers[6]))
	check(not ui.picker.visible and ui.selected_channel==6 and text(ui,Window_.CHANNEL+"/Text")=="Môn phái","chọn kênh")
	ui.draft.text = "Chào"
	ui.draft.text_changed.emit("Chào")
	await Fixture.tap(root,window.press(Window_.SEND))
	check(ui.events==[{"op":"chat","channel":6,"to":"","content":"Chào"}] and window.press(Window_.SEND).disabled,"gửi tin %s"%[ui.events])
	ui.events.clear()
	# Tin mật.
	await Fixture.tap(root,window.press(Window_.CHANNEL))
	ui.recipient.text = "Lão Tướng"
	await Fixture.tap(root,window.press(Window_.CONFIRM))
	check(ui.selected_channel==7 and text(ui,Window_.CHANNEL+"/Text")=="Mật - [Lão Tướng]","tin mật %s"%text(ui,Window_.CHANNEL+"/Text"))
	await Fixture.tap(root,window.press(Window_.CHANNEL))
	check(not ui.choices[7].is_visible_in_tree(),"nút Mật cũ không hiện đè lên khung mới")
	check(window.at(window.offers[7]).visible and text(ui,window.offers[7]+"/Text")=="Mật - [Lão Tướng]" and window.press(window.offers[7]).button_pressed,"dòng Mật")
	await Fixture.tap(root,window.press(Window_.PICKER_CLOSE))
	check(not ui.picker.visible,"đóng khung chọn kênh")
	# Biểu tượng: khung riêng, tin nhắn vẫn hiện.
	await Fixture.tap(root,window.press(Window_.STICKER))
	check(ui.stickers.is_visible_in_tree() and ui.lines.is_visible_in_tree() and ui.stickers.item_count==148,"mở khung biểu tượng")
	ui.stickers.item_clicked.emit(3,Vector2.ZERO,MOUSE_BUTTON_LEFT)
	check(ui.draft.text=="#3" and not window.press(Window_.SEND).disabled,"chọn biểu tượng")
	await Fixture.tap(root,window.press(Window_.STICKERS_CLOSE))
	check(not ui.stickers.visible and not window.at(Window_.STICKERS).visible,"đóng khung biểu tượng")
	await record(ui)
	await Fixture.tap(root,window.press(Window_.CLEAR))
	check(ui.popup.dialog.visible,"hỏi trước khi xóa")
	ui.popup.dialog.accept.pressed.emit()
	check(ui.lines.get_parsed_text()=="","xóa tin nhắn")
	await Fixture.tap(root,window.press(Window_.CLOSE))
	check(ui.panel.visible and ui.popup.dialog.visible,"còn chữ chưa gửi thì hỏi")
	ui.popup.dialog.accept.pressed.emit()
	check(not ui.panel.visible and ui.draft.text=="","đóng")
	ui.free()

func record(ui):
	var window = ui.window
	ui.voice.browser = false
	await Fixture.tap(root,window.press(Window_.VOICE))
	check(ui.voice.panel.is_visible_in_tree() and window.press(Window_.VOICE_SEND).disabled and window.press(Window_.PLAY).disabled,"mở khung thu âm")
	await Fixture.tap(root,window.press(Window_.RECORD))
	check(window.press(Window_.RECORD).button_pressed and window.press(Window_.RECORD).text=="" and ui.voice.events.map(func(row): return row.op)==["voice_notice","voice_begin"],"bắt đầu thu %s"%[ui.voice.events])
	await Fixture.tap(root,window.press(Window_.RECORD))
	ui.voice.events.clear()
	ui.voice.completed(true)
	await Fixture.tap(root,window.press(Window_.PLAY))
	await Fixture.tap(root,window.press(Window_.VOICE_SEND))
	check(ui.take_voice()==[{"op":"voice_preview"},{"op":"voice_send","channel":7,"to":"Lão Tướng"},{"op":"voice_release"}] and not ui.voice.panel.visible,"nghe lại và gửi")

func screens():
	var ui = opened(Dressed)
	ui.open()
	for screen in [Vector2(1280,1153),Vector2(1280,800),Vector2(1560,720),Vector2(1280,720)]:
		ui.layout(screen)
		await process_frame
		for path in ["Frame",Window_.CLOSE,Window_.SEND,Window_.CLEAR,Window_.CHANNEL,Window_.PICKER,Window_.STICKERS,Window_.RECORDER]:
			check(Rect2(Vector2.ZERO,screen).encloses(ui.window.at(path).get_global_rect()),"%s nằm trong %s"%[path,screen])
	ui.free()

func real_pack():
	var layout := Fixture.real("chat_box")
	if layout.is_empty():
		print("SKIP real chat_box layout")
		return
	var window := Window_.new()
	check(window.build(layout),"prefab thật còn đủ node")
	window.free()
	print("PASS real chat_box layout")

func run():
	root.size = Vector2i(1280,720)
	await process_frame
	old_pack()
	CONTROLS.run(root,Dressed)
	await talk()
	await screens()
	real_pack()
	if failures==0:
		print("PASS chat window: old packs, channels, private chat, stickers, voice, clear, close and screen sizes")
	quit(failures)
