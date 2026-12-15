extends Control

var launch := Button.new()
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
	panel.size = Vector2(900,480)
	for entry in [[634,"Tăng cấp",15],[553,"Tích lũy",156],[541,"Online",297],[543,"7 ngày",438],[637,"Thưởng nạp",579],[850,"Thẻ tháng",712],[0,"Đóng",806]]:
		var tab := Button.new()
		panel.add_child(tab)
		tab.position = Vector2(entry[2],12)
		tab.size = Vector2(128 if entry[2]<712 else 90,48)
		tab.text = entry[1]
		tab.pressed.connect(choose.bind(entry[0]))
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
			events.append({"op":"welfare","action":"claim","kind":kind,"activity":rows[list.get_selected_items()[0]].get("activity",0),"id":rows[list.get_selected_items()[0]].id})
			if kind==850:
				claim.disabled = true)

func layout(view:Vector2):
	panel.position = (view-panel.size)/2

func choose(code:int):
	kind = code
	buy.hide()
	summary = ""
	rolling = false
	if not code:
		panel.hide()
	list.clear()
	rows = []
	detail.text = ""
	claim.disabled = true
	events.append({"op":"welfare","action":"open" if kind else "close","kind":kind})

func select(index:int):
	var row:Dictionary = rows[index]
	claim.disabled = rolling or row.state!=1
	if kind in [541,543] and not rolling:
		claim.disabled = not rows.any(func(entry): return entry.state==1)
	var labels := PackedStringArray()
	for item in row.goods.split("|"):
		var parts = item.split(",")
		if parts.size()<2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			continue
		var record:Dictionary = items.get(str(parts[0].to_int()),{})
		if record:
			labels.append("%s ×%d"%[record.Name,parts[1].to_int()])
	detail.text = summary+", ".join(labels)

func receive(view:Dictionary,definitions:Dictionary):
	if kind!=view.kind:
		return
	items = definitions
	var selected := list.get_selected_items()[0] if list.is_anything_selected() else 0
	rolling = view.get("rolling",false)
	claim.text = "Đang quay…" if rolling else "Nhận thưởng"
	rows = view.rows
	if kind==850:
		buy.visible = not view.owned
		summary = "%s • Còn %d ngày • %d đồng khóa\n"%[view.slogan if view.slogan else "",view.remaining,view.credit]
	list.clear()
	for row in rows:
		var status:String = ["Chưa đủ điều kiện","Có thể nhận","Đã nhận"][clampi(row.state,0,2)]
		if kind==637:
			var name_label:String = {1:"Nạp lần đầu",27:"Nạp ngày",38:"Tích nạp",39:"Tích tiêu"}[row.activity]
			var progress:String = "" if row.activity==1 else " %d/%d"%[row.amount,row.threshold]
			list.add_item("%s%s     •     %s"%[name_label,progress,status])
			continue
		list.add_item("%s %d     •     %s"%["Cấp" if kind==634 else ("Giây" if kind==541 else "Ngày"),row.threshold,status])
	if rows:
		selected = mini(selected,rows.size()-1)
		list.select(selected)
		select(selected)
