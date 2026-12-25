extends Panel

var list := ItemList.new()
var overview := Label.new()
var previous := []
var scores := []
var groups := []
# Bảng dựng từ prefab (role_window.gd). Khi có, danh sách ở đây bị ẩn và chỉ giữ trạng thái.
var window:Control

func _ready():
	size = Vector2(638,465)
	hide()
	add_child(list)
	hidden.connect(reset)
	list.position = Vector2(16,76)
	list.size = Vector2(606,370)
	add_child(overview)
	overview.position = Vector2(16,16)
	overview.size = Vector2(456,55)
	overview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := Button.new()
	close.text = "Đóng"
	close.position = Vector2(500,10)
	close.size = Vector2(114,48)
	close.pressed.connect(hide)
	add_child(close)

func reset():
	previous = []
	scores = []
	groups = []
	list.clear()
	overview.text = ""
	if window:
		window.show_reputes([])

func refresh(catalog:Array,entries,prestige:int,honor:int,wealth:int):
	# The profile header uses truncated units of ten thousand. Honor packets
	# refresh the header independently of the reputation categories.
	var next := [prestige,honor,wealth/10000]
	if scores!=next:
		scores = next
		overview.text = "Uy danh %d · Vinh dự %d · Tài phú %d"%scores
	if previous and previous[0]==entries and is_same(groups,catalog):
		return
	groups = catalog
	previous = [entries].duplicate(true)
	list.clear()
	var shown := []
	for group in catalog:
		shown.append({"name":group.Name,"rows":[]})
		var index := list.add_item(group.Name)
		list.set_item_selectable(index,false)
		list.set_item_custom_fg_color(index,Color("f6d78b"))
		if not entries is Array:
			continue
		for row in entries:
			if int(row[1]/100.0)!=group.Id:
				continue
			for entry in group.Class:
				if entry.Id!=row[1]%100:
					continue
				var progress := "0/0"
				for level in entry.Level:
					if level.Id==row[2]:
						progress = "%d/%d"%[row[3],level.LevelUp]
						break
				var item := list.add_item("    %s · Cấp %d · %s"%[entry.Name,row[2],progress])
				list.set_item_selectable(item,false)
				shown.back().rows.append({"name":entry.Name,"level":row[2],"progress":progress})
				break
	if window:
		window.show_reputes(shown)
