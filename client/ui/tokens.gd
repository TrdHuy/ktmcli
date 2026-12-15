extends Control

var launch := Button.new()
var panel := Panel.new()
var tabs := OptionButton.new()
var offers := ItemList.new()
var counter := Label.new()
var prev := Button.new()
var next := Button.new()
var events := []
var catalog := {}
var section := 1
var page := 0
var order := Panel.new()
var count := SpinBox.new()
var coupon := OptionButton.new()
var total := Label.new()
var purchase := Button.new()
var item := {}
var store := 0

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.text = "Kỳ trân các"
	launch.position = Vector2(670,230)
	launch.size = Vector2(126,45)
	launch.pressed.connect(func():events.append({"op":"shop","action":"catalog"}))
	add_child(panel)
	panel.hide()
	panel.size = Vector2(900,480)
	for entry in [[1,"Đồng",15],[2,"Đồng khóa",160],[3,"Gói nạp",305],[0,"Đóng",750]]:
		var button := Button.new()
		panel.add_child(button)
		button.text = entry[1]
		button.position = Vector2(entry[2],12)
		button.size = Vector2(135,48)
		button.pressed.connect(change.bind(entry[0]))
	for node in [tabs,offers,counter,prev,next]:
		panel.add_child(node)
	tabs.position = Vector2(460,12)
	tabs.size = Vector2(262,48)
	tabs.item_selected.connect(func(_index):display(0))
	offers.position = Vector2(15,75)
	offers.size = Vector2(870,320)
	prev.position = Vector2(245,406)
	next.position = Vector2(520,406)
	counter.position = Vector2(425,420)
	prev.size = Vector2(130,48)
	next.size = prev.size
	prev.text = "Trang trước"
	next.text = "Trang sau"
	prev.pressed.connect(func():display(page-1))
	next.pressed.connect(func():display(page+1))
	offers.item_selected.connect(select)
	panel.add_child(order)
	order.position = Vector2(170,92)
	order.size = Vector2(560,280)
	order.hide()
	var cancel := Button.new()
	for node in [count,coupon,total,purchase,cancel]:
		order.add_child(node)
	count.position = Vector2(30,32)
	count.size = Vector2(150,48)
	count.min_value = 1
	count.value_changed.connect(func(_value):refresh())
	coupon.position = Vector2(196,32)
	coupon.size = Vector2(330,48)
	coupon.item_selected.connect(func(_index):refresh())
	total.position = Vector2(30,110)
	purchase.position = Vector2(280,192)
	purchase.size = Vector2(230,60)
	purchase.text = "Đồng ý"
	purchase.pressed.connect(confirm)
	cancel.position = Vector2(30,192)
	cancel.size = purchase.size
	cancel.text = "Hủy"
	cancel.pressed.connect(order.hide)

func open(data:Dictionary):
	catalog = data
	panel.show()
	change(1)

func change(value:int):
	order.hide()
	if not value:
		panel.hide()
		return
	section = value
	tabs.clear()
	tabs.visible = section!=3
	if tabs.visible:
		for tab in catalog[section]:
			tabs.add_item(tab.name)
	display(0)

func display(index:int):
	order.hide()
	offers.clear()
	var rows:Array = catalog[3] if section==3 else ([] if tabs.selected<0 else catalog[section][tabs.selected].offers)
	var per_page := 9 if section!=3 else maxi(rows.size(),1)
	var pages := ceili(float(rows.size())/per_page)
	page = clampi(index,0,maxi(0,pages-1))
	prev.disabled = page==0
	next.disabled = page+1>=pages
	counter.text = "%d / %d"%[page+1 if pages else 0,pages]
	for row in rows.slice(page*per_page,(page+1)*per_page):
		var unit:String = ["","đồng","đồng khóa","đ"][section]
		var prefix := "★ " if row.get("recommended",false) else ""
		var text := "%s%s    •    %d %s"%[prefix,row.name,row.price,unit]
		if row.get("guild_cost",0)>0:
			text = "%s · %d bang cống"%[row.name,row.guild_cost]
		offers.add_item(preload("res://ui/sale_limit.gd").label(text,row,0,true))

func select(index:int):
	if section==3:
		events.append({"op":"shop","action":"pack","id":catalog[3][index].id})
		offers.deselect_all()
		return
	if tabs.selected<0:
		return
	var tab:Dictionary = catalog[section][tabs.selected]
	item = tab.offers[page*9+index]
	store = tab.id
	coupon.clear()
	coupon.add_item("Không dùng phiếu")
	for entry in catalog.coupons:
		coupon.add_item(entry.name)
	count.max_value = maxi(1,item.maximum)
	count.value = 1
	order.show()
	refresh()

func coupon_id() -> int:
	return -1 if coupon.selected<=0 else catalog.coupons[coupon.selected-1].id

func refresh():
	if not item:
		return
	var amount:int = count.value
	var price:int = item.prices[coupon_id()]
	total.text = "%s × %d    •    %d %s"%[item.name,amount,amount*price,"đồng" if section==1 else "đồng khóa"]
	purchase.disabled = not item.exists or amount>item.maximum

func confirm():
	if purchase.disabled or not order.visible:
		return
	events.append({"op":"shop","action":"purchase","group":section,"store":store,"id":item.id,"count":int(count.value),"coupon":coupon_id()})
	order.hide()
