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

# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd. SIGNS theo thứ tự các tab lọc; kênh nào bộ chưa có hình thì chỉ có chữ.
const Kit = preload("kit.gd")
const SIGNS := ["xa-hoi/kenh_tat_ca","xa-hoi/kenh_lan_can","xa-hoi/kenh_doi","xa-hoi/kenh_phai","xa-hoi/kenh_toc","xa-hoi/kenh_bang"]
const ART := SIGNS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/khung_menu","chung/khung_sang","chung/duong_ke",
	"chung/nut_dong","chung/nut_chinh","chung/nut_phu","chung/nut_nguy_hiem","chung/nut_mat_cuoi","chung/tab_doc","chung/tab_doc_chon",
	"chung/o_nhap","chung/o_nhap_toi","chung/mui_phai","chung/cham_do","chung/loa","xa-hoi/micro"]
const SHEET := "MainGame/UIChat/"

signal filter_picked(index)
signal channel_picked(id)

var tabs := []                                              # đường dẫn các tab lọc kênh
var offers := {}                                            # kênh gửi → đường dẫn dòng trong khung chọn kênh

# Gọi trước build(). Bộ hình thiếu món nào thì giữ hình của prefab.
func ink(next):
	if not next or not next.ready(ART):
		return
	kit = next
	var sheet := {"piece":"chung/khung_menu","ratio":0.4}
	skins = {"Frame":{},PICKER:sheet,STICKERS:sheet,RECORDER:sheet,CHANNEL+"/Background":{"piece":"chung/nut_phu"},
		RECIPIENT.get_base_dir():{"piece":"chung/o_nhap_toi"}}
	for row in [["Btn_Left",{"piece":"chung/tab_doc"}],["Btn_Left_Active",{"piece":"chung/tab_doc_chon"}],["Line",{"piece":"chung/duong_ke","spread":[0,4,0,4]}],
			["Icon_Infor",{"piece":"chung/mui_phai","whole":true,"spread":[2,4,2,4]}],["Btn_Emoji_Active",{"piece":"chung/nut_chinh"}],
			["Btn_CamXuc",{"piece":"chung/nut_mat_cuoi","whole":true}],["Btn_Voice",{"piece":"xa-hoi/micro","whole":true,"spread":[4,4,4,4]}],
			["Btn_Voice_Active",{"piece":"chung/cham_do","whole":true}],["Btn_Loa",{"piece":"chung/loa","whole":true}],
			["Btn_close",{"piece":"chung/nut_dong","whole":true,"spread":[8,8,8,8]}],["Btn_Close",{"piece":"chung/nut_dong","whole":true,"spread":[8,4,8,4]}],
			["Btn_Gui",{"piece":"chung/nut_chinh","text":"Gửi đi"}],["Btn_XoaTn",{"piece":"chung/nut_nguy_hiem","text":"Xóa tin nhắn"}]]:
		skins[SHEET+row[0]] = row[1]
	inks = {FILTER+"/Text":Kit.CREAM,CONFIRM+"/Label":Kit.CREAM}
	for path in [CHOICE+"/Text",PICKER+"/Chat To Label",RECIPIENT+"/Text",RECIPIENT+"/Placeholder",RECORDER+"/Record Label",RECORDER+"/Play Label"]:
		inks[path] = null
	for frame in [PICKER,STICKERS,RECORDER]:
		for part in ["/Title Label","/Description Label"]:
			inks[frame+part] = null

func build(panel:Dictionary) -> bool:
	mixed = [CHANNEL+"/Text",CHOICE+"/Text"]
	if not super(panel) or not complete():
		return false
	if kit:
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		kit.backdrop(at("Frame"),"Tán Gẫu",Rect2(0,10,1588,1000))
		lay(MESSAGES,kit.panel("chung/khung_sang",Rect2(440,118,1090,650),0.5))
		lay(DRAFT,kit.panel("chung/o_nhap",Rect2(-10,0,784,155),0.5))
	return true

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
		if kit:                                              # chữ nhường chỗ bên trái cho dây treo và hình của kênh
			kit.place(at(row+"/Text"),Rect2(90,0,240,94))
			if i<SIGNS.size():
				at(row).add_child(kit.picture(SIGNS[i],Rect2(46,20,54,54)))

func mark_filter(index:int):
	for i in tabs.size():
		turn(tabs[i],i==index)
		if kit:                                              # tab đang chọn là giấy, các tab kia là mực
			at(tabs[i]+"/Text").add_theme_color_override("font_color",Kit.INK if i==index else Kit.CREAM)
			at(tabs[i]+"/Text").add_theme_constant_override("outline_size",0)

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
	if kit:                                                  # chữ không chạm thanh cuộn
		var blank := StyleBoxEmpty.new()
		blank.content_margin_right = 16
		lines.add_theme_stylebox_override("normal",blank)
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
