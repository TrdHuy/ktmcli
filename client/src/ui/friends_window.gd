extends "prefab_view.gd"
# Bảng Hảo Hữu theo prefab UIFriendBox: ba tab, sáu ô bạn bè một trang, khung lời mời mở từ nút "Kết Bạn Nhanh" và menu
# của từng người. File này chỉ biết tên node và cách hiện dữ liệu; hành vi nằm ở friends.gd và friend_requests.gd.

const CLOSE := "Frame/Button Close"
const TABS := ["Frame/Tab Header/Toggle Friend List","Frame/Tab Header/Toggle Black List","Frame/Tab Header/Toggle Enemy List"]
const GRID := "Frame/Friend List"
const FRIEND := GRID+"/Toggle Friend Info Prefab"
const FACE := "/Avarta Box/Avarta"
const NAME := "/Player Name Text"
const ONLINE := "/Player Online Status Text"
const LEVEL := "/Player Level Text"
const SCHOOL := "/Player Faction Name Text"
const QUICK := "Frame/Bottom Panel/Button Open Ask To Be Friend List"
const PAGE := "Frame/Bottom Panel/Pagination Box/Text Page Info"
const BACK := "Frame/Bottom Panel/Pagination Box/Button Previous Page"
const FORWARD := "Frame/Bottom Panel/Pagination Box/Button Next Page"
const ASK := "Ask To Be Friend Frame"
const ASK_FRAME := ASK+"/Frame"
const ASK_CLOSE := ASK_FRAME+"/Button Close"
const ASK_LIST := ASK_FRAME+"/Pending List/Viewport/Content"
const GUEST := ASK_LIST+"/Player Info Prefab"
const TICK := "/Togle Select Player"
const ACCEPT := ASK_FRAME+"/Buttons Box/Button Add Friend"
const REJECT := ASK_FRAME+"/Buttons Box/Button Reject Friend"
const MENU := "Player Interaction Box"
const INFO := MENU+"/Button Browse Info"
const REMOVE := MENU+"/Button Remove"
const SLOTS := 6
const COLUMNS := 2

# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd. SIGNS cùng thứ tự với TABS.
const Kit = preload("kit.gd")
const SIGNS := ["xa-hoi/them_ban","xa-hoi/chan","xa-hoi/ke_thu"]
const ART := SIGNS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/khung_menu","chung/duong_ke","chung/nut_dong",
	"chung/nut_chinh","chung/nut_phu","chung/tab_ngang","chung/tab_ngang_chon","chung/dong_ds","chung/dong_ds_chon","chung/mui_trai_doi",
	"chung/mui_phai_doi","chung/o_tick","chung/o_tick_co","hud/khung_chan_dung"]
const SHEET := "MainGame/FriendBox/"

signal tapped(slot,point)                                   # point theo hệ tọa độ của bảng này
signal guest_tapped(index)

var slots := []                                             # đường dẫn sáu ô
var guests := []                                            # đường dẫn các dòng lời mời
var point := Vector2.ZERO                                   # chỗ vừa bấm

# Gọi trước build(). Bộ hình thiếu món nào thì giữ hình của prefab.
func ink(next):
	if not next or not next.ready(ART):
		return
	kit = next
	skins = {"Frame":{},ASK_FRAME:{},FRIEND+FACE.get_base_dir():{}}
	for row in [["line",{"piece":"chung/duong_ke","spread":[0,5,0,5]}],["Background_thongtin",{"piece":"chung/khung_menu","ratio":0.4}],
			["Btn_Clóe",{"piece":"chung/nut_dong","whole":true,"spread":[8,8,8,8]}],["background_ketban_thongtin",{"piece":"chung/dong_ds"}],
			["Background_avt_active",{"piece":"chung/dong_ds"}],["Background_active",{"piece":"chung/dong_ds_chon"}],
			["tick",{"piece":"chung/o_tick","whole":true}],["tick_active",{"piece":"chung/o_tick_co","whole":true}],
			["Btn_ketbannhanh",{"piece":"chung/nut_chinh","text":"Kết bạn nhanh","size":27}],["Btn_ThemBan",{"piece":"chung/nut_chinh","text":"Thêm bạn"}],
			["Btn_TuChoi",{"piece":"chung/nut_phu","text":"Từ chối","tint":Kit.INK}]]:
		skins[SHEET+row[0]] = row[1]
	for pair in [["Btn_Prev","mui_trai_doi"],["Btn_Next","mui_phai_doi"]]:
		skins[SHEET+pair[0]] = {"piece":"chung/"+pair[1],"whole":true,"spread":[8,8,8,8]}
		skins[SHEET+pair[0]+"_Disable"] = {"piece":"chung/"+pair[1],"whole":true,"spread":[8,8,8,8],"alpha":0.4}
	for row in [["Btn_Haohuu","Btn_Haohuu_Active","Hảo hữu"],["Btn_Chan","Btn_Chan_Active","Chặn"],["btn_kethu","btn_kethu_active","Kẻ thù"]]:
		skins[SHEET+row[0]] = {"piece":"chung/tab_ngang","text":row[2],"tint":Kit.INK}
		skins[SHEET+row[1]] = {"piece":"chung/tab_ngang_chon","text":row[2],"tint":Kit.ACCENT}
	for path in [INFO,REMOVE]:
		inks[path+"/Text"] = Kit.CREAM

func build(panel:Dictionary) -> bool:
	if not super(panel) or not complete():
		return false
	var box:Array = specs[FRIEND].rect
	var gap:Array = specs[GRID].flow.gap
	for i in SLOTS:
		var slot := stamp(FRIEND,nodes[GRID])
		@warning_ignore("integer_division")
		at(slot).position = Vector2(i%COLUMNS*(box[2]+gap[0]),i/COLUMNS*(box[3]+gap[1]))
		press(slot).gui_input.connect(remember.bind(slot))
		press(slot).pressed.connect(func(): tapped.emit(i,point))
		at(slot).hide()
		slots.append(slot)
		if kit:
			at(slot+FACE.get_base_dir()).add_child(kit.picture("hud/khung_chan_dung",Rect2(-26,-16,165,161)))
	if kit:
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		kit.backdrop(at("Frame"),"Hảo Hữu",Rect2(0,10,1588,1000))
		kit.backdrop(at(ASK_FRAME),"Yêu Cầu Kết Bạn",Rect2(0,10,954,835))
		for i in TABS.size():
			at(TABS[i]).add_child(kit.picture(SIGNS[i],Rect2(12,8,48,48)))
	return true

# Gói nội dung có thể đi trước hoặc sau client. Thiếu một node cần dùng thì bên gọi giữ bảng cũ.
func complete() -> bool:
	return ([PAGE]+[NAME,ONLINE,LEVEL,SCHOOL].map(func(part): return FRIEND+part)+[NAME,LEVEL,SCHOOL].map(func(part): return GUEST+part)).all(func(path): return specs.get(path,{}).has("text")) \
		and (TABS+[CLOSE,FRIEND,QUICK,BACK,FORWARD,ASK_CLOSE,GUEST+TICK,ACCEPT,REJECT,INFO,REMOVE]).all(func(path): return buttons.has(path)) \
		and nodes.has(FRIEND+FACE) and scrolls.has(ASK_LIST) and specs[GRID].get("flow",{}).get("gap") is Array

func remember(event:InputEvent,slot:String):
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		point = get_global_transform().affine_inverse()*(press(slot).get_global_transform()*event.position)

func show_tab(index:int):
	for i in TABS.size():
		turn(TABS[i],i==index)

# people: [{"name","school","color","level","online","face"}], tối đa sáu người.
func show_page(people:Array,label:String,back:bool,forward:bool):
	write(PAGE,label)
	enable(BACK,back)
	enable(FORWARD,forward)
	for i in SLOTS:
		var slot:String = slots[i]
		turn(slot,false)
		at(slot).visible = i<people.size()
		if i<people.size():
			var person:Dictionary = people[i]
			put(slot,person)
			write(slot+ONLINE,"[ONL]" if person.online else "[OFF]",Color.GREEN if person.online else Color.RED)
			show_face(i,person.face)

func put(row:String,person:Dictionary):
	write(row+NAME,person.name)
	write(row+LEVEL,person.level)
	write(row+SCHOOL,person.school,person.color)

# Chưa có hình đại diện của người này thì để hình mặc định của prefab.
func show_face(slot:int,image:Texture2D):
	var spec:Dictionary = specs[slots[slot]+FACE]
	at(slots[slot]+FACE).texture = image if image else sprite(spec.image.get("sprite",""))

func show_guests(people:Array):
	clear(ASK_LIST)
	guests = []
	for i in people.size():
		var row := add(GUEST)
		put(row,people[i])
		guests.append(row)
		var whole := Button.new()                            # bấm chỗ nào trong dòng cũng chọn, như bảng cũ
		whole.flat = true
		whole.mouse_filter = MOUSE_FILTER_PASS
		for state in ["normal","hover","pressed","focus"]:
			whole.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		at(row).add_child(whole)
		whole.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		whole.pressed.connect(func(): guest_tapped.emit(i))
	scroller(ASK_LIST).scroll_vertical = 0

func mark_guest(index:int):
	for i in guests.size():
		turn(guests[i]+TICK,i==index)
