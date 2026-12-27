extends Control

const Spans = preload("name_spans.gd")
var launch := Button.new()
var tools := HBoxContainer.new()
var prompt := Panel.new()
var value := LineEdit.new()
var numbers := preload("decision_popup.gd").new()
var donation := Button.new()
var contribution := 0
var hint := Label.new()
var send := Button.new()
var cancel := Button.new()
var action := ""
var last := {}
var land := preload("guild_land.gd").new()
var board := preload("guild_board.gd").new()
var actions := HBoxContainer.new()
var list := preload("guild_members.gd").new()
var members := Button.new()
var panel := Panel.new()
var name_box := LineEdit.new()
var summary := Label.new()
var create := Button.new()
var close := Button.new()
var page := ""
var events := []

# Hình của bộ Thủy Mặc các bảng bang hội cần, xem kit.gd. SIGNS: hình ở đầu trái của nút.
const SIGNS := {"donate":"xa-hoi/dong_gop","withdraw":"chung/bac","profit":"xa-hoi/loi_tuc","slogan":"xa-hoi/ton_chi","quit":"xa-hoi/roi_bang",
	"shares":"xa-hoi/loi_tuc","vote":"xa-hoi/bo_phieu","land":"xa-hoi/lanh_tho"}
const ART := ["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/khung_noi_dung","chung/khung_hop_thoai","chung/dong_ds",
	"chung/dong_ds_chon","chung/o_nhap","chung/nut_dong","chung/nut_chinh","chung/nut_phu","chung/nut_khoa","chung/nut_nguy_hiem","chung/nut_nho",
	"chung/nut_mui_ten_xuong","chung/khung_menu","chung/o_tron","chung/o_tron_co","chung/bac","xa-hoi/gia_huy","xa-hoi/dong_gop",
	"xa-hoi/loi_tuc","xa-hoi/ton_chi","xa-hoi/roi_bang","xa-hoi/bo_phieu","xa-hoi/lanh_tho"]
var kit = null
var crest:Control                                           # gia huy và khung của phần tóm tắt, chỉ có ở trang chính

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	kit.ground(panel,"Bang Hội",Rect2(-20,-62,840,562))
	crest = kit.place(Control.new(),Rect2(Vector2.ZERO,panel.size))
	panel.add_child(crest)
	panel.move_child(crest,1)
	crest.add_child(kit.panel("chung/khung_noi_dung",Rect2(10,12,622,308),0.4))
	crest.add_child(kit.picture("xa-hoi/gia_huy",Rect2(648,84,128,180)))
	crest.visible = page=="home"
	summary.add_theme_constant_override("line_spacing",-3)
	kit.write(summary,kit.TEXT,23)
	kit.entry(name_box,26)
	kit.symbol(close,"chung/nut_dong",46)
	kit.button(create,"chung/nut_chinh",27)
	kit.button(members,"chung/nut_phu",23,kit.INK)
	for i in 5:
		mark(tools.get_child(i),["donate","withdraw","profit","slogan","quit"][i])
	for i in 3:
		mark(actions.get_child(i),["shares","vote","land"][i])
	prompt.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	prompt.add_theme_stylebox_override("panel",kit.box("chung/khung_hop_thoai",0.5))
	kit.write(hint,kit.TEXT,23)
	hint.position += Vector2(16,12)
	hint.size.x = 490
	kit.entry(value,24)
	kit.button(donation,"chung/o_nhap",26,kit.INK)
	kit.button(send,"chung/nut_chinh",26)
	kit.button(cancel,"chung/nut_phu",26,kit.INK)
	for page_view in [land,board,list]:
		page_view.dress(kit)

func mark(button:Button,key:String):
	var risky := key=="quit"
	kit.button(button,"chung/nut_nguy_hiem" if risky else "chung/nut_phu",21,kit.CREAM if risky else kit.INK)
	button.add_child(kit.picture(SIGNS[key],Rect2(-7,button.custom_minimum_size.y/2-18,36,36)))

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.position = Vector2(540,180)
	launch.size = Vector2(126,45)
	launch.text = "Bang hội"
	launch.pressed.connect(func(): events.append({"op":"guild","action":"open","launcher":true}))
	add_child(panel)
	panel.hide()
	panel.size = Vector2(800,480)
	panel.add_child(members)
	members.position = Vector2(20,400)
	members.size = Vector2(165,55)
	members.text = "Thành viên"
	members.pressed.connect(child.bind("members"))
	for node in [summary,close,name_box,create]:
		panel.add_child(node)
	close.position = Vector2(640,12)
	close.size = Vector2(140,50)
	close.text = "Đóng"
	close.pressed.connect(panel.hide)
	summary.position = Vector2(24,24)
	summary.size = Vector2(600,300)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_box.position = Vector2(120,160)
	name_box.size = Vector2(560,54)
	name_box.placeholder_text = "Tên bang hội"
	name_box.max_length = 20
	create.position = Vector2(300,264)
	create.size = Vector2(200,58)
	create.text = "Tạo bang hội"
	create.pressed.connect(func(): events.append({"op":"guild","action":"create","title":normalize(name_box.text)}))

	panel.add_child(tools)
	tools.position = Vector2(20,327)
	for key in ["donate","withdraw","profit","slogan","quit"]:
		var option := Button.new()
		option.custom_minimum_size = Vector2(145,49)
		option.text = CAPTIONS[key]
		option.pressed.connect(edit.bind(key))
		tools.add_child(option)
	panel.add_child(prompt)
	prompt.position = Vector2(120,100)
	prompt.size = Vector2(560,275)
	for item in [cancel,send,hint,value]:
		prompt.add_child(item)
	hint.position = Vector2(16,20)
	hint.size = Vector2(520,66)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.position = Vector2(20,108)
	value.size = Vector2(520,54)
	send.position = Vector2(350,190)
	send.size = Vector2(180,60)
	send.pressed.connect(submit)
	cancel.position = Vector2(26,190)
	cancel.size = Vector2(160,60)
	cancel.text = "Hủy"
	cancel.pressed.connect(cancel_edit)
	add_child(numbers)
	numbers.dialog.accept.pressed.connect(apply_number)
	panel.hidden.connect(numbers.close)
	prompt.add_child(donation)
	donation.position = value.position
	donation.size = value.size
	donation.pressed.connect(enter_contribution)
	prompt.visibility_changed.connect(toggle_tools)
	prompt.hide()
	panel.add_child(actions)
	actions.position = Vector2(194,400)
	for key in ["shares","vote","land"]:
		var button := Button.new()
		button.custom_minimum_size = Vector2(286 if key=="land" else 141,55)
		button.text = {"shares":"Cổ tức","vote":"Bình chọn","land":"Lãnh thổ"}[key]
		button.pressed.connect(child.bind(key))
		actions.add_child(button)
	panel.add_child(land)
	panel.hidden.connect(land.hide)
	panel.add_child(board)
	panel.hidden.connect(board.hide)
	panel.add_child(list)
	panel.hidden.connect(list.hide)

func layout(view:Vector2):
	panel.position = (view-panel.size)/2

func child(key:String):
	var order := {"op":"guild","action":key}
	if key=="members":
		order.page = 1
	# Activity opens immediately. The remaining children wait for a server reply.
	if key=="land":
		switch_page(key)
		land.display({"rows":[],"total":0,"edit":false})
	else:
		panel.hide()
	events.append(order)

func switch_page(key:String):
	numbers.close()
	page = key
	panel.show()
	if key!="land":
		land.hide()
	if key!="members":
		list.hide()
	if key!="board":
		board.hide()
	if key!="donate":
		prompt.hide()
	create.visible = key=="create"
	name_box.visible = create.visible
	summary.visible = key in ["home","create"]
	if crest:
		crest.visible = key=="home"
	close.visible = summary.visible
	toggle_tools()

func take_events() -> Array:
	var result:Array = land.events+board.events+list.events+events
	land.events = []
	board.events = []
	list.events = []
	events = []
	if (page=="board" and not board.visible) or (page=="land" and not land.visible) or (page=="members" and not list.visible):
		panel.hide()
	return result

func cancel_edit():
	if action=="donate":
		panel.hide()
		events.append({"op":"guild","action":"open"})
	prompt.hide()

func receive(view:Dictionary,schools:Dictionary={}):
	if view.has("land"):
		if panel.visible and page=="land":
			land.display(view.land)
		return
	if view.has("board"):
		switch_page("board")
		board.display(view.board,schools)
		return
	if view.has("donated"):
		if panel.visible and page=="donate" and prompt.visible:
			last[7] = view.amount
			last.silver = view.get("silver",last.silver)
			edit("donate")
		return
	if view.get("update") and (not panel.visible or page!="home"):
		return
	if view.has("members"):
		switch_page("members")
		list.display(view,schools)
		return
	if view.has("hide_members"):
		if page=="members":
			panel.hide()
		return
	if view.get("close"):
		if page=="create":
			panel.hide()
		return
	var next_page := "create" if view.get("create",false) else "home"
	if panel.visible and page==next_page and not view.get("update"):
		return
	switch_page(next_page)
	last = view
	tools.get_child(4).visible = view.get("family_rank",0)==1
	if create.visible:
		name_box.clear()
		summary.text = "Tạo bang hội     Phí 100 Vạn Bạc"
		return
	var row:Dictionary = view.info
	tools.get_child(1).visible = row[10]>1
	tools.get_child(2).visible = view.get("rank",0) in [1,2]
	tools.get_child(3).visible = tools.get_child(2).visible
	summary.text = "%s     Bang chủ %s\n\nGia tộc %d      Thành viên %d      Lãnh thổ %d\nUy danh %d      Quỹ %s      Lợi tức %d%%\nTiền thưởng %s      Cá nhân %s\n\n%s"%[row[2],Spans.plain(row[12]),row[3],row[4],row[5],row[6],view[7],row[8],view[9],view[10],row[11] if row[11] else ""]
	if kit:
		summary.size = Vector2(600,300)
		kit.relabel(summary,summary.text,23)

const CAPTIONS := {"donate":"Cống hiến","withdraw":"Rút bạc","profit":"Lợi tức","slogan":"Tôn chỉ","quit":"Rời bang"}

func toggle_tools():
	tools.visible = page=="home" and not prompt.visible
	members.visible = tools.visible
	actions.visible = tools.visible

static func normalize(text:String) -> String:
	return preload("text_input.gd").normalize(text)

@warning_ignore("integer_division")
static func amount(number:int) -> String:
	var parts := PackedStringArray()
	if number>=100000000:
		parts.append("%d Ức"%(number/100000000))
	if number/10000%10000>0:
		parts.append("%d Vạn"%(number/10000%10000))
	if number%10000 or not parts:
		parts.append(str(number%10000))
	return " ".join(parts)

func edit(key:String):
	numbers.close()
	action = key
	if key=="quit":
		if page=="home" and last.get("family_rank",0)==1:
			numbers.confirm("Thông báo","Xác nhận rời gia tộc khỏi bang?",{"op":"guild","action":"quit"})
		return
	if key=="profit":
		if last.get("rank",0) in [1,2]:
			numbers.ask("Nhập lợi tức bang hội.",50,100,50)
		return
	if key=="withdraw":
		if last.info[10]>1:
			numbers.ask("Nhập số bạc muốn rút.",1,last.info[10],1)
		return
	send.text = "Đồng ý"
	send.disabled = key=="donate"
	value.max_length = 400 if key=="slogan" else 0
	value.clear()
	value.visible = key=="slogan"
	donation.visible = key=="donate"
	value.editable = true
	match key:
		"slogan":
			hint.text = "Tôn chỉ bang hội"
			value.text = last.info[11] if last.info[11] else ""
		"donate":
			switch_page("donate")
			contribution = 0
			donation.text = "0"
			donation.disabled = last.silver<=0
			hint.text = "Quỹ bang %s     Bạc hiện có %s"%[last[7],amount(last.silver)]
	prompt.show()

func enter_contribution():
	if action=="donate" and last.silver>0:
		numbers.ask("Nhập số bạc muốn cống hiến vào bang hội.",1,last.silver,1)

func apply_number():
	var order := numbers.confirmed()
	if order:
		if not panel.visible or action!=order.action:
			return
		if action=="quit" and page=="home" and last.get("family_rank",0)==1:
			events.append(order)
			panel.hide()
		elif action=="donate" and page=="donate" and order.value<=last.silver and order.value==contribution:
			events.append(order)
		return
	var text := numbers.take()
	if text.is_empty() or not panel.visible:
		return
	var number := text.to_int()
	if action=="donate":
		if page=="donate" and number<=last.silver:
			contribution = number
			donation.text = amount(number)
			send.disabled = false
		return
	if page!="home":
		return
	if (action=="profit" and last.get("rank",0) in [1,2]) or (action=="withdraw" and last.info[10]>1 and number<=last.info[10]):
		events.append({"op":"guild","action":action,"value":number,"confirmed":true})

func submit():
	if numbers.dialog.visible or not prompt.visible:
		return
	if action=="slogan":
		var title := normalize(value.text)
		if title.is_empty():
			hint.text = "Chưa nhập tôn chỉ!"
			return
		events.append({"op":"guild","action":"slogan","title":title,"confirmed":true})
		prompt.hide()
	elif action=="donate" and contribution>0 and contribution<=last.silver:
		numbers.confirm("Cống hiến","Xác nhận cống hiến %s bạc vào Bang quỹ?"%amount(contribution),
			{"op":"guild","action":"donate","value":contribution})
