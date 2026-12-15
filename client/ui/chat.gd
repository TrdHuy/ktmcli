extends Control

const NAMES := ["Hệ thống","Hệ thống","Bang hội","Gia tộc","Đội ngũ","Lân cận","Môn phái","Mật","Thế giới","Đặc biệt","Liên máy chủ","Tất cả"]
const CHANNELS := [5,4,6,2,3,8,10,9,7]
var events := []
var preview := Button.new()
var panel := Panel.new()
var lines := RichTextLabel.new()
var filters := OptionButton.new()
var channel := OptionButton.new()
var target := LineEdit.new()
var draft := LineEdit.new()
var history := []
var small := []
var me := ""
var last_move := -500
var location_tag := RegEx.create_from_string('<link="GoTo_([0-9]+)_([0-9]+)_([0-9]+)">(.*?)</link>')
var locate := Button.new()
var send := Button.new()
var clear_all := ConfirmationDialog.new()

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(preview)
	preview.text = "Trò chuyện"
	preview.size = Vector2(348,54)
	preview.clip_text = true
	preview.pressed.connect(open)
	add_child(panel)
	panel.hide()
	panel.size = Vector2(876,550)
	var close := Button.new()
	close.text = "Đóng"
	close.pressed.connect(panel.hide)
	var clear := Button.new()
	clear.text = "Xóa"
	add_child(clear_all)
	clear_all.dialog_text = "Xác nhận xóa toàn bộ tin nhắn?"
	clear_all.confirmed.connect(reset)
	clear.pressed.connect(ask_clear)
	for i in [11,0]+CHANNELS:
		filters.add_item(NAMES[i],i)
	for i in CHANNELS:
		channel.add_item(NAMES[i],i)
	filters.item_selected.connect(select_filter)
	channel.item_selected.connect(select_channel)
	target.placeholder_text = "Tên người chơi"
	target.hide()
	draft.placeholder_text = "Nội dung trò chuyện"
	draft.text_changed.connect(change)
	draft.max_length = 150
	locate.text = "Vị trí"
	locate.pressed.connect(func():events.append({"op":"share_location"}))
	send.text = "Gửi"
	send.disabled = true
	send.pressed.connect(submit)
	lines.scroll_following = true
	lines.selection_enabled = true
	lines.meta_clicked.connect(func(goal): follow(goal,Time.get_ticks_msec()))
	lines.add_theme_font_size_override("normal_font_size",20)
	for row in [[filters,20,16,270,48],[locate,465,16,124,48],[clear,608,16,112,48],[close,740,16,112,48],
			[lines,20,84,836,320],[target,204,413,512,48],[channel,20,478,168,52],
			[draft,204,478,512,52],[send,732,478,120,52]]:
		panel.add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])

func layout(view:Vector2):
	size = view
	preview.position = Vector2(view.x/2-174,view.y-198)
	panel.position = (view-panel.size)/2

func ask_clear():
	clear_all.popup_centered()

func reset():
	history.clear()
	small.clear()
	preview.text = "Trò chuyện"
	lines.clear()

func open():
	panel.show()
	refresh()
	if OS.is_debug_build():
		print("CHAT_OPEN ",history.size())

func select_filter(_index:int):
	refresh()

func select_channel(_index:int):
	target.visible = channel.get_selected_id()==7

static func printable(row:Dictionary,user:String) -> String:
	var kind:int = row[4]
	var text:String = row[3] if row[3] else ""
	text = RegEx.create_from_string("<[a-zA-Z/].*?>").sub(text,"",true)
	if kind in [0,1]:
		return "[Hệ thống]: "+text
	if kind==7:
		if row[1]==user:
			return "[Mật] Bạn nói với %s: %s"%[row[2],text]
		if row[2]==user:
			return "[Mật] %s nói với bạn: %s"%[row[1],text]
		return ""
	if kind in CHANNELS:
		return "[%s] %s: %s"%[NAMES[kind],row[1],text]
	return text

func append(row:Dictionary):
	var kind:int = row[4]
	if kind>=0 and kind<=10:
		var count := 0
		for i in range(history.size()-1,-1,-1):
			if history[i][4]==kind:
				count += 1
				if count==50:
					history.remove_at(i)
					break
		history.append(row)
	var text := printable(row,me)
	if not text.is_empty():
		small.append(text)
		if small.size()>20:
			small.pop_front()
		preview.text = text
	if panel.visible:
		refresh()

func refresh():
	var view := filters.get_selected_id()
	lines.clear()
	var first := true
	for row in history:
		if view in [11,9] or row[4]==view or (view==0 and row[4]==1):
			var text := printable(row,me)
			if not text.is_empty():
				if not first:
					lines.newline()
				first = false
				render_message(text,row[3] if row[3] else "")

func render_message(text:String,raw:String):
	var tag := location_tag.search(raw)
	if tag==null:
		lines.add_text(text)
		return
	var strip := RegEx.create_from_string("<[a-zA-Z/].*?>")
	var label := strip.sub(tag.get_string(4),"",true)
	var after := strip.sub(raw.substr(tag.get_end()),"",true)
	var start := text.length()-after.length()-label.length()
	var goal := []
	for i in range(1,4):
		var value := tag.get_string(i).to_int()
		if value<0 or value>2147483647 or tag.get_string(i).length()>10:
			lines.add_text(text)
			return
		goal.append(value)
	lines.add_text(text.left(start))
	lines.push_meta(goal)
	lines.push_color(Color("66ccff"))
	lines.add_text(label)
	lines.pop()
	lines.pop()
	lines.add_text(after)

func follow(goal:Array,now:int):
	if now-last_move<500:
		return
	last_move = now
	events.append({"op":"chat_route","map":goal[0],"position":Vector2(goal[1],goal[2])})

func change(value:String):
	send.disabled = value.is_empty()

func submit():
	var kind := channel.get_selected_id()
	if draft.text.is_empty():
		return
	if kind==7 and target.text.is_empty():
		target.placeholder_text = "Không có tên người chơi cần gửi tin mật!"
		return
	var clean := RegEx.create_from_string("<[a-zA-Z/].*?>").sub(draft.text,"",true)
	clean = RegEx.create_from_string(" +").sub(clean.strip_edges().replace("\t"," ")," ",true)
	events.append({"op":"chat","channel":kind,"to":target.text if kind==7 else "","content":clean})
	draft.clear()
	change("")
