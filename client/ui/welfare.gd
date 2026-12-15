extends Control

var recharge := preload("res://ui/recharge.gd").new()
const Card = preload("res://ui/recharge_card.gd")
var bonus_back := Card.new()
var bonus_pages := {}
var bonus_title := Label.new()
var bonus_page := 0
var launch := Button.new()
var hints := {}
var panel := Panel.new()
var list := ItemList.new()
var claim := Button.new()
var buy := Button.new()
var milestones := preload("res://ui/milestones.gd").new()
var monthly := preload("res://ui/monthly.gd").new()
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
	for node in [recharge,bonus_back,bonus_title]:
		panel.add_child(node)
		node.hide()
	for activity in recharge.buttons:
		recharge.buttons[activity].pressed.connect(open_bonus.bind(activity))
		var page := preload("res://ui/recharge_rows.gd").new()
		panel.add_child(page)
		bonus_pages[activity] = page
	bonus_back.position = Vector2(15,80)
	bonus_back.size = Vector2(150,45)
	bonus_back.text = "Quay lại"
	bonus_back.pressed.connect(open_bonus.bind(0))
	bonus_title.position = Vector2(185,80)
	bonus_title.size = Vector2(680,45)
	panel.add_child(milestones)
	panel.add_child(monthly)
	panel.add_child(buy)
	buy.position = Vector2(686,405)
	buy.size = Vector2(170,55)
	buy.text = "Mua ngay"
	buy.hide()
	buy.pressed.connect(func():
		if kind==850 and buy.visible and not buy.disabled:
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
		if kind==850:
			if claim.visible and not claim.disabled:
				events.append({"op":"welfare","action":"claim","kind":850,"id":monthly.selected})
				monthly.pending = true
				claim.disabled = true
			return
		if list.is_anything_selected() and not claim.disabled:
			var row:Dictionary = rows[list.get_selected_items()[0]]
			events.append({"op":"welfare","action":"claim","kind":kind,"activity":row.get("activity",0),"id":row.id})
			if kind in [541,543]:
				held[row.id] = true
			claim.disabled = true)

func layout(view:Vector2):
	panel.position = (view-panel.size)/2

func choose(code:int):
	kind = code
	held.clear()
	milestones.clear()
	monthly.clear()
	claim.icon = null
	claim.flat = false
	claim.position = Vector2(680,362)
	claim.size = Vector2(185,62)
	slots.clear()
	set_process(false)
	bonus_page = 0
	recharge.visible = kind==637
	bonus_back.hide()
	for page in bonus_pages.values():
		page.hide()
		page.clear()
	claim.text = "Nhận thưởng"
	bonus_title.hide()
	for control in [list,claim,detail]:
		control.visible = kind in [541,543]
	list.size.x = 396 if kind in [541,543] else 855
	seconds = -1
	detail.size.y = 42 if kind==541 else 122
	detail.clip_text = kind in [541,543,634,553]
	buy.hide()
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

func open_bonus(activity:int):
	if kind!=637 or (activity!=0 and not bonus_pages.has(activity)):
		return
	bonus_page = activity
	recharge.visible = activity==0
	for code in bonus_pages:
		bonus_pages[code].visible = activity==code
	bonus_back.visible = activity!=0
	bonus_title.hide()
	if activity==0:
		return
	var total:String = recharge.totals[activity].text if recharge.totals.has(activity) else ""
	bonus_back.display(textures.get("recharge"),recharge.NAMES.keys().find(activity),"Quay lại",total,true)
	bonus_title.text = recharge.title(activity)
	bonus_title.visible = not bonus_back.flat

func claim_bonus(card:Dictionary):
	if kind==637 and bonus_page==card.activity and not card.claim.disabled:
		events.append({"op":"welfare","action":"claim","kind":637,"activity":card.activity,"id":card.id})

func update_bonuses(full:bool):
	for activity in bonus_pages:
		var group := rows.filter(func(row):return row.activity==activity)
		var page = bonus_pages[activity]
		if full:
			page.populate(activity,group,items,icons,textures)
			for card in page.cards:
				# Repeatable pages attach their callback only on an eligible full refresh.
				if card.can_bind:
					card.claim.pressed.connect(claim_bonus.bind(card))
		else:
			page.update_states(group)
	if full:
		open_bonus(bonus_page)

func claim_milestone(card:Dictionary):
	if kind not in [634,553] or card.state!=1 or card.claim.disabled:
		return
	events.append({"op":"welfare","kind":kind,"action":"claim","id":card.id})
	card.claim.disabled = true

func update_milestones(view:Dictionary):
	if not view.get("refresh",not milestones.has_data):
		var states := {}
		for row in rows:
			states[row.id] = row.state
		for card in milestones.cards:
			if states.has(card.id):
				milestones.update(card,states[card.id])
		return
	milestones.display(view,items,icons,textures)
	for card in milestones.cards:
		card.claim.pressed.connect(claim_milestone.bind(card))
	if kind==634 or view.get("open",true):
		update_hint(view)

func choose_day(index:int):
	if kind!=850:
		return
	monthly.select(index,textures)
	claim.visible = rows[index].state==1
	claim.disabled = not claim.visible or monthly.pending

func update_month(view:Dictionary):
	monthly.display(view,items,icons,textures)
	buy.show()
	buy.disabled = view.owned
	claim.position = Vector2(700,342)
	claim.size = Vector2(142,49)
	claim.hide()
	claim.disabled = true
	for spec in [[buy,"Mua ngay",Rect2(372,312,196,68)],[claim,"Nhận thưởng",Rect2(228,312,141,51)]]:
		var button:Button = spec[0]
		button.flat = monthly.sheet!=null
		button.text = "" if button.flat else spec[1]
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.icon = Card.region(monthly.sheet,spec[2]) if button.flat else null
	for index in monthly.cells.size():
		var cell:Dictionary = monthly.cells[index]
		cell.box.pressed.connect(choose_day.bind(index))
		if cell.row.id==monthly.selected:
			choose_day(index)

func select(index:int):
	var row:Dictionary = rows[index]
	var daily := kind in [541,543]
	claim.disabled = rolling or row.state!=1 or held.has(row.id)
	if daily:
		claim.disabled = rolling or not held.is_empty() or not rows.any(func(entry): return entry.state==1)
	var options:Array = slots.entries(row.goods,items,icons,textures)
	var labels := PackedStringArray()
	for item in options:
		labels.append(item.label)
	detail.text = "" if daily else ", ".join(labels)
	if kind in [541,543]:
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
			hint.hide()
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
	if kind in [634,553]:
		update_milestones(view)
		return
	if kind in [541,543]:
		held.clear()
	update_hint(view)
	set_process(kind==541 and not rows.is_empty())
	if kind==637:
		update_bonuses(view.has("overview"))
		return
	if kind==850:
		update_month(view)
		return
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
