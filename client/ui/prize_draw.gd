extends Panel

class Journal extends RichTextLabel:
	var item_count := 0
	var records := []

	func reset():
		clear()
		records.clear()
		item_count = 0

	func append_line(value:String,color:Color=Color.WHITE):
		if item_count:
			newline()
		push_color(color)
		add_text(value)
		pop()
		item_count += 1

	func append_prize(row:Dictionary):
		append_line("Nhận được ")
		push_color(Color("1afff4"))
		add_text("%d cái "%row.qty)
		pop()
		push_meta(records.size())
		push_color(row.color)
		add_text("[%s]"%row.name)
		pop()
		pop()
		records.append(row)

const Cell = preload("res://ui/draw_cell.gd")
var events := []
var cells := []
var begin := Button.new()
var claim := Button.new()
var close := Button.new()
var methods := []
var history := Journal.new()
var award := RichTextLabel.new()
var board := TextureRect.new()
var clock := 0.0
var pulses := {}
var active := -1

func place(node:Control,center:Vector2,extent:Vector2):
	board.add_child(node)
	node.size = extent
	node.position = center-extent/2

func _ready():
	hide()
	add_child(board)
	board.size = Vector2(1434,893)
	board.scale = Vector2.ONE*2.0/3
	board.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	size = board.size*board.scale
	place(close,Vector2(1373,42),Vector2(56,56))
	place(begin,Vector2(592,357.5),Vector2(610,155))
	place(claim,Vector2(1228,771),Vector2(267,135))
	place(history,Vector2(1228,407),Vector2(318,575))
	place(award,Vector2(593,570),Vector2(512,125))
	history.scroll_following = true
	history.add_theme_font_size_override("normal_font_size",22)
	history.meta_clicked.connect(show_record)
	award.add_theme_font_size_override("normal_font_size",26)
	award.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	award.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	award.scroll_active = false
	close.pressed.connect(hide)
	begin.pressed.connect(request.bind(1))
	claim.pressed.connect(request.bind(2))
	var group := ButtonGroup.new()
	for spec in [["Đồng",684,158],["Đồng khóa",884,222],["Thẻ vòng quay",1151,274]]:
		var toggle := CheckBox.new()
		toggle.button_group = group
		toggle.text = spec[0]
		toggle.add_theme_font_size_override("font_size",24)
		place(toggle,Vector2(spec[1],42),Vector2(spec[2],56))
		methods.append(toggle)
	for i in 28:
		var cell := Cell.new()
		var x := mini(i,8) if i<=14 else maxi(22-i,0)
		var y := clampi(i-8,0,6) if i<=22 else 28-i
		place(cell,Vector2(183.46+102*x,175.39+102*y),Vector2(88,88))
		cell.pressed.connect(show_item.bind(cell))
		cells.append(cell)

func show_item(cell:Cell):
	if cell.entry:
		events.append({"op":"inspect_item","row":cell.entry.source})

func show_record(index:int):
	events.append({"op":"inspect_item","row":history.records[index].source})

func request(action:int):
	var method := 1 if methods[0].button_pressed else (2 if methods[1].button_pressed else 3)
	events.append({"op":"draw","action":action,"method":method})

func skin(button:Button,sheet:Texture2D,caption:String,y:int):
	button.text = "" if sheet else caption
	for mode in ["normal","hover","pressed","disabled"]:
		if not sheet:
			button.remove_theme_stylebox_override(mode)
			continue
		var style := StyleBoxTexture.new()
		style.texture = sheet
		var dy := button.size.y if mode=="disabled" else 0.0
		style.region_rect = Rect2(Vector2(1434,y+dy),button.size)
		button.add_theme_stylebox_override(mode,style)

func configure(rows:Array,textures:Dictionary):
	var sheet:Texture2D = textures.get("lucky")
	if sheet:
		var bg := AtlasTexture.new()
		bg.atlas = sheet
		bg.region = Rect2(Vector2.ZERO,board.size)
		board.texture = bg
		add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	else:
		board.texture = null
		remove_theme_stylebox_override("panel")
	skin(begin,sheet,"Rút thăm",0)
	skin(claim,sheet,"Lãnh thưởng",310)
	skin(close,sheet,"Đóng",580)
	for i in cells.size():
		cells[i].configure(rows[i],textures)
	methods[0].button_pressed = true
	history.reset()
	clock = 0
	active = -1
	pulses.clear()
	show()

func _process(delta:float):
	if not is_visible_in_tree():
		return
	clock = fmod(clock+delta,2.0)
	for i in cells.size():
		var age:float = pulses.get(i,-1.0)
		if age>=0:
			age += delta
			if age>=0.2:
				pulses.erase(i)
			else:
				pulses[i] = age
		cells[i].animate(clock,age)

func display(state:Dictionary,opening:bool=false,textures:Dictionary={}):
	if opening:
		configure(state.rows,textures)
	begin.disabled = not state.begin
	claim.disabled = not state.claim
	for toggle in methods:
		toggle.disabled = not state.choices
	while history.records.size()<state.history.size():
		history.append_prize(state.history[history.records.size()])
	if state.running:
		if active==state.index:
			return
		var starting := active<0
		active = state.index
		pulses[active] = 0.0
		cells[active].animate(clock,0)
		if not starting:
			return
		for cell in cells:
			cell.highlighted = false
			cell.queue_redraw()
	else:
		active = -1
	award.clear()
	if not state.running and state.index>=0:
		cells[state.index].highlighted = true
		cells[state.index].queue_redraw()
		var prize:Dictionary = state.rows[state.index]
		if prize.source:
			award.add_text("Nhận được ")
			award.push_color(Color("1afff4"))
			award.add_text("%d cái "%prize.qty)
			award.pop()
			award.push_color(prize.color)
			award.add_text("[%s]"%prize.name)
			award.pop()
			return
	award.append_text("Mỗi lượt quay tiêu hao [color=yellow]1000 Đồng[/color]\nẤn [color=green]Rút thăm[/color] để bắt đầu quay.")
