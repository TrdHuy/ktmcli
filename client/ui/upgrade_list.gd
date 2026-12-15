extends Panel

const ItemBox = preload("res://ui/item_box.gd")
var board := Control.new()
var backdrop := TextureRect.new()
var scroll := ScrollContainer.new()
var bag := GridContainer.new()
var target := ItemBox.new()
var slots := GridContainer.new()
var tabs := []
var details := Label.new()
var estimate := RichTextLabel.new()
var submit := Button.new()
var close := Button.new()
var events := []
var purse = preload("res://ui/money_grid.gd").new(23)
var inspections := []
var state := {}

func place(node:Control,x:int,y:int,w:int,h:int):
	board.add_child(node)
	node.size = Vector2(w,h)
	node.position = Vector2(x,y)-node.size/2

func style(line:Label,text:String,color:String,font_size:=30):
	line.text = text
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_theme_color_override("font_color",Color(color))
	line.add_theme_color_override("font_outline_color",Color("292727"))
	line.add_theme_constant_override("outline_size",5)
	line.add_theme_font_size_override("font_size",font_size)

func caption(text:String,x:int,y:int,w:int,h:int,color:String,font_size:=30):
	var line := Label.new()
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	style(line,text,color,font_size)
	place(line,x,y,w,h)

func add_box(parent:GridContainer,index:int,width:int):
	var box := ItemBox.new()
	parent.add_child(box)
	box.custom_minimum_size = Vector2.ONE*width
	box.pressed.connect(inspect.bind(box,index))

func region(sheet:Texture2D,x:int,y:int,w:int,h:int) -> Texture2D:
	if not sheet:
		return null
	var texture := AtlasTexture.new()
	texture.atlas = sheet
	texture.region = Rect2(x,y,w,h)
	return texture

func skin(button:Button,text:String,image:Texture2D):
	button.text = "" if image else text
	for mode in ["normal","hover","pressed"]:
		if not image:
			button.remove_theme_stylebox_override(mode)
			continue
		var bg := StyleBoxTexture.new()
		bg.texture = image
		button.add_theme_stylebox_override(mode,bg)

func drain() -> Array:
	var batch := events.duplicate()
	events.clear()
	return batch

func change(kind:int):
	events.append({"action":"kind","kind":kind,"owner":state.owner})

func inspect(button:ItemBox,index:int):
	var item:Dictionary = button.get_meta("item",{})
	if not item:
		return
	var actions := []
	if item.enabled or index!=-2:
		var action := {"op":item_operation(),"owner":state.owner,
			"action":"add" if index==-2 else "remove","index":index,"id":item.db,"key":item.key}
		actions.append({"label":"Đặt lên" if index==-2 else "Tháo xuống","intent":action})
	inspections.append({"op":"inspect_item","row":item.row,"actions":actions})

func send():
	events.append({"action":"submit","owner":state.owner,"selection":state.selection})

func fill(button:ItemBox,item:Dictionary,icons:Dictionary,textures:Dictionary,inventory:Dictionary):
	button.set_meta("item",item)
	var cell := {}
	if item:
		cell = inventory.get("slots",{}).get(item.index,{})
		if not cell or cell.source[1]!=item.db:
			cell = {"name":item.name,"count":item.count,"icon":icons.get(item.icon,[]),"id":item.row[2]}
	button.display(cell,textures,false)

func item_operation() -> String:
	return "level_up_item"

func build_grid(x:int,y:int):
	close.pressed.connect(func():events.append({"action":"close"}))
	submit.pressed.connect(send)
	target.pressed.connect(inspect.bind(target,-1))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.add_child(bag)
	bag.columns = 6
	bag.add_theme_constant_override("h_separation",8)
	bag.add_theme_constant_override("v_separation",8)
	slots.columns = 5
	slots.add_theme_constant_override("h_separation",20)
	slots.add_theme_constant_override("v_separation",20)
	place(slots,x,y,680,400)
	for i in 15:
		add_box(slots,i,120)

func refresh_grid(icons:Dictionary,textures:Dictionary,inventory:Dictionary,width:=109):
	var indexed := {}
	var capacity:int = inventory.get("capacity",0)
	for item in state.bag:
		indexed[item.index] = item
		capacity = maxi(capacity,item.index+1)
	while bag.get_child_count()>capacity:
		bag.get_child(-1).free()
	for i in capacity:
		if bag.get_child_count()<=i:
			add_box(bag,-2,width)
		fill(bag.get_child(i),indexed.get(i,{}),icons,textures,inventory)
	fill(target,state.target,icons,textures,inventory)
	for i in 15:
		fill(slots.get_child(i),state.stones.get(i,{}),icons,textures,inventory)
