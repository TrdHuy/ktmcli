extends ScrollContainer

const Spans = preload("name_spans.gd")
const COLORS = preload("contact_row.gd").COLORS
const HEADINGS := {
	"list":["Gia tộc","Tộc trưởng","Thành viên","Điểm","Bang hội"],
	"members":["Tên","Môn phái","Cấp","Chức vụ","Trạng thái"],
	"requests":["Người chơi","Môn phái","Cấp","Uy danh","Thời gian xin vào"]
}
const WIDTHS := {
	"list":[182,164,108,100,170],
	"members":[205,165,65,160,129],
	"requests":[175,152,60,103,234]
}
var group := ButtonGroup.new()
var list := VBoxContainer.new()
var buttons := []
var kit = null                                               # kit.gd, null thì dùng dòng cũ
var item_count:int:
	get: return buttons.size()

func _init():
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(list)

static func rank_name(rank:int) -> String:
	if rank<=0:
		return "Thành viên"
	return {1:"Tộc trưởng",2:"Tộc phó"}.get(rank,"Không rõ")

@warning_ignore("integer_division")
static func timestamp(ticks) -> String:
	var unix:int = int(ticks if ticks else 0)/10000000-62135596800
	var moment := Time.get_datetime_dict_from_unix_time(unix)
	return "%02d:%02d - %02d/%02d/%04d"%[moment.hour,moment.minute,moment.day,moment.month,moment.year]

func clear():
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	group = ButtonGroup.new()
	buttons.clear()
	scroll_vertical = 0

func line(mode:String,values:Array,colors:Dictionary,header:=false) -> Button:
	var row := Button.new()
	row.custom_minimum_size = Vector2(738,35 if header else 49)
	if header:
		row.flat = true
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.focus_mode = FOCUS_NONE
	else:
		row.toggle_mode = true
		row.button_group = group
		buttons.append(row)
	list.add_child(row)
	var x := 7
	for i in values.size():
		var field := Label.new()
		row.add_child(field)
		field.mouse_filter = MOUSE_FILTER_IGNORE
		field.clip_text = true
		field.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		field.text = Spans.plain(str(values[i])) if values[i]!=null else ""
		field.add_theme_color_override("font_color",Color("ffda8b") if header else colors.get(i,Color.WHITE))
		field.position.x = x
		field.size = Vector2(WIDTHS[mode][i]-4,row.custom_minimum_size.y)
		x += WIDTHS[mode][i]
		if kit:
			if i==0:                                         # cột đầu tránh cành trúc của hình dòng
				field.position.x += 14
				field.size.x -= 14
			kit.relabel(field,field.text,21)
	if kit and not header:
		kit.row(row)
	return row

func add(mode:String,entry:Dictionary,factions:Dictionary) -> Button:
	if mode=="list" and buttons.is_empty():
		line(mode,HEADINGS[mode],{},true)
	var values := []
	var colors := {}
	if mode=="list":
		values = [entry[2],entry[3],entry[7],entry[4],entry[8]]
	else:
		var school:Dictionary = factions.get(str(entry.get(3 if mode=="members" else 4,0)),{})
		var name:String = school.get("Name","")
		colors[1] = COLORS.get(int(school.get("Elemental",0)),Color.WHITE)
		if mode=="members":
			var online:bool = entry[7]==1
			values = [entry[2],name,entry[5],rank_name(entry[4]),"ONLINE" if online else "OFFLINE"]
			colors[4] = Color.GREEN if online else Color.RED
		else:
			values = [entry[3],name,entry[6],entry[7],timestamp(entry.get(8))]
	return line(mode,values,colors)

func select(index:int):
	buttons[index].button_pressed = true
