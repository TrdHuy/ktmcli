extends GridContainer

const Box = preload("money_box.gd")
var currencies := []

func _init(font_size:=23,order:=[2,3,1,0]):
	columns = 2
	mouse_filter = MOUSE_FILTER_IGNORE
	currencies = order
	add_theme_constant_override("h_separation",8)
	add_theme_constant_override("v_separation",2)
	for kind in currencies:
		var box := Box.new(font_size)
		box.size_flags_vertical = SIZE_EXPAND_FILL
		box.value.add_theme_constant_override("outline_size",3)
		box.value.add_theme_color_override("font_outline_color",Color.BLACK)
		add_child(box)

func wallet(labels:Array,textures:Dictionary):
	for i in currencies.size():
		get_child(i).update_amount(currencies[i],labels,textures)
	share()

func _notification(what:int):
	if what==NOTIFICATION_RESIZED:
		share()

func share():
	var boxes := get_children()
	var width := (size.x-get_theme_constant("h_separation"))/columns
	var points:int = boxes.reduce(func(least,box): return mini(least,box.points(width)),100)
	for box in boxes:
		box.shared = points
		box.shrink()
