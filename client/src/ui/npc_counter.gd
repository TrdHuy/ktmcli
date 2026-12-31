extends Control

# Buyback on the left, the bag with every balance on the right.
const Art = preload("shop_art.gd")
const Fit = preload("fit_text.gd")
const Item = preload("item_box.gd")
var grid := preload("bag_slots.gd").new(5)
var inventory_scroll:ScrollContainer
# UIShop.prefab: five whole columns and the edge of the sixth, which shows that the
# bag goes on. Unity draws no scroll bar here.
const BAG := Rect2(618,14,736,680)
var returns := VBoxContainer.new()
# UIShop.prefab: plain money on the first row, bound money below it.
var purse := preload("money_grid.gd").new(30,[2,1,3,0])
var sheet := {}
var events := []
var kit = null                                               # bộ Thủy Mặc, xem dress() của shop.gd

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	returns.size_flags_horizontal = SIZE_EXPAND_FILL
	returns.add_theme_constant_override("separation",30)
	for row in [[Rect2(10,36,592,846),returns],[BAG,grid]]:
		var scroll := ScrollContainer.new()
		if row[1]==grid:
			inventory_scroll = scroll
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
			scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		else:
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.add_child(row[1])
		Art.place(self,scroll,row[0])
	Art.place(self,purse,Rect2(630,712,730,160))

func dress(next):
	kit = next
	grid.rims = kit.rims()
	grid.face = kit.font(kit.BRIGHT)
	kit.scrollbar(returns.get_parent_control().get_v_scroll_bar())
	purse.dress(kit)

func artwork(images:Dictionary):
	sheet = {"shop":images.shop} if images.get("shop") else {}

func load_items(data:Dictionary,textures:Dictionary,animate:bool):
	if not animate or data.reload:
		grid.clear()
	if not animate:
		inventory_scroll.scroll_horizontal = 0
	for slot in grid.display(data.capacity,data.slots,textures,animate and not data.reload):
		slot.pressed.connect(inspect.bind(slot,true))
	if data.has("buyback"):
		for old in returns.get_children():
			returns.remove_child(old)
			old.queue_free()
		for item in data.buyback:
			add_return(item,textures)

func add_return(item:Dictionary,textures:Dictionary):
	var line := Control.new()
	line.custom_minimum_size = Vector2(570,170)
	returns.add_child(line)
	var cell := Item.new()
	cell.focus_mode = FOCUS_NONE
	if kit:
		line.add_child(kit.panel("chung/dong_ds",Rect2(0,0,570,170),0.6))
		kit.cell(cell)
	Art.place(line,cell,Rect2(31,35,100,100))
	cell.display(item,textures,false)
	cell.pressed.connect(inspect.bind(cell,false))
	var column := Control.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	Art.place(line,column,Rect2(178,16,380,138))
	for row in [[item.name,Rect2(0,0,380,70),item.color],[item.cost,Rect2(0,78,200,52),Color("ffdf3d")]]:
		var words := Art.caption(column,row[1],row[2],26,HORIZONTAL_ALIGNMENT_LEFT)
		if kit:
			kit.write(words,kit.TEXT,30,kit.GOLD if row[0]==item.cost else kit.tone(row[2]))
		Fit.fit(words,row[0],30 if kit else 26)
	var button := Button.new()
	button.focus_mode = FOCUS_NONE
	button.add_theme_font_size_override("font_size",26)
	Art.skin(button,sheet,"Btn_Mua","Mua lại")
	if kit:
		kit.button(button,"chung/nut_chinh",30)
		button.text = "Mua lại"
	button.tooltip_text = "Mua lại"
	Art.place(line,button,Rect2(390,88,165,72))
	button.pressed.connect(recover.bind(item.db))
	if kit:
		return
	var back := Art.picture(line,Rect2(0,0,570,170))
	back.texture = Art.image(sheet,"Background_Show_ItemVP")
	back.show_behind_parent = true

func inspect(cell:Item,sell:bool):
	var item:Dictionary = cell.entry
	if visible and item:
		events.append({"op":"inspect_item","row":item.source,"actions":item.actions if sell else []})

func recover(db:int):
	if visible:
		events.append({"op":"shop","action":"recover","id":db})
