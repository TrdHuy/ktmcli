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

var coins := {}                                              # hình tiền của bộ Thủy Mặc, xem kit.gd

func dress(kit):
	coins = kit.coins()
	for i in currencies.size():
		var box:Box = get_child(i)
		box.largest = roundi(box.largest*1.2)
		kit.write(box.value,kit.TEXT,box.largest)
		box.value.add_theme_constant_override("outline_size",0)
		if currencies[i] in [0,3]:                           # bạc khóa, đồng khóa
			var unit := box.picture.custom_minimum_size.x/30
			box.picture.add_child(kit.picture("chung/khoa",Rect2(14*unit,11*unit,18*unit,20*unit)))

func wallet(labels:Array,textures:Dictionary):
	for i in currencies.size():
		get_child(i).update_amount(currencies[i],labels,textures.merged(coins,true))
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
