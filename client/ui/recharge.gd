extends Control

const NAMES := {1:"Nạp lần đầu",27:"Nạp ngày",38:"Tích nạp",39:"Tích tiêu"}
var hints := {}
var buttons := {}
var totals := {}

func _ready():
	position = Vector2(15,80)
	size = Vector2(855,370)
	for activity in NAMES:
		var button := Button.new()
		button.position = Vector2(buttons.size()*218,0)
		button.size = Vector2(201,370)
		button.text = NAMES[activity]
		add_child(button)
		buttons[activity] = button
		var hint := preload("res://ui/activity_hint.gd").new()
		hint.position = Vector2(172,10)
		hint.hide()
		button.add_child(hint)
		hints[activity] = hint
		if activity in [38,39]:
			var total := Label.new()
			total.position = Vector2(0,232)
			total.size = Vector2(201,60)
			total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			total.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			total.mouse_filter = MOUSE_FILTER_IGNORE
			button.add_child(total)
			totals[activity] = total

static func money(value:int) -> String:
	var parts := PackedStringArray()
	if value>=100000000:
		parts.append("%d Ức"%int(value/100000000))
	if value%100000000>=10000:
		parts.append("%d Vạn"%int(value%100000000/10000))
	if value%10000>0:
		parts.append(str(value%10000))
	return " ".join(parts) if parts else "0"

func refresh(overview:Dictionary,sheet:Texture2D) -> bool:
	var active := false
	for activity in NAMES:
		var data:Dictionary = overview.get(activity,{})
		var hint = hints[activity]
		hint.apply(sheet)
		hint.visible = data.get("hint",false)
		active = active or hint.visible
		if totals.has(activity):
			totals[activity].text = money(data.get("amount",0))
	return active

func title(activity:int) -> String:
	if totals.has(activity):
		return "%s    •    %s"%[NAMES[activity],totals[activity].text]
	return NAMES[activity]

func entry(row:Dictionary) -> String:
	var state:String = ["Chưa đủ điều kiện","Có thể nhận","Đã nhận"][clampi(row.state,0,2)]
	var name_label:String = NAMES[1] if row.activity==1 else money(row.threshold)
	return "%s     •     %s"%[name_label,state]
