extends Control

const COLORS := {1:Color("ffff1a"),2:Color("00ff00"),3:Color("8abdff"),4:Color("ffac47"),5:Color("c8bcbc")}

var intros := []
var sheets := []
var model := preload("res://ui/account/login/role_intro.gd").new()
var slots := []
var selected := -1
var count := 0

func _ready():
	custom_minimum_size = Vector2(314,48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(model)
	set_notify_transform(true)
	visibility_changed.connect(release_hidden)
	get_viewport().size_changed.connect(layout)
	for i in 4:
		var button := Button.new()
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
			slot.sex = int(row.get("sex",-1))
			slot.title.text = row.name
			slot.level.text = str(row.level)
			slot.school.text = school.get("Name","")
			slot.school.add_theme_color_override("font_color",COLORS.get(int(school.get("Elemental",0)),Color.WHITE))
	if not select(0):
		model.stop()
		layout()

func select(index:int) -> bool:
	if index<0 or index>=count:
		return false
	selected = index
	for i in count:
		slots[i].button.button_pressed = i==index
	var sex:int = slots[index].sex
	if sex in [0,1] and sex<intros.size() and sex<sheets.size() and sheets[sex]:
		model.play(intros[sex],sheets[sex])
	else:
		model.stop()
	layout()
	return true

func release_hidden():
	if not is_visible_in_tree():
		model.stop()
		intros = []
		sheets = []

func layout():
	# The form remains anchored at bottom center. Place the buttons at the
	# left of the animated model, retaining the compact layout for old packs.
	var view := get_viewport_rect().size
	var ratio := view.y/1080.0
	for i in slots.size():
		var button:Button = slots[i].button
		if model.visible:
			# Each slot spans 360 x 120 at reference resolution. Its center
			# is 182 px from the left and measured from the panel top.
			button.scale = Vector2.ONE*(360*ratio/custom_minimum_size.x)
			button.size.y = custom_minimum_size.x/3
			var center:float = view.y/2+([134,264,398,525][i]-317.75)*ratio
			button.global_position = Vector2(2*ratio,center-60*ratio)
		else:
			button.scale = Vector2.ONE
			button.size.y = 48
			button.position = Vector2(0,(i-3)*64)
		for label in button.get_children():
			label.size.y = button.size.y
	model.layout()

func _notification(what:int):
	if what==NOTIFICATION_TRANSFORM_CHANGED and is_node_ready() and model.visible:
		layout()
