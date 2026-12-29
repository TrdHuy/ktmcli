extends Control

const Spans = preload("name_spans.gd")
const NAMES := ["Hệ thống","Hệ thống","Bang hội","Gia tộc","Đội ngũ","Lân cận","Môn phái","Mật","Thế giới","Đặc biệt","Liên máy chủ","Tất cả"]
const CHANNELS := [5,4,6,2,3,8,10,9,7]
var events := []
const CHAT_COLORS := ["fd58fd","fd58fd","feb07c","b67cfe","a072fe","bdfffe","fef472","fe9a9a","5dfd6b","f561e1","9cff38"]
var preview := preload("mini_chat.gd").new()
var panel := Panel.new()
var lines := preload("rich_text.gd").new()
var filters := OptionButton.new()
var channel := Button.new()
var selected_channel := 5
var last_private := ""
var addressed := ""                                          # tên gốc của người nhắn mật, server cần cả thẻ màu; ô nhập chỉ hiện tên
var picker := Panel.new()
var choices := {}
var recipient := LineEdit.new()
var confirm := Button.new()
var close_picker := Button.new()
var close := Button.new()
var popup := preload("decision_popup.gd").new()
var hide_stickers := Button.new()
var displayed := []
var target := Label.new()
var draft := LineEdit.new()
# Rebuilt tabs merge per-channel queues with a stable receive-time sort.
# For equal milliseconds, preserve the original channel enumeration order.
const HISTORY_ORDER := [6,2,3,5,7,0,1,4,8,10,9]
var last_received := -1
var batch_start := 0
var history := []
var small:Array:
	get: return preview.rows
var me := ""
var last_move := -500
var location_tag := RegEx.create_from_string('<link="GoTo_([0-9]+)_([0-9]+)_([0-9]+)">')
var sticker_button := Button.new()
var stickers := ItemList.new()
var special := preload("rich_text.gd").new()
var remaining := 0.0
var locate := Button.new()
var send := Button.new()
# Khung dựng từ prefab. null khi gói nội dung chưa có bảng này, lúc đó dùng bảng vẽ bằng code.
var window:Control

var voice = preload("voice_chat.gd").new()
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
	special.scroll_active = false
	special.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.hide()
	panel.size = Vector2(876,550)
	close.text = "Đóng"
	close.pressed.connect(request_close)
	var clear := Button.new()
	clear.text = "Xóa"
	add_child(popup)
	popup.dialog.accept.pressed.connect(resolve_prompt)
	clear.pressed.connect(ask_clear)
	for i in [11,5,4,6,3,2,8,10,9,7,0]:
		filters.add_item(NAMES[i],i)
	filters.item_selected.connect(select_filter)
	channel.pressed.connect(toggle_picker)
	channel.text = NAMES[5]
	channel.clip_text = true
	target.add_theme_color_override("font_color",Color("6bc4ff"))
	target.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	target.clip_text = true
	target.hide()
	draft.placeholder_text = "Nội dung trò chuyện"
	draft.text_changed.connect(change)
	sticker_button.text = "Biểu cảm"
	sticker_button.disabled = true
	sticker_button.pressed.connect(func():
		picker.hide()
		stickers.visible = not stickers.visible)
	hide_stickers.text = "Đóng"
	hide_stickers.pressed.connect(stickers.hide)
	hide_stickers.hide()
	stickers.visibility_changed.connect(func(): hide_stickers.visible = stickers.visible)
	stickers.visibility_changed.connect(show_stickers)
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
			[draft,204,478,512,52],[send,732,478,120,52],[stickers,20,84,836,320],[hide_stickers,20,413,145,48]]:
		panel.add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])

	build_picker()
	panel.add_child(voice)
	panel.hidden.connect(cleanup)

# Bảng cũ dùng chung chỗ cho tin nhắn và biểu tượng, khung mới có chỗ riêng.
func show_stickers():
	if stickers.visible and lines.faces:
		for i in stickers.item_count:
			stickers.set_item_icon(i,lines.faces.sticker(i,stickers.get_item_icon(i)))
	if window:
		window.at(window.STICKERS).visible = stickers.visible
	else:
		lines.visible = not stickers.visible

# Đổi sang khung dựng từ prefab. Các ô nhập, khung tin nhắn và lưới biểu tượng chuyển sang khung mới, phần còn lại của
# bảng cũ nằm trong một hộp ẩn để giữ trạng thái.
func dress(layout:Dictionary,kit=null):
	if window or layout.is_empty():
		return
	var next := preload("chat_window.gd").new()
	next.ink(kit)
	if not next.build(layout):
		push_warning("Bố cục bảng Tán Gẫu trong gói nội dung thiếu phần cần dùng, giữ bảng cũ")
		next.free()
		return
	window = next
	var shelf := Control.new()
	shelf.hide()
	for node in panel.get_children():
		node.reparent(shelf,false)
	panel.add_child(shelf)
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	panel.add_child(window)
	window.list_filters(range(filters.item_count).map(func(i): return filters.get_item_text(i)))
	window.filter_picked.connect(func(index):
		filters.select(index)
		select_filter(index))
	window.list_channels(CHANNELS.map(func(id): return [id,NAMES[id]]))
	window.channel_picked.connect(select_channel)
	window.seat_messages(lines)
	lines.kit = window.kit
	lines.show()
	window.seat_input(window.DRAFT,draft,HORIZONTAL_ALIGNMENT_LEFT)
	window.seat_input(window.RECIPIENT,recipient,HORIZONTAL_ALIGNMENT_LEFT)
	if window.kit:                                           # tên dài nhất của nhân vật vừa ô
		recipient.add_theme_font_size_override("font_size",22)
	window.seat_stickers(stickers)
	window.press(window.STICKERS_CLOSE).pressed.connect(stickers.hide)
	window.press(window.STICKER).disabled = sticker_button.disabled
	sticker_button = window.press(window.STICKER)
	sticker_button.pressed.connect(func():
		picker.hide()
		stickers.visible = not stickers.visible)
	send = window.press(window.SEND)
	send.pressed.connect(submit)
	window.press(window.LOCATE).pressed.connect(func(): events.append({"op":"share_location"}))
	window.press(window.CLEAR).pressed.connect(ask_clear)
	window.press(window.CLOSE).pressed.connect(request_close)
	window.press(window.CHANNEL).pressed.connect(toggle_picker)
	for choice in choices.values():                          # khung mới có dòng riêng, nút cũ chỉ còn giữ trạng thái
		choice.reparent(shelf,false)
	picker.reparent(window,false)
	window.hand_over(window.PICKER,picker)
	window.press(window.PICKER_CLOSE).pressed.connect(picker.hide)
	window.press(window.CONFIRM).pressed.connect(confirm_private)
	voice.dress(window)
	change(draft.text)
	select_channel(selected_channel)
	if size:
		layout(size)

func build_picker():
	panel.add_child(picker)
	picker.position = Vector2(20,84)
	picker.size = Vector2(836,320)
	picker.hide()
	var group := ButtonGroup.new()
	for i in CHANNELS.size():
		var id:int = CHANNELS[i]
		var choice := Button.new()
		choice.toggle_mode = true
		choice.button_group = group
		choice.position = Vector2(16+270*(i%3),16+66*floori(i/3.0))
		choice.size = Vector2(260,55)
		choice.text = NAMES[id]
		choice.clip_text = true
		choice.pressed.connect(select_channel.bind(id))
		choices[id] = choice
		picker.add_child(choice)
	recipient.placeholder_text = "Tên người chơi muốn chat mật"
	confirm.text = "Đồng ý"
	close_picker.text = "Đóng"
	for row in [[recipient,16,454],[confirm,484,155],[close_picker,654,155]]:
		picker.add_child(row[0])
		row[0].position = Vector2(row[1],235)
		row[0].size = Vector2(row[2],60)
	close_picker.pressed.connect(picker.hide)
	confirm.pressed.connect(confirm_private)

func toggle_picker():
	if picker.visible:
		picker.hide()
		return
	stickers.hide()
	choices[7].visible = not target.text.is_empty()
	choices[7].text = "Mật - [%s]"%target.text
	choices[selected_channel].button_pressed = true
	recipient.text = target.text
	if window:
		window.offer_private(7,NAMES[7],target.text)
		window.mark_channel(selected_channel)
	picker.show()

static func normalize(text:String) -> String:
	return preload("text_input.gd").normalize(text)

func address(person:String):
	addressed = person
	target.text = Spans.plain(person)

# Tên gửi lại server. Ô nhập còn nguyên thì là tên gốc.
func whom(text:String=target.text) -> String:
	return addressed if text==Spans.plain(addressed) else text

func confirm_private():
	var name_to := normalize(whom(recipient.text))
	if name_to.is_empty():
		popup.notice("Hãy nhập vào tên người chơi muốn chat cùng, sau đó ấn OK!")
	elif name_to==me:
		popup.notice("Không thể tự chat mật với bản thân mình!")
	else:
		last_private = name_to
		address(name_to)
		select_channel(7)

func resolve_prompt():
	match popup.confirmed().get("action",""):
		"discard":
			panel.hide()
		"clear":
			clear_history()

func request_close():
	if draft.text.is_empty():
		panel.hide()
	else:
		popup.confirm("Thông báo","Nội dung Chat vẫn chưa được gửi. Xác nhận thoát?",
			{"action":"discard"},[["thoát","ffff00"]])

func cleanup():
	popup.close()
	picker.hide()
	stickers.hide()
	draft.clear()
	change("")
	displayed.clear()
	lines.clear()

func take_voice() -> Array:
	var pending:Array = voice.events
	voice.events = []
	for action in pending:
		if action.op=="voice_send":
			action.channel = selected_channel
			action.to = whom() if target.text else "Chưa có"
	return pending

func layout(view:Vector2,margin:=0.0):
	size = view
	preview.layout(view,margin)
	special.position = Vector2(view.x/2-320,108)
	if window:
		panel.size = view
		window.layout(view)
	panel.position = (view-panel.size)/2

func ask_clear():
	popup.confirm("Thông báo","Xác nhận xóa toàn bộ tin nhắn?",{"action":"clear"})

# next là kit.gd. Hình mới chỉ giải nén khi có tin dùng nó hoặc khi mở bảng chọn lần đầu.
func set_stickers(sheet,next=null):
	lines.faces = next
	stickers.clear()
	lines.icons = []
	sticker_button.disabled = sheet==null
	if sheet==null:
		return
	for i in 148:
		var icon := AtlasTexture.new()
		icon.atlas = sheet
		icon.region = Rect2((i%16)*32,floori(i/16.0)*32,32,32)
		stickers.add_icon_item(icon)
		var inline := icon.duplicate()
		inline.region = icon.region.grow(-5)    # hình 20 điểm nằm giữa ô 32, bỏ viền trống khi đứng cạnh chữ
		lines.icons.append(inline)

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
	# Only a new login replaces the zone. Map changes keep the shared 500 ms timer.
	last_move = -500
	remaining = 0
	special.hide()
	last_private = ""
	address("")
	select_channel(5)
	cleanup()
	clear_history()

func clear_history():
	# Keep channel definitions available for the next message after clearing.
	history.clear()
	last_received = -1
	batch_start = 0
	displayed.clear()
	preview.clear()
	lines.clear()

func whisper(player:String):
	last_private = player
	if not panel.visible:
		open()

func open():
	if panel.visible:
		return
	filters.select(0)
	address(last_private)
	select_channel(7 if last_private else 5)
	stickers.hide()
	panel.show()
	refresh()
	if OS.is_debug_build():
		print("CHAT_OPEN ",history.size())

func select_filter(_index:int):
	refresh()

func select_channel(id:int):
	if id not in CHANNELS:
		return
	selected_channel = id
	channel.text = NAMES[id]+" - ["+target.text+"]" if id==7 else NAMES[id]
	target.visible = id==7
	if window:
		window.show_channel(NAMES[id],target.text if id==7 else "")
	picker.hide()
	if id in [9,10]:
		var grade := "tiểu" if id==9 else "trung"
		events.append({"op":"chat_warning","message":"Kênh chat đặc biệt yêu cầu vật phẩm [Ốc biển truyền thanh (%s)]!"%grade})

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

func remember(row:Dictionary,received:int):
	var count := 0
	for i in range(history.size()-1,-1,-1):
		if history[i][4]==row[4]:
			count += 1
			if count==50:
				history.remove_at(i)
				if i<batch_start:
					batch_start -= 1
				break
	if received!=last_received:
		last_received = received
		batch_start = history.size()
	var index := history.size()
	var rank := HISTORY_ORDER.find(row[4])
	while index>batch_start and HISTORY_ORDER.find(history[index-1][4])>rank:
		index -= 1
	history.insert(index,row)

func append(row:Dictionary,received:int=Time.get_ticks_msec()):
	var kind:int = row[4]
	if kind==9:
		special.clear()
		special.push_paragraph(HORIZONTAL_ALIGNMENT_CENTER)
		special.push_color(Color("61bff5"))
		special.add_text("[%s]"%Spans.plain(row[1]))
		special.pop()
		special.add_text(": ")
		special.icons = lines.icons
		special.faces = lines.faces
		special.paint(row[3] if row[3] else "")
		special.pop()
		remaining = 10.0
		special.show()
	if kind in HISTORY_ORDER:
		remember(row,received)
	var text := printable(row,me)
	if not text.is_empty():
		var line = preview.add_line(text)
		line.meta_clicked.connect(clicked)
		write_row(line,row,text,true)
	if panel.visible:
		var known := kind>=0 and kind<=10
		if not known or includes(kind):
			displayed.append(row)
		# Live delivery removes one oldest line per arrival. Reopening a
		# filter rebuilds the full union of the relevant per-channel queues.
		if displayed.size()>50:
			displayed.pop_front()
		draw_rows()

func includes(kind:int) -> bool:
	var view := filters.get_selected_id()
	return view in [11,9] or kind==view or (view==0 and kind==1)

func refresh():
	if window:
		window.mark_filter(filters.selected)
	displayed.clear()
	for row in history:
		if includes(row[4]):
			displayed.append(row)
	draw_rows()

func draw_rows():
	lines.clear()
	var first := true
	for row in displayed:
		var text := printable(row,me)
		if text.is_empty():
			continue
		if not first:
			lines.newline()
		first = false
		var unknown:bool = row[4] not in HISTORY_ORDER
		if unknown:
			lines.dye(Color("ff2e2e"))
		write_row(lines,row,text,false)
		if unknown:
			lines.pop()

func write_row(output,row:Dictionary,text:String,mini:bool):
	output.icons = lines.icons
	output.faces = lines.faces
	var kind:int = row[4]
	if kind>=0 and kind<CHAT_COLORS.size():
		var prefix := "[%s]"%NAMES[kind]
		if text.begins_with(prefix):
			output.dye(Color(CHAT_COLORS[kind]))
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
				output.dye(Color("5dabfd"))
				output.add_text(Spans.plain(speaker))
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
		address(value)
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
	var content:String = output.plain(raw)
	if not text.ends_with(content):
		output.add_text(text)
		return
	output.add_text(text.left(text.length()-content.length()))
	if not raw.contains('<link="'):
		output.paint(raw)
		return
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
	if window:
		window.rest(window.SEND)

func submit():
	var kind := selected_channel
	if draft.text.is_empty():
		popup.notice("Hãy nhập vào nội dung chat.")
		return
	if kind==7:
		address(normalize(whom()))
		if addressed==me and not me.is_empty():
			popup.notice("Không thể tự chat mật với bản thân mình!")
			return
	if kind==7 and target.text.is_empty():
		popup.notice("Không có tên người chơi cần gửi tin mật!")
		return
	var clean := RegEx.create_from_string("<[a-zA-Z/].*?>").sub(draft.text,"",true)
	clean = normalize(clean)
	events.append({"op":"chat","channel":kind,"to":addressed if kind==7 else "","content":clean})
	draft.clear()
	change("")
