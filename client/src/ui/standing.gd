extends Panel

var list := ItemList.new()
var overview := Label.new()
var previous := []
var scores := []
var groups := []
var close := Button.new()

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
	close.text = "Đóng"
	close.position = Vector2(500,10)
	close.size = Vector2(114,48)
	close.pressed.connect(hide)
	add_child(close)

# Nằm gọn trong một tab của khung dựng từ prefab: bỏ nền và nút Đóng riêng.
func embed(extent:Vector2):
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	close.hide()
	size = extent
	overview.position = Vector2.ZERO
	overview.size = Vector2(extent.x,60)
	list.position = Vector2(0,70)
	list.size = extent-Vector2(0,70)

func reset():
	previous = []
	scores = []
	groups = []
	list.clear()
	overview.text = ""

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
	for group in catalog:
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
				break
