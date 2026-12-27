extends ScrollContainer

const Spans = preload("name_spans.gd")
var list := VBoxContainer.new()
var entries := {}
var item_count:int:
	get:
		return entries.size()

func _ready():
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(list)

# The server sends local wall time. Keep it local, including across midnight.
static func stamp(raw:String,today:Dictionary,locale:String) -> Array:
	var text := raw.strip_edges().replace("T"," ").replace(" "," ")
	var parts := text.split(" ",false)
	var fallback := ["",raw]
	if parts.is_empty():
		return fallback
	var has_date := parts[0].contains("-") or parts[0].contains("/")
	var date := ""
	var am_pm := parts[-1].to_upper()
	var meridiem := am_pm in ["AM","PM"]
	if has_date:
		var fields := parts[0].replace("/","-").split("-")
		if fields.size()!=3:
			return fallback
		for field in fields:
			if not field.is_valid_int():
				return fallback
		var year := fields[0].to_int()
		var month := fields[1].to_int()
		var day := fields[2].to_int()
		if fields[0].length()!=4:
			var first := year
			year = day
			var month_first := first<=12 and (month>12 or meridiem or locale.begins_with("en_US"))
			day = month if month_first else first
			month = first if month_first else month
		if month<1 or month>12 or day<1 or day>31:
			return fallback
		if year!=today.year or month!=today.month or day!=today.day:
			date = "%02d/%02d/%04d"%[day,month,year]
		parts.remove_at(0)
	if parts.is_empty():
		return [date,"00:00"]
	var clock := parts[0].split(":")
	if clock.size()<2 or not clock[0].is_valid_int() or not clock[1].is_valid_int():
		return fallback
	var hour := clock[0].to_int()
	var minute := clock[1].to_int()
	if meridiem:
		if hour<1 or hour>12:
			return fallback
		hour = hour%12+(12 if am_pm=="PM" else 0)
	if hour<0 or hour>23 or minute<0 or minute>59:
		return fallback
	return [date,"%02d:%02d"%[hour,minute]]

func label_at(card:Button,x:int,y:int,width:int,font:int) -> Label:
	var field := Label.new()
	field.position = Vector2(x,y)
	field.size = Vector2(width,26)
	field.clip_text = true
	field.add_theme_font_size_override("font_size",font)
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(field)
	return field

func make_entry(id:int) -> Dictionary:
	var card := Button.new()
	card.custom_minimum_size = Vector2(254,66)
	list.add_child(card)
	var mark := label_at(card,8,6,20,17)
	var title := label_at(card,30,6,222,17)
	var sender := label_at(card,9,34,95,14)
	var date := label_at(card,105,34,103,14)
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	date.add_theme_color_override("font_color",Color("70bcff"))
	var clock := label_at(card,210,34,45,14)
	clock.add_theme_color_override("font_color",Color("70fffd"))
	var entry := {"card":card,"mark":mark,"title":title,"sender":sender,"date":date,"clock":clock}
	entries[id] = entry
	return entry

func display(letters:Array,selected:int):
	var today := Time.get_date_dict_from_system()
	var locale := OS.get_locale()
	var seen := {}
	for row in letters:
		var id:int = row[1]
		seen[id] = true
		var entry:Dictionary = entries[id]
		var card:Button = entry.card
		list.move_child(card,seen.size()-1)
		entry.mark.text = "○" if row[8]==1 else "●"
		entry.mark.add_theme_color_override("font_color",Color("aaaeb3") if row[8]==1 else Color("ffda72"))
		entry.title.text = row[11]
		entry.sender.text = Spans.plain(row[3])
		var sent := stamp(row[4],today,locale)
		entry.date.text = "" if sent[0].is_empty() else sent[0]+" -"
		entry.clock.text = sent[1]
		entry.sender.size.x = 195 if sent[0].is_empty() else 95
		card.tooltip_text = "%s\n%s · %s"%[row[11],Spans.plain(row[3]),row[4]]
		for state in ["normal","disabled"]:
			if id==selected:
				card.add_theme_stylebox_override(state,card.get_theme_stylebox("pressed"))
			else:
				card.remove_theme_stylebox_override(state)
	for id in entries.keys():
		if not seen.has(id):
			var card:Button = entries[id].card
			list.remove_child(card)
			card.queue_free()
			entries.erase(id)
