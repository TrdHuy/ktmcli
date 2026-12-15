extends Panel

const Sale = preload("res://ui/sale_limit.gd")
var sale_start := 0
var next_tick := 0
var events := []
var rows := ItemList.new()
var heading := Label.new()
var detail := Label.new()
var inspect := Button.new()
var buy := Button.new()
var more := Button.new()
var less := Button.new()
var offers := []
var inventory := []
var returns := []
var section := 0
var unit := ""
var selected := -1
var count := 1

func _ready():
	hide()
	set_process(false)
	hidden.connect(func():set_process(false))
	size = Vector2(800,480)
	var close := Button.new()
	for cell in [[heading,24,16,560,46],[close,640,12,135,50],[rows,20,72,350,380],
			[detail,400,100,370,120],[less,400,242,80,54],[more,510,242,80,54],[inspect,620,242,144,54],[buy,400,335,245,64]]:
		add_child(cell[0])
		cell[0].position = Vector2(cell[1],cell[2])
		cell[0].size = Vector2(cell[3],cell[4])
	heading.size.x = 215
	for i in 3:
		var tab := Button.new()
		tab.position = Vector2(245+i*127,12)
		tab.size = Vector2(120,50)
		tab.text = ["Mua","Bán","Mua lại"][i]
		tab.pressed.connect(switch_to.bind(i))
		add_child(tab)
	heading.clip_text = true
	detail.clip_text = true
	close.text = "Đóng"
	close.pressed.connect(hide)
	rows.item_selected.connect(select)
	less.text = "−"
	more.text = "+"
	buy.text = "Xác nhận mua"
	less.pressed.connect(change.bind(-1))
	more.pressed.connect(change.bind(1))
	buy.pressed.connect(confirm)
	inspect.text = "Chi tiết"
	inspect.pressed.connect(show_details)

func show_details():
	var stock:Array = [offers,inventory,returns][section]
	if selected>=0 and selected<stock.size():
		var item:Dictionary = stock[selected]
		events.append({"op":"inspect_item","row":item.source,"shop":item.get("shop",{})})

func display(state:Dictionary):
	if state.open:
		section = 0
		show()
	heading.text = state.name
	rows.clear()
	offers = state.offers
	sale_start = Time.get_ticks_msec()
	var units := ["bạc khóa","bạc","đồng","đồng khóa"]
	unit = units[state.currency] if state.currency in [0,1,2,3] else "điểm"
	returns = state.returns
	switch_to(section)

func set_inventory(data:Array):
	inventory = data
	if section==1:
		switch_to(1)

func switch_to(index:int):
	section = index
	rows.clear()
	set_process(false)
	less.visible = section==0
	more.visible = section==0
	buy.text = ["Xác nhận mua","Bán","Mua lại"][section]
	if section==0:
		for row in offers:
			rows.add_item(price_label(row))
			if row.get("duration_ms",0)>0:
				set_process(true)
		next_tick = 0
	else:
		for row in (inventory if section==1 else returns):
			rows.add_item("%s × %d"%[row.name,row.amount])
	select(-1)

func price_label(row:Dictionary,elapsed:int=0) -> String:
	var price:String = "%d bang cống"%row.guild_cost if row.get("guild_cost",0)>0 else "%d %s"%[row.price,unit]
	return Sale.label(row.name+" · "+price,row,elapsed)

func _process(_dt:float):
	var elapsed := Time.get_ticks_msec()-sale_start
	if elapsed<next_tick:
		return
	var seconds := floori(elapsed/1000.0)
	next_tick = (seconds+1)*1000
	var live := false
	for i in offers.size():
		var row:Dictionary = offers[i]
		if row.get("duration_ms",0)>0:
			rows.set_item_text(i,price_label(row,seconds))
			if elapsed<row.duration_ms:
				live = true
	set_process(live)

func select(index:int):
	selected = index
	count = 1
	refresh()

func change(step:int):
	if selected>=0 and count+step>=1 and count+step<=offers[selected].maximum:
		count += step
		refresh()

func refresh():
	inspect.disabled = selected<0
	if section!=0:
		var stock:Array = inventory if section==1 else returns
		var item:Dictionary = stock[selected] if selected>=0 else {}
		buy.disabled = not item or not item.allowed
		detail.text = "Chọn vật phẩm"
		if item:
			detail.text = "%s × %d"%[item.name,item.amount]
			if section==2:
				detail.text += "\n%d %s"%[item.price,"bạc khóa" if item.locked else "bạc"]
		return
	buy.disabled = selected<0 or not offers[selected].exists
	less.disabled = selected<0 or count<=1
	more.disabled = selected<0 or count>=offers[selected].maximum
	if selected<0:
		detail.text = "Chọn vật phẩm"
		return
	var offer:Dictionary = offers[selected]
	detail.text = "%s\nSố lượng %d\nTổng giá %d"%[offer.name,count,count*offer.price]

func confirm():
	if selected<0 or buy.disabled:
		return
	if section==0:
		events.append({"op":"shop","action":"buy","id":offers[selected].id,"count":count})
	else:
		var item:Dictionary = inventory[selected] if section==1 else returns[selected]
		events.append({"op":"shop","action":"sell" if section==1 else "recover","id":item.id})
	rows.deselect_all()
	select(-1)
