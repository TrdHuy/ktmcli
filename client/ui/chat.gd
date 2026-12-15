extends Control

const NAMES := ["Hệ thống","Hệ thống","Bang hội","Gia tộc","Đội ngũ","Lân cận","Môn phái","Mật","Thế giới","Đặc biệt","Liên máy chủ","Tất cả"]
const CHANNELS := [5,4,6,2,3,8,10,9,7]
var events := []
const CHAT_COLORS := ["fd58fd","fd58fd","feb07c","b67cfe","a072fe","bdfffe","fef472","fe9a9a","5dfd6b","f561e1","9cff38"]
var preview := preload("res://ui/mini_chat.gd").new()
var panel := Panel.new()
var lines := preload("res://ui/rich_text.gd").new()
var filters := OptionButton.new()
var channel := OptionButton.new()
var target := LineEdit.new()
var draft := LineEdit.new()
var history := []
var small:Array:
	get: return preview.rows
var me := ""
var last_move := -500
var location_tag := RegEx.create_from_string('<link="GoTo_([0-9]+)_([0-9]+)_([0-9]+)">')
var sticker_button := Button.new()
var stickers := ItemList.new()
var special := Label.new()
var remaining := 0.0
var locate := Button.new()
var send := Button.new()
var clear_all := ConfirmationDialog.new()

var voice = preload("res://ui/voice_chat.gd").new()
var numeric_voice_tag := RegEx.create_from_string('<link="VoiceChat_([0-9]+)">')
var voice_tag := RegEx.create_from_string('<link="VoiceChat_([a-zA-Z0-9_]{1,128})">')

func _ready():
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(preview)
	preview.launcher.pressed.connect(open)
	add_child(special)
	special.hide()
	special.size = Vector2(640,50)
	special.clip_text = true
	special.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	special.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	sticker_button.text = "Biểu cảm"
	sticker_button.disabled = true
	sticker_button.pressed.connect(func():stickers.visible = not stickers.visible)
	stickers.visibility_changed.connect(func(): lines.visible = not stickers.visible)
	stickers.hide()
	stickers.max_columns = 12
	stickers.fixed_column_width = 56
	stickers.fixed_icon_size = Vector2i(40,40)
	stickers.item_clicked.connect(func(index,_point,_button):choose_sticker(index))
	draft.max_length = 150
	locate.text = "Vị trí"
	locate.pressed.connect(func():events.append({"op":"share_location"}))
	send.text = "Gửi"
	send.disabled = true
	send.pressed.connect(submit)
	lines.scroll_following = true
	lines.selection_enabled = true
	lines.meta_clicked.connect(clicked)
	lines.add_theme_font_size_override("normal_font_size",20)
	for row in [[filters,20,16,270,48],[sticker_button,304,16,145,48],[locate,465,16,124,48],[clear,608,16,112,48],[close,740,16,112,48],
			[lines,20,84,836,320],[target,204,413,512,48],[channel,20,478,168,52],
			[draft,204,478,512,52],[send,732,478,120,52],[stickers,20,84,836,320]]:
		panel.add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])

	panel.add_child(voice)

func take_voice() -> Array:
	var pending:Array = voice.events
	voice.events = []
	for action in pending:
		if action.op=="voice_send":
			action.channel = channel.get_selected_id()
			action.to = target.text if target.text else "Chưa có"
	return pending

func layout(view:Vector2):
	size = view
	preview.layout(view)
	special.position = Vector2(view.x/2-320,108)
	panel.position = (view-panel.size)/2

func ask_clear():
	clear_all.popup_centered()

func set_stickers(sheet):
	stickers.clear()
	sticker_button.disabled = sheet==null
	if sheet==null:
		return
	for i in 148:
		var icon := AtlasTexture.new()
		icon.atlas = sheet
		icon.region = Rect2((i%16)*32,floori(i/16.0)*32,32,32)
		stickers.add_icon_item(icon)

func choose_sticker(index:int):
	if index<0 or index>=stickers.item_count:
		return
	var text := draft.text+"#"+str(index)
	if text.to_utf16_buffer().size()/2>=draft.max_length:
		events.append({"op":"chat_warning","message":"Độ dài tin nhắn đã vượt quá giới hạn!"})
		return
	draft.text = text
	change(text)

func _process(delta:float):
	if remaining>0:
		remaining -= delta
		if remaining<=0:
			special.hide()

func reset():
	remaining = 0
	special.hide()
	stickers.hide()
	history.clear()
	preview.clear()
	lines.clear()

func open():
	stickers.hide()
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
	if kind==9:
		special.text = "[%s]: %s"%[row[1],RegEx.create_from_string("<[a-zA-Z/].*?>").sub(row[3] if row[3] else "","",true)]
		remaining = 10.0
		special.show()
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
		var line = preview.add_line(text)
		line.meta_clicked.connect(clicked)
		write_row(line,row,text,true)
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
				write_row(lines,row,text,false)

func write_row(output,row:Dictionary,text:String,mini:bool):
	var kind:int = row[4]
	if kind>=0 and kind<CHAT_COLORS.size():
		var prefix := "[%s]"%NAMES[kind]
		if text.begins_with(prefix):
			output.push_color(Color(CHAT_COLORS[kind]))
			output.add_text(prefix)
			output.pop()
			text = text.substr(prefix.length())
		if kind in CHANNELS:
			var outgoing:bool = kind==7 and row[1]==me
			var speaker = row[2] if outgoing else row[1]
			var before := " Bạn nói với " if outgoing else " "
			if speaker and text.begins_with(before+speaker):
				output.add_text(before)
				if not mini and speaker!=me:
					output.push_meta(speaker)
				output.push_color(Color("5dabfd"))
				output.add_text(speaker)
				output.pop()
				if not mini and speaker!=me:
					output.pop()
				text = text.substr(before.length()+speaker.length())
	render_message(text,row[3] if row[3] else "",row[5] if row.get(5) else [],output,mini)

func clicked(value):
	if value is Dictionary and value.has("payload"):
		value = value.label if value.id=="SelectRole" else value.payload
	if value is Dictionary and value.has("item"):
		events.append({"op":"inspect_item","row":value.item})
	elif value is Dictionary and value.has("voice"):
		events.append({"op":"voice_download","id":value.voice})
	elif value is Array:
		follow(value,Time.get_ticks_msec())
	elif value is String and value and value!=me:
		target.text = value
		channel.select(channel.get_item_index(7))
		select_channel(7)

func bindings(raw:String,items:Array,mini:=false) -> Dictionary:
	var targets := {} if mini else {"SelectRole":true}
	# Each chat row registers the first voice ID, the first map destination
	# and every item attached by the server, keyed by database ID.
	var clip := numeric_voice_tag.search(raw) if mini else voice_tag.search(raw)
	if clip:
		# The mini prefab registers numeric IDs only. Its Unity handler
		# reads the absent second capture, leaving the request ID empty.
		targets["VoiceChat_"+clip.get_string(1)] = {"voice":"" if mini else clip.get_string(1)}
	var tag := location_tag.search(raw)
	if tag:
		var goal := []
		for i in range(1,4):
			var value := tag.get_string(i).to_int()
			if tag.get_string(i).length()>10 or value<0 or value>2147483647:
				break
			goal.append(value)
		if goal.size()==3:
			targets["GoTo_%s_%s_%s"%[tag.get_string(1),tag.get_string(2),tag.get_string(3)]] = goal
	for row in items:
		if row is Dictionary and row.has(1):
			targets["ITEM_%d"%row[1]] = {"item":row}
	return targets

func render_message(text:String,raw:String,items:Array=[],output=null,mini:=false):
	if output==null:
		output = lines
	if not raw.contains('<link="'):
		output.add_text(text)
		return
	var content:String = output.plain(raw)
	if not text.ends_with(content):
		output.add_text(text)
		return
	output.add_text(text.left(text.length()-content.length()))
	var targets := bindings(raw,items,mini)
	var colors := {"SelectRole":Color("5dabfd")}
	for key in targets:
		if key.begins_with("GoTo_"):
			colors[key] = Color("66ccff")
	output.write(raw,targets,colors)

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
	if kind==7:
		target.text = RegEx.create_from_string(" +").sub(target.text.strip_edges().replace("\t"," ")," ",true)
		if target.text==me and not me.is_empty():
			events.append({"op":"chat_warning","message":"Không thể tự chat mật với bản thân mình!"})
			return
	if kind==7 and target.text.is_empty():
		target.placeholder_text = "Không có tên người chơi cần gửi tin mật!"
		return
	var clean := RegEx.create_from_string("<[a-zA-Z/].*?>").sub(draft.text,"",true)
	clean = RegEx.create_from_string(" +").sub(clean.strip_edges().replace("\t"," ")," ",true)
	events.append({"op":"chat","channel":kind,"to":target.text if kind==7 else "","content":clean})
	draft.clear()
	change("")
