extends Control

const COLORS := {1:Color("ffff1a"),2:Color("00ff00"),3:Color("8abdff"),4:Color("ffac47"),5:Color("c8bcbc")}

var slots := []
var selected := -1
var count := 0

func _ready():
	custom_minimum_size = Vector2(314,48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 4:
		var button := Button.new()
		button.position.y = (i-3)*64
		button.size = custom_minimum_size
		add_child(button)
		slots.append({"button":button,"title":caption(button,12,142),
			"level":caption(button,156,40),"school":caption(button,198,108)})

func caption(button:Button,x:int,width:int) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position.x = x
	label.size = Vector2(width,48)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_child(label)
	return label

func display(choices:Array,factions:Dictionary):
	count = mini(choices.size(),slots.size())
	selected = -1
	for i in slots.size():
		var slot:Dictionary = slots[i]
		slot.button.button_pressed = false
		slot.button.toggle_mode = i<count
		slot.button.text = "" if i<count else "Tạo mới"
		for label in [slot.title,slot.level,slot.school]:
			label.visible = i<count
		if i<count:
			var row:Dictionary = choices[i]
			var school:Dictionary = factions.get(str(row.get("faction",0)),{})
			slot.title.text = row.name
			slot.level.text = str(row.level)
			slot.school.text = school.get("Name","")
			slot.school.add_theme_color_override("font_color",COLORS.get(int(school.get("Elemental",0)),Color.WHITE))
	select(0)

func select(index:int) -> bool:
	if index<0 or index>=count:
		return false
	selected = index
	for i in count:
		slots[i].button.button_pressed = i==index
	return true
