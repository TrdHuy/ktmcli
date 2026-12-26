extends SceneTree

# Chữ do server gửi có kèm thẻ của TextMesh Pro 3.0.6. Các hộp phải hiện như Unity:
# <br> là xuống dòng, <b> <i> <s> <u> là kiểu chữ, thẻ lạ và ngoặc vuông giữ nguyên.
const Markup = preload("res://src/ui/markup.gd")
const Codec = preload("res://src/infra/network/proto.gd")
const Frames = preload("res://tests/social_wire.gd")

# MainTaskManager.cs, lúc trả nhiệm vụ.
const TASK := ("<color=#00ff2a>Nhiệm Vụ :</color>Bái kiến<br><br><color=#00ff2a>Bạch Thu Lâm:</color>Ngươi đến rồi."
	+"<br><br><color=#ff0000>Mục Tiêu :</color>Gặp [Bạch Thu Lâm]")

const SLOGAN := "30 ngày có thể tích lũy hoàn trả <color=yellow>15.000 Đồng Khóa</color> và rất nhiều phần quá giá trị"

func _initialize():
	verify.call_deferred()

func shown(source:String) -> String:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.text = Markup.colors(source)
	var result := label.get_parsed_text()
	label.free()
	return result

func verify():
	# Đường thật: gói 50005 từ server vào phiên mạng rồi ra hộp thoại NPC.
	var driver = preload("res://src/infra/network/driver.gd").new()
	root.add_child(driver)
	# Không có socket, nên không để driver tự báo mất kết nối.
	driver.set_process(false)
	driver.active = true
	driver.ingest(Frames.frame(50005,Codec.encode("g2_c_lua_npcdialog",{1:1,2:7,3:TASK,4:{1:"Trả nhiệm vụ<br>(nhận thưởng)"}})))
	var talk = preload("res://src/ui/conversation.gd").new()
	root.add_child(talk)
	talk.display(driver.take_dialog())
	await process_frame
	await process_frame
	assert(talk.body.get_parsed_text()=="Nhiệm Vụ :Bái kiến\n\nBạch Thu Lâm:Ngươi đến rồi.\n\nMục Tiêu :Gặp [Bạch Thu Lâm]",
		talk.body.get_parsed_text())
	assert(talk.body.get_line_count()==5,"line breaks")
	assert(talk.content.get_child(0).get_child(0).get_parsed_text()=="Trả nhiệm vụ\n(nhận thưởng)","choice")
	talk.free()

	# QuanLienDauSoCap.lua: hộp nhập chữ của server có thẻ màu.
	driver.ingest(Frames.frame(50060,Codec.encode("g2_c_show_message_box",{1:3,2:2,3:"",4:"Nhập tên <color=yellow>chiến đội</color><br>tham dự",5:[]})))
	var box = preload("res://src/ui/message_box.gd").new()
	root.add_child(box)
	assert(driver.prompts.size()==1)
	box.present(driver.prompts[0])
	assert(box.rich.visible and not box.content.visible,"tagged prompt")
	assert(box.rich.get_parsed_text()=="Nhập tên chiến đội\ntham dự",box.rich.get_parsed_text())
	box.present({1:4,2:0,3:"Thông báo",4:"Ít hơn < 200 ký tự [b]",5:["0"]})
	assert(box.content.visible and not box.rich.visible and box.content.text=="Ít hơn < 200 ký tự [b]","plain prompt")
	box.free()

	# CardMonthManager.cs: câu giới thiệu Thẻ tháng.
	driver.role_id = 7
	driver.welfare.request({"action":"open","kind":850},7)
	driver.ingest(Frames.frame(850,Codec.encode("yue_ka_data",{1:false,2:1,3:"0",4:0,5:{1:[{1:1,2:"37,5"}]},7:SLOGAN})))
	var month = preload("res://src/ui/monthly.gd").new()
	root.add_child(month)
	var view:Dictionary = driver.welfare.snapshot()
	month.display(view,{},{},{})
	var line:String = month.slogan.get_parsed_text() if month.slogan is RichTextLabel else month.slogan.text
	assert(line=="30 ngày có thể tích lũy hoàn trả 15.000 Đồng Khóa và rất nhiều phần quá giá trị",line)
	assert(month.slogan.text.contains("[color=yellow]15.000 Đồng Khóa[/color]"),"slogan color")
	month.free()
	driver.free()

	# Quy tắc của TextMesh Pro.
	assert(Markup.colors("A<br>B<BR>C")=="A\nB\nC")
	assert(shown("A</br>B <b1> <x>")=="A</br>B <b1> <x>","unknown tags stay")
	assert(Markup.colors("<b>Đậm</b> <u>gạch</u>")=="[b]Đậm[/b] [u]gạch[/u]")
	# GuidWarManager.cs mở <b> mà không đóng, hoặc đóng chéo với <color>.
	assert(Markup.colors("<b><color=yellow>X")=="[b][color=yellow]X[/color][/b]")
	assert(Markup.colors("<b><color=red>X</b>Y</color>Z")=="[b][color=red]X[/color][/b][color=red]Y[/color]Z")
	assert(shown("<b><color=red>X</b>Y</color>Z</b></color>")=="XYZ")
	# Một NPC gửi "</color=#efd561>": tên thẻ vẫn là /color nên vẫn đóng màu.
	assert(Markup.colors("<color=red>X</color=#efd561>Y")=="[color=red]X[/color]Y")
	assert(shown("[b]A[/b]")=="[b]A[/b]","brackets are literal")
	print("PASS server text tags in dialogs")
	quit()
