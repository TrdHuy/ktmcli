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

signal tapped(slot,point)                                   # point theo hệ tọa độ của bảng này
signal guest_tapped(index)

var slots := []                                             # đường dẫn sáu ô
var guests := []                                            # đường dẫn các dòng lời mời
var point := Vector2.ZERO                                   # chỗ vừa bấm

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
