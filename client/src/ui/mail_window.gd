extends "prefab_view.gd"
# Bảng Hộp Thư theo prefab UIMailBox: danh sách thư bên trái, tiêu đề, người gửi, nội dung, tiền và đồ đính kèm bên phải.
# File này chỉ biết tên node và cách hiện dữ liệu; đọc, nhận và xóa thư nằm ở mail.gd.

const Slot = preload("item_slot.gd")
const CLOSE := "Frame/Button Close"
const LIST := "Frame/Mail List/Viewport/Content"
const LETTER := LIST+"/Toggle Mail Prefab"
const PARTS := ["/Mail Title Text","/Mail Sender Text","/Mail Sent Time"]
const UNREAD := "/Mail State Box/Mail State Image - Unread"
const READ := "/Mail State Box/Mail State Image - Read"
const SUBJECT := "Frame/Mail Title Box/Mail Title Text"
const SENDER := "Frame/Mail Sender Box/Mail Sender Text"
const MESSAGE := "Frame/Mail Content View"
const WORDS := MESSAGE+"/Viewport/Content/Mail Content Text"
const COINS := "Frame/Bound Token Box/Bound Token Text"
const SILVER := "Frame/Bound Money Box/Bound Money Text"
const GOODS := "Frame/Stick Items View"
const ITEM := GOODS+"/Viewport/Content/Item Prefab"
const CLAIM := "Frame/Button Get All"
const REMOVE := "Frame/Button Delete Mail"
# UIMailBox_Mail.cs: hình nền của thư đang mở và màu ngày, giờ.
const OPENED := "MainGame/MailBox/Background_Thu_hover"
const DATE := Color("70bcff")
const CLOCK := Color("70fffd")
const SMALL := 0.7                                          # dòng thư dài hơn nữa thì cắt bằng dấu ba chấm, tên đầy đủ ở bên phải

# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const Kit = preload("kit.gd")
const ART := Kit.RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/khung_sang","chung/nut_dong","chung/nut_chinh",
	"chung/nut_nguy_hiem","chung/dong_ds","chung/dong_ds_chon","chung/o_nhap","chung/dong","chung/bac","chung/khoa","xa-hoi/thu_dong","xa-hoi/thu_mo"]
const SHEET := "MainGame/MailBox/"

signal picked(id)

var letters := {}                                           # số thư → đường dẫn dòng
var pane := ScrollContainer.new()

# Gọi trước build(). Bộ hình thiếu món nào thì giữ hình của prefab.
func ink(next):
	if not next or not next.ready(ART):
		return
	kit = next
	skins = {"Frame":{},"MainGame/Bag/Icon_GoldKhoa":{"piece":"chung/dong","whole":true},"MainGame/Bag/Icon_BacKhoa":{"piece":"chung/bac","whole":true},
		SUBJECT.get_base_dir():{"piece":"chung/dong_ds"},SENDER.get_base_dir():{"piece":"chung/dong_ds"},
		COINS.get_base_dir():{"piece":"chung/o_nhap"},SILVER.get_base_dir():{"piece":"chung/o_nhap"}}
	for row in [["Btn_Close",{"piece":"chung/nut_dong","whole":true,"spread":[8,8,8,8]}],["Icon_KhungThu",{}],
			["Background_Thu",{"piece":"chung/dong_ds","ratio":0.6,"spread":[0,4,0,8]}],["Background_Thu_hover",{"piece":"chung/dong_ds_chon","ratio":0.6,"spread":[0,4,0,8]}],
			["Icon_ThuOff",{"piece":"xa-hoi/thu_dong","whole":true}],["Icon_ThuOpen",{"piece":"xa-hoi/thu_mo","whole":true}],
			["Btn_Nhan",{"piece":"chung/nut_chinh","text":"Nhận"}],["Btn_XoaThu",{"piece":"chung/nut_nguy_hiem","text":"Xóa thư"}]]:
		skins[SHEET+row[0]] = row[1]

# Phần không có sẵn node trong prefab: nền giấy, khung nội dung, chữ "Đính kèm" in sẵn trên nền cũ, dấu khóa của tiền khóa.
func decorate():
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.backdrop(at("Frame"),"Hộp Thư",Rect2(0,10,1588,1000))
	lay(MESSAGE,kit.panel("chung/khung_sang",Rect2(539,284,990,348),0.5))
	var caption := Label.new()
	caption.text = "Đính kèm:"
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kit.write(caption,Kit.TEXT,36)
	at("Frame").add_child(kit.place(caption,Rect2(560,760,175,60)))
	for path in [COINS,SILVER]:
		at(path.get_base_dir()).add_child(kit.picture("chung/khoa",Rect2(44,26,24,26)))

func build(panel:Dictionary) -> bool:
	mixed = [LETTER+PARTS[2]]
	if not super(panel) or not complete():
		return false
	pane.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pane.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	seat(MESSAGE,pane)
	for path in [SUBJECT,SENDER,COINS,SILVER]:
		write(path,"")
	if kit:
		decorate()
	return true

# Gói nội dung có thể đi trước hoặc sau client. Thiếu một node cần dùng thì bên gọi giữ bảng cũ.
func complete() -> bool:
	return ([SUBJECT,SENDER,WORDS,COINS,SILVER]+PARTS.map(func(part): return LETTER+part)).all(func(path): return specs.get(path,{}).has("text")) \
		and [CLOSE,CLAIM,REMOVE,LETTER].all(func(path): return buttons.has(path)) and [MESSAGE,GOODS,LETTER+UNREAD,LETTER+READ].all(func(path): return nodes.has(path)) \
		and scrolls.has(LIST) and specs.get(ITEM,{}).has("image") and specs[LETTER].button.has("swap")

# Chữ của thư dài bao nhiêu cũng cuộn được.
func seat_message(node:RichTextLabel):
	node.reparent(pane,false)
	node.fit_content = true
	node.scroll_active = false
	node.size_flags_horizontal = SIZE_EXPAND_FILL
	dress(WORDS,node)

func seat_goods(shelf:ScrollContainer,row:HBoxContainer):
	seat(GOODS,shelf)
	shelf.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	row.add_theme_constant_override("separation",roundi(specs[ITEM.get_base_dir()].flow.gap))

# list: [{"id","title","sender","date","clock","read"}], theo thứ tự máy chủ gửi.
func show_letters(list:Array,chosen:int):
	var wanted := {}
	for i in list.size():
		var id:int = list[i].id
		wanted[id] = true
		if not letters.has(id):
			letters[id] = stamp(LETTER,nodes[LIST])
			for part in [PARTS[0],PARTS[1]]:
				at(letters[id]+part).text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
			press(letters[id]).pressed.connect(func(): picked.emit(id))
			if kit:
				at(letters[id]+PARTS[2]).position -= Vector2(18,8)   # ngày giờ nằm gọn trong viền của món
		var row:String = letters[id]
		nodes[LIST].move_child(at(row),i+1)                  # dòng mẫu ẩn luôn đứng đầu
		for pair in [[PARTS[0],list[i].title],[PARTS[1],list[i].sender]]:
			write(row+pair[0],pair[1])
			fit(row+pair[0],at(row+pair[0]),SMALL)
		write_runs(row+PARTS[2],([[list[i].date+" - ",DATE]] if list[i].date else [])+[[list[i].clock,CLOCK]])
		at(row+UNREAD).visible = not list[i].read
		at(row+READ).visible = list[i].read
		var normal:String = OPENED if id==chosen else specs[LETTER].button.swap.normal
		specs[row].button.swap.merge({"normal":normal,"disabled":normal},true)
		rest(row)
	for id in letters.keys():
		if not wanted.has(id):
			discard(letters[id],nodes[LIST])
			letters.erase(id)

func show_letter(title:String,sender:String,coins:String,silver:String):
	for pair in [[SUBJECT,title],[SENDER,sender],[COINS,coins],[SILVER,silver]]:
		write(pair[0],pair[1])
		fit(pair[0])
	pane.scroll_vertical = 0
	for path in [CLAIM,REMOVE]:
		rest(path)

func make_item() -> Button:
	return Slot.make(self,ITEM)
