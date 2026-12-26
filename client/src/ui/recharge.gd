extends Control

const Card = preload("recharge_card.gd")
const NAMES := {1:"Nạp lần đầu",27:"Nạp ngày",38:"Tích nạp",39:"Tích tiêu"}
var hints := {}
var buttons := {}
var totals := {}

var window:Control                                       # khung dựng từ prefab, null thì trang giữ số đo của bảng cũ
const LIST := "/Event List"

# Bốn thẻ chuyển vào một hàng cuộn ngang như prefab.
func dress(frame:Control,tab:String):
	window = frame
	var strip := ScrollContainer.new()
	var shelf := Control.new()
	strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.scroll_deadzone = 8
	shelf.mouse_filter = MOUSE_FILTER_PASS
	add_child(strip)
	strip.add_child(shelf)
	window.arrange(tab,[["",self],[LIST,strip],[LIST+"/Viewport/Content",shelf]])
	var row := tab+LIST+"/Viewport/Content"
	for i in NAMES.size():
		var card = buttons.values()[i]
		card.reparent(shelf,false)
		card.mouse_filter = MOUSE_FILTER_PASS
		card.window = window
		card.spot = row+window.child(row,i)
		window.arrange(row,[[window.child(row,i),card]])
		window.arrange(card.spot,[["/UIActivityHint",hints.values()[i]]])
	refresh({},null)

func _ready():
	position = Vector2(15,80)
	size = Vector2(855,370)
	for activity in NAMES:
		var button := Card.new()
		add_child(button)
		buttons[activity] = button
		var hint := preload("activity_hint.gd").new()
		hint.hide()
		button.add_child(hint)
		hints[activity] = hint
		if activity in [38,39]:
			totals[activity] = button.total
	refresh({},null)

static func money(value:int) -> String:
	var parts := PackedStringArray()
	if value>=100000000:
		parts.append("%d Ức"%int(value/100000000))
	if value%100000000>=10000:
		parts.append("%d Vạn"%int(value%100000000/10000))
	if value%10000>0:
		parts.append(str(value%10000))
	return " ".join(parts) if parts else "0"

func refresh(overview:Dictionary,sheet:Texture2D,art:Texture2D=null) -> bool:
	var active := false
	for activity in NAMES:
		var data:Dictionary = overview.get(activity,{})
		var hint = hints[activity]
		var index := NAMES.keys().find(activity)
		var button = buttons[activity]
		var amount := money(data.get("amount",0)) if totals.has(activity) else ""
		button.display(art,index,NAMES[activity],amount)
		if not window:
			button.position.x = 116+index*160 if button.flat else index*218
		hint.position = Vector2(button.size.x-hint.size.x,0)
		# Each full refresh first deactivates all four indicators.
		hint.hide()
		hint.apply(sheet)
		hint.visible = data.get("hint",false)
		active = active or hint.visible
	return active

func title(activity:int) -> String:
	if totals.has(activity):
		return "%s    •    %s"%[NAMES[activity],totals[activity].text]
	return NAMES[activity]
