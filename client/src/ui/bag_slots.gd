extends Control

# BagIndex runs down each column before continuing at the top of the next.
const ItemBox = preload("item_box.gd")
const CELL := 120
const PITCH := 140
var rows:int
var factor:float
var sheet:Texture2D
var background:StyleBoxTexture
# Viền theo phẩm chất và font của bộ Thủy Mặc. Rỗng thì ô vẽ như cũ.
var rims := []
var face:Font

func _init(row_count:=4,cell_size:=120.0):
	rows = row_count
	factor = cell_size/CELL

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE

func origin(index:int) -> Vector2:
	return Vector2(floori(index/float(rows)),index%rows)*PITCH*factor

func resize_slots(capacity:int) -> Array:
	var created := []
	while get_child_count()>capacity:
		var old := get_child(-1)
		remove_child(old)
		old.queue_free()
	while get_child_count()<capacity:
		var index := get_child_count()
		var cell := ItemBox.new()
		cell.rims = rims
		add_child(cell)
		if face:
			cell.add_theme_font_override("font",face)
		cell.focus_mode = FOCUS_NONE
		# A swipe starting directly over an item must reach the scroll container.
		cell.mouse_filter = MOUSE_FILTER_PASS
		cell.position = origin(index)
		cell.size = Vector2(80,80)
		cell.scale = Vector2.ONE*(CELL*factor/80.0)
		cell.display({"locked":true},{},false)
		created.append(cell)
	var columns := ceili(capacity/float(rows))
	custom_minimum_size = Vector2(maxi(0,columns*PITCH-20),maxi(0,mini(capacity,rows)*PITCH-20))*factor
	return created

func clear():
	for cell in get_children():
		cell.display({},{},false)

func display(capacity:int,slots:Dictionary,textures:Dictionary,animate:bool) -> Array:
	var start := get_child_count()
	var created := resize_slots(maxi(0,capacity))
	var changed:bool = sheet!=textures.get("bag_effects")
	if changed:
		sheet = textures.get("bag_effects")
		background = null
		if sheet:
			background = StyleBoxTexture.new()
			background.texture = sheet
			background.region_rect = Rect2(0,0,80,80)
	for i in get_child_count():
		var cell:ItemBox = get_child(i)
		if not rims and (changed or i>=start):
			for key in ["normal","disabled","hover","pressed"]:
				if background:
					cell.add_theme_stylebox_override(key,background)
				else:
					cell.remove_theme_stylebox_override(key)
		var item:Dictionary = slots.get(i,{})
		# Keep the displayed stack count separate from mutable protocol rows.
		# A reload empties the cells first and must not play a consumption effect.
		if changed or not animate or cell.locked or cell.entry!=item:
			cell.display(item.duplicate(),textures,animate)
	return created
