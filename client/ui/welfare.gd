extends Control

var recharge := preload("res://ui/recharge.gd").new()
const Card = preload("res://ui/recharge_card.gd")
var bonus_back := Card.new()
var bonus_banner := TextureRect.new()
var claim_art := TextureRect.new()
var bonus_title := Label.new()
var bonus_page := 0
var launch := Button.new()
var hints := {}
var panel := Panel.new()
var list := ItemList.new()
var claim := Button.new()
var buy := Button.new()
var summary := ""
var detail := Label.new()
var events := []
var kind := 0
var rolling := false
var rows := []
var items := {}
var icons := {}
var textures := {}
var slots = preload("res://ui/welfare_slots.gd").new()
var held := {}
var step := 0
var record := 0
var received_ms := 0
var seconds := -1
var roll_id := -1
var prize := ""

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.position = Vector2(410,180)
	launch.size = Vector2(126,45)
	launch.text = "Phúc lợi"
	launch.pressed.connect(func():
		panel.show()
		choose(634))
	add_child(panel)
	panel.hide()
	panel.add_child(slots)
	set_process(false)
	panel.size = Vector2(900,480)
	for entry in [[634,"Tăng cấp",15],[553,"Tích lũy",156],[541,"Online",297],[543,"7 ngày",438],[637,"Thưởng nạp",579],[850,"Thẻ tháng",712],[0,"Đóng",806]]:
		var tab := Button.new()
		panel.add_child(tab)
		tab.position = Vector2(entry[2],12)
		tab.size = Vector2(128 if entry[2]<712 else 90,48)
		tab.text = entry[1]
		tab.pressed.connect(choose.bind(entry[0]))
		if entry[0]:
			var hint := preload("res://ui/activity_hint.gd").new()
			hint.hide()
			tab.add_child(hint)
			hint.position = Vector2(tab.size.x-15,-6)
			hints[entry[0]] = hint
	for node in [recharge,bonus_back,bonus_title,bonus_banner]:
		panel.add_child(node)
		node.hide()
	for activity in recharge.buttons:
		recharge.buttons[activity].pressed.connect(open_bonus.bind(activity))
	bonus_banner.position = Vector2(185,80)
	bonus_banner.size = Vector2(680,151)
	bonus_banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bonus_banner.mouse_filter = MOUSE_FILTER_IGNORE
	claim.add_child(claim_art)
	claim_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	claim_art.mouse_filter = MOUSE_FILTER_IGNORE
	claim_art.hide()
	bonus_back.position = Vector2(15,80)
	bonus_back.size = Vector2(150,45)
	bonus_back.text = "Quay lại"
	bonus_back.pressed.connect(open_bonus.bind(0))
	bonus_title.position = Vector2(185,80)
	bonus_title.size = Vector2(680,45)
	panel.add_child(buy)
	buy.position = Vector2(680,315)
	buy.size = Vector2(185,43)
	buy.text = "Mua ngay"
	buy.hide()
	buy.pressed.connect(func():
		if kind==850 and buy.visible:
			events.append({"op":"welfare","action":"buy","kind":850}))
	for node in [list,claim,detail]:
		panel.add_child(node)
	list.position = Vector2(15,80)
	list.size = Vector2(855,236)
	list.item_selected.connect(select)
	detail.position = Vector2(22,334)
	detail.size = Vector2(640,122)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	claim.position = Vector2(680,362)
	claim.size = Vector2(185,62)
	claim.text = "Nhận thưởng"
	claim.pressed.connect(func():
		if list.is_anything_selected() and not claim.disabled:
			var row:Dictionary = row_at(list.get_selected_items()[0])
			events.append({"op":"welfare","action":"claim","kind":kind,"activity":row.get("activity",0),"id":row.id})
			if kind in [634,553,541,543]:
				held[row.id] = true
			if kind!=637:
				claim.disabled = true)

func layout(view:Vector2):
	panel.position = (view-panel.size)/2

func choose(code:int):
	kind = code
	held.clear()
	slots.clear()
	set_process(false)
	bonus_page = 0
	recharge.visible = kind==637
	bonus_back.hide()
	bonus_banner.hide()
	claim_art.hide()
	claim.tooltip_text = ""
	claim.flat = false
	claim.text = "Nhận thưởng"
	detail.position.x = 22
	detail.size.x = 640
	list.position.x = 15
	bonus_title.hide()
	for control in [list,claim,detail]:
		control.visible = kind!=637
	list.position.y = 132 if kind==637 else 80
	list.size.y = 184 if kind==637 else 236
	list.size.x = 396 if kind in [634,553,541,543] else 855
	seconds = -1
	detail.size.y = 42 if kind==541 else 122
	detail.clip_text = kind in [541,543,634,553]
	buy.hide()
	summary = ""
	rolling = false
	if not code:
		recharge.refresh({},null)
		for hint in hints.values():
			hint.hide()
		panel.hide()
	list.clear()
	rows = []
	detail.text = ""
	claim.disabled = true
	events.append({"op":"welfare","action":"open" if kind else "close","kind":kind})

func status(row:Dictionary) -> int:
	if row.state!=2:
		if kind==541:
			return int(seconds>=row.threshold)
		if kind==543:
			return int(row.id==step+1)
	return row.state

func show_progress(row:Dictionary):
	slots.progress.visible = kind==541
	slots.online.visible = kind==541
	if kind==541:
		slots.online.text = "Bạn đã Online tổng cộng %s."%slots.duration(seconds)
		slots.progress.set_progress(slots.percent(seconds,row.threshold))

func open_bonus(activity:int,selected:=0):
	if kind!=637 or (activity!=0 and not recharge.buttons.has(activity)):
		return
	bonus_banner.hide()
	claim_art.hide()
	claim.tooltip_text = ""
	claim.flat = false
	bonus_page = activity
	recharge.visible = activity==0
	for control in [bonus_back,bonus_title,list,claim,detail]:
		control.visible = activity!=0
	list.clear()
	detail.text = ""
	claim.disabled = true
	claim.text = "Nhận thưởng"
	if activity==0:
		return
	var sheet:Texture2D = textures.get("recharge")
	var total:String = recharge.totals[activity].text if recharge.totals.has(activity) else ""
	bonus_back.display(sheet,recharge.NAMES.keys().find(activity),"Quay lại",total,true)
	bonus_title.text = recharge.title(activity)
	bonus_title.visible = not bonus_back.flat
	bonus_banner.visible = bonus_back.flat and activity==1
	if bonus_banner.visible:
		bonus_banner.texture = Card.region(sheet,Rect2(0,664,689,153))
	list.position = Vector2(185,240 if bonus_banner.visible else 80) if bonus_back.flat else Vector2(15,132)
	list.size = Vector2(870-list.position.x,316-list.position.y)
	detail.position.x = 185 if bonus_back.flat else 22
	detail.size.x = 662-detail.position.x
	for row in rows:
		if row.activity==activity:
			var index := list.add_item(recharge.entry(row))
			list.set_item_metadata(index,row)
	if list.item_count:
		selected = clampi(selected,0,list.item_count-1)
		list.select(selected)
		select(selected)

func row_at(index:int) -> Dictionary:
	return list.get_item_metadata(index) if kind==637 else rows[index]

func select(index:int):
	var row := row_at(index)
	if kind==637:
		claim.text = "Đã nhận" if row.state==2 else "Nhận thưởng"
		if bonus_back.flat:
			var taken:bool = row.state==2
			claim.flat = true
			claim.tooltip_text = claim.text
			claim.text = ""
			claim_art.show()
			claim_art.texture = Card.region(textures.recharge,Rect2(900,664,120,98) if taken else Rect2(692,784,196,60))
			claim_art.size = Vector2(93,76) if taken else Vector2(185,57)
			claim_art.position = (claim.size-claim_art.size)/2
			claim_art.self_modulate = Color.WHITE if row.state!=0 else Color(0.55,0.55,0.55)
	var daily := kind in [541,543]
	claim.disabled = rolling or row.state!=1 or held.has(row.id)
	if daily:
		claim.disabled = rolling or not held.is_empty() or not rows.any(func(entry): return entry.state==1)
	var options:Array = slots.entries(row.goods,items,icons,textures)
	var labels := PackedStringArray()
	for item in options:
		labels.append(item.label)
	detail.text = "" if daily else summary+", ".join(labels)
	if kind in [634,553,541,543]:
		slots.display(options,status(row),daily,prize if rolling and row.id==roll_id else "")
		show_progress(row)

func entry_title(row:Dictionary) -> String:
	var state:int = status(row)
	var label:String = ["Chưa đủ điều kiện","Có thể nhận","Đã nhận"][clampi(state,0,2)]
	if state==1 and row.state!=1:
		label = "Đủ thời gian" if kind==541 else "Mốc kế tiếp"
	if kind==541:
		return "%s   •   %d%%   •   %s"%[slots.duration(row.threshold),slots.percent(seconds,row.threshold),label]
	return "%s %d     •     %s"%["Cấp" if kind==634 else "Ngày",row.threshold,label]

func advance(now:int):
	var current := record+maxi(0,int((now-received_ms)/1000.0))
	if current==seconds:
		return
	var previous := seconds
	seconds = current
	for i in rows.size():
		var row:Dictionary = rows[i]
		list.set_item_text(i,entry_title(row))
		list.set_item_custom_fg_color(i,slots.COLORS[status(row)])
		if list.is_selected(i):
			show_progress(row)
			if not rolling and previous<row.threshold and current>=row.threshold:
				select(i)

func _process(_dt:float):
	if not panel.is_visible_in_tree():
		return
	if kind==541:
		advance(Time.get_ticks_msec())

func update_hint(view:Dictionary):
	var hint = hints[kind]
	hint.apply(textures.get("top_functions"))
	match kind:
		541:
			# Eligibility uses server time. Only the countdown advances locally.
			hint.visible = rows.any(func(row):return row.id>step and record>row.threshold)
		543:
			hint.visible = record>step+1
		637:
			if view.has("overview"):
				hint.visible = recharge.refresh(view.overview,textures.get("top_functions"),textures.get("recharge"))
		850:
			hint.show()
		_:
			hint.visible = view.get("hint",rows.any(func(row):return row.state==1))

func receive(view:Dictionary,definitions:Dictionary,images:Dictionary={},atlas:Dictionary={}):
	if kind!=view.kind:
		return
	items = definitions
	icons = images
	textures = atlas
	var selected := list.get_selected_items()[0] if list.is_anything_selected() else 0
	rolling = view.get("rolling",false)
	claim.text = "Đang quay…" if rolling else "Nhận thưởng"
	rows = view.rows
	record = view.get("record",0)
	seconds = record
	received_ms = view.get("received_ms",0)
	step = view.get("step",0)
	roll_id = view.get("roll_id",-1)
	prize = view.get("prize","")
	if kind in [541,543]:
		held.clear()
	update_hint(view)
	set_process(kind==541 and not rows.is_empty())
	if kind==637:
		open_bonus(bonus_page,selected)
		return
	if kind==850:
		buy.visible = not view.owned
		summary = "%s • Còn %d ngày • %d đồng khóa\n"%[view.slogan if view.slogan else "",view.remaining,view.credit]
	list.clear()
	if not rows:
		slots.clear()
		detail.text = ""
		claim.disabled = true
	for row in rows:
		var index := list.add_item(entry_title(row))
		if kind in [541,543,634,553]:
			list.set_item_custom_fg_color(index,slots.COLORS[status(row)])
		if rolling and row.id==roll_id:
			selected = index
	if rows:
		selected = mini(selected,rows.size()-1)
		list.select(selected)
		select(selected)
