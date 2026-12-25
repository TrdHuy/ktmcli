extends RefCounted

# Player text must never lose its ending. A label keeps the reference size
# while the text fits its box, and shrinks for a longer one.
static func points(font:Font,text:String,area:Vector2,largest:int,smallest:=10,wrap:=true) -> int:
	for size in range(largest,smallest,-1):
		var extent := font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,area.x if wrap else -1.0,size)
		if extent.x<=area.x and extent.y<=area.y:
			return size
	return smallest

static func fit(label:Label,text:String,largest:int,smallest:=10):
	# A label grows with its text. Later texts must fit the box it started with.
	if not label.has_meta("fit_box"):
		label.set_meta("fit_box",label.size)
	var box:Vector2 = label.get_meta("fit_box")
	var font := label.get_theme_font("font")
	var wrap := box.y>=2*font.get_height(smallest)
	label.text = text
	label.clip_text = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD if wrap else TextServer.AUTOWRAP_OFF
	label.add_theme_constant_override("line_spacing",0)
	label.add_theme_font_size_override("font_size",points(font,text.to_upper() if label.uppercase else text,box,largest,smallest,wrap))
	label.size = box
