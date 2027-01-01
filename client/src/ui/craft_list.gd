# Danh sách công thức của bảng Kỹ Năng Sống. Một nghề có tới 729 công thức nên chỉ dựng những dòng đang thấy rồi dùng lại chúng khi cuộn.
extends ScrollContainer

signal picked(id:int)

const Cell = preload("item_box.gd")
const Fit = preload("fit_text.gd")
const TALL := 78.0

var kit = null
var textures := {}
var rows := []                 # các dòng qua được bộ lọc, hình dạng PanelView.CRAFTING.row
var chosen := -1
var lines := []
var body := Control.new()
var bar_style := {}

func _init():
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	add_child(body)
	get_v_scroll_bar().value_changed.connect(func(_value): lay())
	resized.connect(lay)

func display(next:Array,id:int,reveal:bool):
	rows = next
	chosen = id
	body.custom_minimum_size = Vector2(0,rows.size()*TALL)
	if reveal:
		show_chosen()
	lay()

# Cuộn tới dòng đang chọn nếu nó nằm ngoài khung.
func show_chosen():
	var at := rows.find_custom(func(row): return row.id==chosen)
	if at<0:
		scroll_vertical = 0
	elif at*TALL<scroll_vertical or (at+1)*TALL>scroll_vertical+size.y:
		await get_tree().process_frame                        # thanh cuộn nhận chiều cao mới ở khung sau
		scroll_vertical = maxi(0,int(at*TALL-size.y/3))

# Nút đang hiện của một công thức, null khi nó nằm ngoài phần đang thấy.
func node_of(id:int) -> Button:
	for made in lines:
		if made.node.visible and made.row.id==id:
			return made.node
	return null

func roll_to(id:int):
	var at := rows.find_custom(func(row): return row.id==id)
	if at>=0:
		scroll_vertical = maxi(0,int(at*TALL-size.y/3))

func lay():
	if not is_inside_tree():
		return
	var need := mini(rows.size(),ceili(size.y/TALL)+1)
	while lines.size()<need:
		lines.append(line())
	var first := clampi(int(scroll_vertical/TALL),0,maxi(0,rows.size()-need))
	for i in lines.size():
		lines[i].node.visible = i<need
		if i<need:
			fill(lines[i],first+i)

func line() -> Dictionary:
	var node := Button.new()
	var cell := Cell.new()
	var made := {"node":node,"cell":cell,"name":Label.new(),"note":Label.new(),"lock":TextureRect.new(),"rule":ColorRect.new(),"row":{}}
	body.add_child(node)
	node.size = Vector2(336,TALL)
	node.toggle_mode = true
	node.pressed.connect(func():
		node.set_pressed_no_signal(made.row.id==chosen)
		picked.emit(made.row.id))
	for child in [made.rule,cell,made.name,made.note,made.lock]:
		child.mouse_filter = MOUSE_FILTER_IGNORE
		node.add_child(child)
	cell.focus_mode = FOCUS_NONE
	cell.scale = Vector2.ONE*0.8
	cell.position = Vector2(10,7)
	for row in [[made.name,Vector2(86,4),Vector2(212,36)],[made.note,Vector2(86,39),Vector2(240,32)]]:
		row[0].position = row[1]
		row[0].size = row[2]
		row[0].clip_text = true
		row[0].text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row[0].vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.name.size.x = 240
	made.rule.position = Vector2(8,TALL-1)
	made.rule.size = Vector2(320,1)
	made.rule.color = Color("8a7a5877")
	made.lock.position = Vector2(298,24)
	made.lock.size = Vector2(28,32)
	made.lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if kit:
		dress(made)
	return made

func dress(made:Dictionary):
	kit.cell(made.cell)
	kit.write(made.name,kit.NAME,26)
	kit.write(made.note,kit.TEXT,22,Color("4b4a42"))
	made.lock.texture = kit.image("chung/khoa")
	for state in ["normal","hover","disabled","focus"]:
		made.node.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["pressed","hover_pressed"]:
		made.node.add_theme_stylebox_override(state,bar_style.chosen)

func wear(next,style:StyleBox):
	kit = next
	bar_style.chosen = style
	for made in lines:
		dress(made)

func fill(made:Dictionary,index:int):
	var row:Dictionary = rows[index]
	made.node.position = Vector2(0,index*TALL)
	made.node.set_pressed_no_signal(row.id==chosen)
	made.rule.visible = row.id!=chosen
	if is_same(made.row,row):
		return
	made.row = row
	made.name.text = row.name
	made.note.text = row.note
	made.node.tooltip_text = row.name
	made.cell.display(row.merged({"locked":false},true),textures,false)
	made.lock.visible = row.locked
	made.name.size.x = 208 if row.locked else 240
	if kit:
		made.name.add_theme_font_size_override("font_size",Fit.points(made.name.get_theme_font("font"),row.name,Vector2(made.name.size.x,60),26,20,false))
	for child in [made.cell,made.name,made.note]:
		child.modulate.a = 0.55 if row.locked else 1.0
