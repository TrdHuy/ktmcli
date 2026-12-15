extends "res://ui/role_preview.gd"

var reserve := CheckButton.new()
var state := {}
var identity:Label
var faction:Label
var scores:Label
var pictures := {}
var prompt = preload("res://ui/advertise_item.gd").new()

func _ready():
	var background := StyleBoxFlat.new()
	background.bg_color = Color("201e1c")
	add_theme_stylebox_override("panel",background)
	hide()
	set_process(false)
	size = Vector2(318,465)
	position = Vector2(-320,0)
	identity = label_at(Vector2(6,2),Vector2(306,24),17)
	faction = label_at(Vector2(6,26),Vector2(306,21),16)
	scores = label_at(Vector2(6,47),Vector2(306,40),14)
	for i in GRID.size():
		var slot := ItemBox.new()
		add_child(slot)
		slot.focus_mode = Control.FOCUS_NONE
		slot.position = Vector2(22+55*GRID[i][0],90+55*GRID[i][1])
		slot.scale = Vector2.ONE*0.66
		slot.size = Vector2(80,80)
		slot.add_theme_font_size_override("font_size",17)
		slot.pressed.connect(show_item.bind(i))
		equipment.append(slot)
	add_child(reserve)
	reserve.text = "Xem bộ dự phòng"
	reserve.position = Vector2(21,419)
	reserve.size = Vector2(275,44)
	reserve.toggled.connect(func(_on): prompt.dismiss())
	add_child(prompt)
	hidden.connect(prompt.dismiss)
	prompt.ok.pressed.connect(confirm)

func preview_area() -> Rect2:
	return Rect2(77,145,162,218)

func reset():
	hide()
	state = {}
	skin = {}
	glow = {}
	frames = []
	effects = {}
	material = null
	slots = {}
	set_process(false)
	prompt.dismiss()
	pictures = {}
	for slot in equipment:
		slot.display({},{},false)

func display_own(card:Dictionary,textures:Dictionary,snapshot:Dictionary):
	if not card:
		reset()
		return
	if state.get("id")!=card.id or skin!=card.skin or glow!=card.get("glow",{}) or male!=card.male:
		male = card.male
		skin = card.skin
		glow = card.get("glow",{})
		frames = []
		effects = {}
		material = null
		age = 0
		set_process(false)
		queue_redraw()
	state = snapshot.duplicate(true)
	identity.text = "%s   ·   Cấp %d"%[card.name,card.level]
	faction.text = "%s   %s"%[card.school,card.element]
	faction.add_theme_color_override("font_color",card.color)
	scores.text = "Vinh dự  %d    Uy danh  %d\nTài phú  %d"%[state.world,state.prestige,state.wealth]
	pictures = textures
	slots = card.slots
	for i in equipment.size():
		var cell:ItemBox = equipment[i]
		var data:Dictionary = slots.get(i,{})
		cell.display(data,textures,false)
		if not data:
			cell.text = POSITIONS[i]
		cell.tooltip_text = data.get("name",POSITIONS[i])
		cell.add_theme_color_override("font_color",data.get("color",Color.WHITE))
	show()

func show_item(index:int):
	if slots.has(index) and not prompt.visible and state.reserve==reserve.button_pressed:
		var item:Dictionary = slots[index]
		events.append({"op":"inspect_item","row":item.source,"actions":item.actions})

func act(intent:Dictionary,whisper:String=""):
	if not visible or state.reserve!=reserve.button_pressed:
		return
	var index:int = intent.item.using-(100 if state.reserve else 0)
	var cell:Dictionary = slots.get(index,{})
	if not cell or cell.actions[0].intent.item!=intent.item:
		return
	match intent.action:
		"unequip":
			events.append({"op":"bag_modify","action":"unequip","item":intent.item})
		"share":
			if intent.get("confirmed",false):
				events.append({"op":"warehouse","action":"advertise","item":intent.item,
					"db":intent.item.db,"site":intent.item.site,"channel":intent.channel,
					"to":intent.to,"content":intent.content})
			else:
				prompt.present(intent,cell,pictures,whisper)

func confirm():
	var action:Dictionary = prompt.result()
	if action:
		act(action)
