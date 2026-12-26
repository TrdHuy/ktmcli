extends "prefab_view.gd"
# Bảng Nhiệm Vụ theo prefab UITaskBox: cây nhiệm vụ bên trái, mô tả, mục tiêu, phần thưởng bên phải. File này chỉ biết tên
# node và cách hiện dữ liệu; chọn nhiệm vụ, đi tới mục tiêu và bỏ nhiệm vụ nằm ở quest_book.gd.

const Slot = preload("item_slot.gd")
const CLOSE := "Frame/Button Close"
const LIST := "Frame/Left Task Box/Viewport/Content"
const GROUP := LIST+"/Task Category Prefab"
const QUEST := LIST+"/Task Item Prefab"
const INFO := "Frame/Task Content/"
const NAME := INFO+"Task Name"
const DONE := INFO+"Complete Icon"
const STORY := INFO+"Task Description Box/Description/Quest Description Text"
const TARGET := INFO+"Task Target Box"
const OBJECTIVE := TARGET+"/Task Detail Text"
const PROGRESS := TARGET+"/Task Progress Text"
const AWARD_BOX := INFO+"Award Box"
const AWARDS := AWARD_BOX+"/Task Award Text"
const ITEMS := AWARD_BOX+"/Award Items List"
const ITEM := ITEMS+"/Award Item Prefab"
const LEVEL := "Frame/Bottom Box/Require Level Text"
const ABANDON := "Frame/Bottom Box/Button Abandon"
# Màu UITaskBox.cs ghi lúc chạy.
const REACHED := Color("93ff0f")
const TOO_EARLY := Color("ff0f0f")
const CAPTION := Color("fdc091")
const AMOUNT := Color("faed00")

signal picked(value)                                        # {"kind"} của một nhóm hoặc số của một nhiệm vụ

var field := Control.new()                                  # phần cuộn, các dòng nằm theo tọa độ
var heads := {}                                             # loại nhiệm vụ → đường dẫn dòng tên nhóm
var lines := []                                             # dòng nhiệm vụ dùng lại khi cuộn: {"path","row"}
var entries := []                                           # mọi dòng đang mở, theo thứ tự: loại nhiệm vụ hoặc nhiệm vụ
var chosen := -1

func build(panel:Dictionary) -> bool:
	mixed = [PROGRESS,AWARDS]
	if not super(panel) or not complete():
		return false
	nodes[LIST].add_child(field)
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	scroller(LIST).get_v_scroll_bar().value_changed.connect(func(_value): place())
	return true

# Gói nội dung có thể đi trước hoặc sau client. Thiếu một node cần dùng thì bên gọi giữ bảng cũ.
func complete() -> bool:
	return [NAME,STORY,OBJECTIVE,PROGRESS,AWARDS,LEVEL,GROUP+"/Category Name",QUEST+"/Task Name"].all(func(path): return specs.get(path,{}).has("text")) \
		and [CLOSE,TARGET,ABANDON].all(func(path): return buttons.has(path)) and [DONE,AWARD_BOX,QUEST+"/Complete Icon"].all(func(path): return nodes.has(path)) \
		and [GROUP,QUEST].all(func(path): return specs[path].has("toggle")) and scrolls.has(LIST) and specs.get(ITEM,{}).has("image")

# groups: [{"kind","name","open","rows":[{"id","name","done"}]}]. Nhánh chính có hơn 400 nhiệm vụ nên chỉ dựng đủ số dòng
# phủ khung nhìn, cuộn tới đâu ghi lại nội dung tới đó.
func show_quests(groups:Array,id:int):
	entries.clear()
	for group in groups:
		if not heads.has(group.kind):
			heads[group.kind] = stamp(GROUP,field)
			press(heads[group.kind]).pressed.connect(func(): picked.emit({"kind":group.kind}))
		write(heads[group.kind]+"/Category Name",group.name)
		turn(heads[group.kind],group.open)
		at(heads[group.kind]).position = Vector2(0,entries.size()*step())
		entries.append(group.kind)
		if group.open:
			entries.append_array(group.rows)
	field.custom_minimum_size.y = entries.size()*step()-gap()
	chosen = id
	place(true)

func gap() -> float:
	return specs[LIST].flow.gap

func step() -> float:
	return specs[QUEST].rect[3]+gap()

func place(all:=false):
	while lines.size()<ceili(specs[LIST.get_base_dir()].rect[3]/step())+1:
		var line := {"path":stamp(QUEST,field),"row":null}
		press(line.path).pressed.connect(func(): picked.emit(line.row.id))
		lines.append(line)
	var first := maxi(0,floori(scroller(LIST).scroll_vertical/step()))
	for i in range(first,first+lines.size()):
		var line:Dictionary = lines[i%lines.size()]
		var row = entries[i] if i<entries.size() else null
		at(line.path).visible = row is Dictionary
		if not row is Dictionary or not all and is_same(line.row,row):
			continue
		line.row = row
		at(line.path).position = Vector2(0,i*step())
		write(line.path+"/Task Name",row.name)
		fit(line.path+"/Task Name")
		at(line.path+"/Complete Icon").visible = row.done
		turn(line.path,row.id==chosen)

func mark(id:int):
	chosen = id
	for line in lines:
		if line.row:
			turn(line.path,line.row.id==id)

func show_quest(row:Dictionary):
	mark(row.get("id",-1))
	write(NAME,row.get("title",""))
	fit(NAME)
	at(DONE).visible = row.get("done",false)
	write(LEVEL,row.get("range",""),REACHED if row.get("eligible",false) else TOO_EARLY)
	var progress:String = row.get("progress","")
	write_runs(PROGRESS,[["Tiến độ:",CAPTION],[" "+progress,shade(specs[PROGRESS].text.color)]] if progress else [])
	var awards := []
	for part in row.get("rewards","").split(", ",false):
		awards.append([(", " if awards else "")+part.get_slice(": ",0)+": ",shade(specs[AWARDS].text.color)])
		awards.append([part.get_slice(": ",1),AMOUNT])
	write_runs(AWARDS,awards)
	fit(AWARDS)
	rest(ABANDON)

# Hàng phần thưởng: ngang tâm với danh sách trong prefab, cuộn ngang khi nhiều món.
func seat_items(shelf:ScrollContainer,row:HBoxContainer):
	seat(AWARD_BOX,shelf)
	var list:Array = specs[ITEMS].rect
	var tall:float = specs[ITEM].rect[3]
	shelf.set_anchors_preset(PRESET_TOP_LEFT)
	shelf.position = Vector2(list[0],list[1]-tall/2)
	shelf.size = Vector2(specs[AWARD_BOX].rect[2]-list[0],tall)
	shelf.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shelf.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	row.add_theme_constant_override("separation",roundi(specs[ITEMS].flow.gap))

func make_item(item:Dictionary,textures:Dictionary) -> Button:
	var cell := Slot.make(self,ITEM)
	cell.display({"id":item.source[2],"name":item.name,"count":item.quantity,"icon":item.icon,"source":item.source,"equip":false},textures,false)
	return cell
