extends TextEdit

const LIMIT := 200

func _init():
	wrap_mode = LINE_WRAPPING_BOUNDARY
	text_changed.connect(enforce_limit)

static func limited(value:String) -> String:
	var units := 0
	for i in value.length():
		units += 2 if value.unicode_at(i)>0xffff else 1
		if units>LIMIT:
			return value.left(i)
	return value

func enforce_limit():
	var clipped := limited(text)
	if text!=clipped:
		text = clipped
		set_caret_line(get_line_count()-1)
		set_caret_column(get_line(get_caret_line()).length())

func normalized() -> String:
	var result := limited(text).strip_edges().replace("\t"," ")
	while result.contains("  "):
		result = result.replace("  "," ")
	return result

func _gui_input(event:InputEvent):
	if event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
		accept_event()
		release_focus()
