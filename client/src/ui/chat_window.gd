extends "prefab_view.gd"
# Bảng Tán Gẫu theo prefab UIChat: cột kênh bên trái, khung tin nhắn, ô nhập và các khung chọn kênh gửi, biểu tượng, thu âm.
# File này chỉ biết tên node và cách hiện dữ liệu; hành vi nằm ở chat.gd và voice_chat.gd.

const CLOSE := "Frame/Button Close"
const FILTERS := "Frame/Channels List/Viewport/Content"
const FILTER := FILTERS+"/Toggle Channel Prefab"
const MESSAGES := "Frame/Message Box"
const MESSAGE := MESSAGES+"/Viewport/Content/Text Message Prefab"
const LOCATE := "Frame/Button Locate Current Pos"
const DRAFT := "Frame/Input Message/Text Area"
const CHANNEL := "Frame/Button Select Channel"
const STICKER := "Frame/Button Select Sticker"
const VOICE := "Frame/Button Open Voice Recorder"
const SEND := "Frame/Button Send Chat"
const CLEAR := "Frame/Button Clear Chat"
const PICKER := "Select Channel Frame"
const PICKER_CLOSE := PICKER+"/Button Close"
const CHOICES := PICKER+"/Scroll View/Viewport/Content"
const CHOICE := CHOICES+"/Toggle Chat Channel Prefab"
const RECIPIENT := PICKER+"/Input Player Name/Text Area"
const CONFIRM := PICKER+"/Button OK Private Chat To"
const STICKERS := "Select Sticker Frame"
const STICKERS_CLOSE := STICKERS+"/Button Close"
const STICKER_LIST := STICKERS+"/Scroll View"
const RECORDER := "Record Voice Frame"
const RECORDER_CLOSE := RECORDER+"/Button Close"
const RECORD := RECORDER+"/Toggle Record"
const PLAY := RECORDER+"/Button Play"
const VOICE_SEND := RECORDER+"/Button Send Voice Chat"
const PERSON := Color("6bc4ff")                            # UIChat.cs: tên người nhận tin mật

signal filter_picked(index)
signal channel_picked(id)

var tabs := []                                              # đường dẫn các tab lọc kênh
var offers := {}                                            # kênh gửi → đường dẫn dòng trong khung chọn kênh

func build(panel:Dictionary) -> bool:
	mixed = [CHANNEL+"/Text",CHOICE+"/Text"]
	return super(panel) and complete()

# Gói nội dung có thể đi trước hoặc sau client. Thiếu một node cần dùng thì bên gọi giữ bảng cũ.
func complete() -> bool:
	return [FILTER+"/Text",MESSAGE,CHANNEL+"/Text",CHOICE+"/Text",DRAFT+"/Text",DRAFT+"/Placeholder",RECIPIENT+"/Text",RECIPIENT+"/Placeholder"].all(func(path): return specs.get(path,{}).has("text")) \
		and [CLOSE,FILTER,LOCATE,CHANNEL,STICKER,VOICE,SEND,CLEAR,PICKER_CLOSE,CHOICE,CONFIRM,STICKERS_CLOSE,RECORDER_CLOSE,RECORD,PLAY,VOICE_SEND].all(func(path): return buttons.has(path)) \
		and [MESSAGES,DRAFT,RECIPIENT,STICKER_LIST].all(func(path): return nodes.has(path)) and scrolls.has(FILTERS) and scrolls.has(CHOICES)

func list_filters(names:Array):
	for i in names.size():
		var row := add(FILTER)
		write(row+"/Text",names[i])
		press(row).pressed.connect(func(): filter_picked.emit(i))
		tabs.append(row)

func mark_filter(index:int):
	for i in tabs.size():
		turn(tabs[i],i==index)

# channels: [[số kênh, tên], ...]
func list_channels(channels:Array):
	for entry in channels:
		var row := add(CHOICE)
		write(row+"/Text",entry[1])
		press(row).pressed.connect(func(): channel_picked.emit(entry[0]))
		offers[entry[0]] = row

func mark_channel(id:int):
	for key in offers:
		turn(offers[key],key==id)

# Dòng chat mật chỉ hiện khi đã có người nhận.
func offer_private(id:int,title:String,person:String):
	at(offers[id]).visible = not person.is_empty()
	show_person(offers[id]+"/Text",title,person)

func show_channel(title:String,person:String):
	show_person(CHANNEL+"/Text",title,person)
	fit(CHANNEL+"/Text")

func show_person(path:String,title:String,person:String):
	var own := shade(specs[path].text.color)
	write_runs(path,[[title,own]] if person.is_empty() else [[title+" - ",own],["[%s]"%person,PERSON]])

func seat_messages(lines:RichTextLabel):
	seat(MESSAGES,lines)
	dress(MESSAGE,lines)
	lines.add_theme_constant_override("paragraph_separation",roundi(specs[MESSAGE.get_base_dir()].flow.gap))

func seat_stickers(list:ItemList):
	seat(STICKER_LIST,list)
	list.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	list.max_columns = 7
	list.fixed_column_width = 76
	list.fixed_icon_size = Vector2i(60,60)

# Lấy một khung con ra để bên gọi tự mở, đóng. host phủ kín bảng này.
func hand_over(path:String,host:Control):
	for node in host.get_children():
		node.hide()
	host.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	host.mouse_filter = MOUSE_FILTER_IGNORE
	at(path).reparent(host,false)
	at(path).show()
	host.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
