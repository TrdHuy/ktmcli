extends SceneTree
# Bảng Hộp Thư trên khung dựng từ prefab (KiemTheMobile#290).
const Window_ = preload("res://src/ui/mail_window.gd")
const Fixture = preload("prefab_fixture.gd")
const Mail = preload("res://src/ui/mail.gd")
const Service = preload("res://src/infra/network/mail.gd")
const Proto = preload("res://src/infra/network/proto.gd")
const Field = preload("res://src/game/field.gd")
var failures := 0

# Bảng đã nhận bố cục mới ngay khi vào cây, để chạy lại các bài test hành vi của bảng cũ.
class Dressed extends "res://src/ui/mail.gd":
	static var plan := {}
	func _ready():
		super()
		dress(plan)

func _initialize():
	run.call_deferred()

func check(value:bool,label:String):
	if not value:
		failures += 1
		push_error("SCRIPT ERROR mail window: "+label)

static func plan(without:="") -> Dictionary:
	var made := Fixture.new()
	made.picture("Frame",[321,40,1588,999],{"anchor":[0.5,0.5,0.5,0.5]})
	made.button(Window_.CLOSE,[1488,0,100,100])
	made.put("Frame/Mail Title Box",{"rect":[539,109,990,67]})
	made.put("Frame/Mail Sender Box",{"rect":[539,193,990,67]})
	made.put("Frame/Bound Token Box",{"rect":[539,651,468,59]})
	made.put("Frame/Bound Money Box",{"rect":[1029,651,468,59]})
	made.words(Window_.SUBJECT,[208,8,721,50])
	made.words(Window_.SENDER,[208,11,722,50])
	made.words(Window_.COINS,[16,4,435,50])
	made.words(Window_.SILVER,[16,4,435,50])
	made.scroll(Window_.WORDS.get_base_dir(),[571,310,930,296])
	made.words(Window_.WORDS,[0,0,930,0],{"wrap":true,"align":["fill","top"]})
	made.put(Window_.MESSAGE,{"hold":true})
	made.scroll(Window_.ITEM.get_base_dir(),[740,730,758,120],{"kind":"row","padding":[0,0,0,0],"gap":20.0})
	made.picture(Window_.ITEM,[0,0,120,120])
	made.put(Window_.GOODS,{"hold":true})
	made.button(Window_.CLAIM,[1055,886,220,65])
	made.button(Window_.REMOVE,[1309,886,220,65])
	made.scroll(Window_.LIST,[40,110,434,841])
	made.button(Window_.LETTER,[0,0,434,140],{"hidden":true})
	made.picture(Window_.LETTER+Window_.UNREAD)
	made.picture(Window_.LETTER+Window_.READ)
	made.put(Window_.LETTER+"/Mail State Box",{"rect":[29,25,90,90]})
	made.words(Window_.LETTER+Window_.PARTS[0],[131,17,276,39],{"overflow":"clip","size":30.0})
	made.words(Window_.LETTER+Window_.PARTS[1],[189,56,219,39],{"overflow":"clip","size":30.0})
	made.words(Window_.LETTER+Window_.PARTS[2],[122,101,303,39],{"overflow":"clip","align":["right","top"]})
	var layout := made.layout(without)
	layout.sprites[Window_.OPENED] = [4,0,8,8]
	return layout

func opened(kind) -> Control:
	var ui = kind.new()
	root.add_child(ui)
	ui.show()
	ui.layout(Vector2(root.size))
	return ui

func letter(id:int,extra:={}) -> Dictionary:
	return {1:id,2:9,3:"Người gửi %d"%id,4:"2024-02-01 07:14:33",8:0,10:0,11:"Thư %d"%id,12:"",13:0,14:0,15:[]}.merged(extra,true)

func text(ui,path:String) -> String:
	var node:Control = ui.window.at(path)
	return node.get_parsed_text() if node is RichTextLabel else node.text

func old_pack():
	for layout in [{},plan(Window_.LETTER),plan(Window_.CLAIM),plan(Window_.SILVER),plan(Window_.ITEM)]:
		Dressed.plan = layout
		var ui = opened(Dressed)
		ui.receive({"open":true,"selected":7,"letters":[letter(7,{12:"Chào"})]})
		check(ui.window==null and ui.panel.size==Vector2(800,480) and ui.rows.is_visible_in_tree() and ui.message.is_visible_in_tree(),"bảng cũ")
		check(ui.claim.text=="Nhận tất cả" and ui.claim.is_visible_in_tree() and not ui.remove.disabled,"nút của bảng cũ")
		ui.free()
	Dressed.plan = plan()

# Các bài test hành vi có sẵn phải đạt y nguyên trên khung mới.
func behaviour():
	preload("res://tests/mail_attachments.gd").run(root,Dressed,Field,Service,Proto)
	var ui = opened(Dressed)
	var box := Service.new()
	preload("res://tests/mail_rows.gd").check(ui,box,Proto)
	ui.free()

func letters():
	var ui = opened(Dressed)
	var window = ui.window
	ui.receive({"open":true,"selected":0,"letters":[]})
	await process_frame
	check(ui.panel.get_global_rect()==Rect2(Vector2.ZERO,root.size) and not ui.rows.visible,"hộp thư trống vẫn đủ khung")
	for path in [Window_.SUBJECT,Window_.SENDER,Window_.COINS,Window_.SILVER,Window_.CLAIM,Window_.REMOVE]:
		check(window.at(path).is_visible_in_tree(),"thấy "+path)
	check(ui.claim.disabled and ui.remove.disabled,"không có thư thì khóa hai nút")
	var today := Time.get_date_dict_from_system()
	var now := "%04d-%02d-%02d 12:30:00"%[today.year,today.month,today.day]
	var state := {"open":true,"selected":0,"letters":[letter(7),letter(8,{4:now,8:1,11:"Thư có tiêu đề rất dài để thử xem có bị cắt mất phần cuối hay không"})]}
	ui.receive(state)
	await process_frame
	var row := func(id,part): return text(ui,window.letters[id]+part)
	check(row.call(7,Window_.PARTS[0])=="Thư 7" and row.call(7,Window_.PARTS[1])=="Người gửi 7" and row.call(7,Window_.PARTS[2])=="01/02/2024 - 07:14","dòng thư cũ")
	check(row.call(8,Window_.PARTS[2])=="12:30","thư hôm nay chỉ ghi giờ %s"%row.call(8,Window_.PARTS[2]))
	check(window.at(window.letters[7]+Window_.UNREAD).visible and not window.at(window.letters[7]+Window_.READ).visible and window.at(window.letters[8]+Window_.READ).visible,"phong bì")
	var long:Label = window.at(window.letters[8]+Window_.PARTS[0])
	check(long.get_visible_line_count()==1 and long.get_theme_font_size("font_size")<=ceili(30*Window_.SMALL) and long.text_overrun_behavior==TextServer.OVERRUN_TRIM_WORD_ELLIPSIS,"tiêu đề dài thu nhỏ rồi cắt: %d dòng, cỡ %d"%[long.get_visible_line_count(),long.get_theme_font_size("font_size")])
	for part in [Window_.PARTS[0],Window_.PARTS[1]]:
		check(window.at(window.letters[7]+part).get_visible_line_count()==1,"chữ ngắn vẫn hiện dù ô thấp hơn một dòng: "+part)
	await Fixture.tap(root,window.press(window.letters[8]))
	check(ui.events==[{"op":"mail","action":"read","id":8}],"đọc thư %s"%[ui.events])
	ui.events.clear()
	state.selected = 8
	state.letters[1].merge({10:1,12:"<color=yellow>Quà</color>\n"+"Chữ dài. ".repeat(400),13:1,14:12003,15:[{1:1}]},true)
	state.attachments = [{"id":37,"name":"Quả","count":2,"icon":[],"color":Color.WHITE,"source":{2:37,9:2}},{"id":38,"name":"Lá","count":1,"icon":[],"color":Color.WHITE,"source":{2:38,9:1}}]
	ui.receive(state)
	await process_frame
	await process_frame
	check(text(ui,Window_.SUBJECT)==state.letters[1][11] and text(ui,Window_.SENDER)=="Người gửi 8","tiêu đề, người gửi")
	check(text(ui,Window_.COINS)=="1" and text(ui,Window_.SILVER)=="1 Vạn 2003","đồng khóa, bạc khóa")
	check(ui.message.is_visible_in_tree() and ui.message.get_parsed_text().begins_with("Quà") and ui.message.size.y>window.pane.size.y,"thư dài cuộn được")
	check(window.at(window.letters[8]).texture.region==Rect2(4,0,8,8) and window.at(window.letters[7]).texture.region==Rect2(8,0,8,8),"thư đang mở sáng hơn")
	check(ui.slots.get_child_count()==2 and ui.slots.get_child(0).size==Vector2(120,120) and ui.slots.get_child(0).is_visible_in_tree(),"hai món đính kèm")
	await Fixture.tap(root,ui.slots.get_child(1))
	check(ui.events==[{"op":"inspect_item","row":{2:38,9:1}}],"xem món đính kèm")
	ui.events.clear()
	await Fixture.tap(root,window.press(Window_.CLAIM))
	await Fixture.tap(root,window.press(Window_.REMOVE))
	check(ui.events==[{"op":"mail","action":"claim","id":8},{"op":"mail","action":"delete","id":8}],"nhận và xóa %s"%[ui.events])
	ui.events.clear()
	# Nhận xong: hết tiền, hết đồ, nút Nhận khóa lại nhưng vẫn xóa được.
	state.letters[1].merge({10:0},true)
	state.attachments = []
	ui.receive(state)
	check(ui.claim.disabled and not ui.remove.disabled and text(ui,Window_.COINS)=="" and ui.slots.get_child_count()==0,"sau khi nhận")
	await Fixture.tap(root,window.press(Window_.CLOSE))
	check(not ui.panel.visible and window.letters.is_empty() and text(ui,Window_.SUBJECT)=="","đóng thì xóa sạch")
	ui.free()

func screens():
	var ui = opened(Dressed)
	ui.receive({"open":true,"selected":0,"letters":[letter(7)]})
	for screen in [Vector2(1280,1153),Vector2(1280,800),Vector2(1560,720),Vector2(1280,720)]:
		ui.layout(screen)
		await process_frame
		for path in ["Frame",Window_.CLOSE,Window_.CLAIM,Window_.REMOVE]:
			check(Rect2(Vector2.ZERO,screen).encloses(ui.window.at(path).get_global_rect()),"%s nằm trong %s"%[path,screen])
	ui.free()

func real_pack():
	var layout := Fixture.real("mail_box")
	if layout.is_empty():
		print("SKIP real mail_box layout")
		return
	var window := Window_.new()
	check(window.build(layout) and layout.sprites.has(Window_.OPENED),"prefab thật còn đủ node")
	window.free()
	print("PASS real mail_box layout")

func run():
	root.size = Vector2i(1280,720)
	await process_frame
	old_pack()
	behaviour()
	await letters()
	await screens()
	real_pack()
	if failures==0:
		print("PASS mail window: old packs, empty box, rows, long text, funds, attachments, claim, delete and screen sizes")
	quit(failures)
