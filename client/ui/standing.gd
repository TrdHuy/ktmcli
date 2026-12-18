extends Panel

var list := ItemList.new()
var overview := Label.new()
var previous := []

func _ready():
	size = Vector2(638,465)
	hide()
	add_child(list)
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

func refresh(catalog:Array,entries,prestige:int,honor:int,wealth:int):
	var values := [entries,prestige,honor,wealth]
	if previous==values:
		return
	previous = values.duplicate(true)
	overview.text = "Uy danh %d · Vinh dự %d · Tài phú %d"%[prestige,honor,wealth]
	list.clear()
	for group in catalog:
		var index := list.add_item(group.Name)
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
				list.add_item("    %s · Cấp %d · %s"%[entry.Name,row[2],progress])
				break
