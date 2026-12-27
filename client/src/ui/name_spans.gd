extends RefCounted

# TMP_Text.cs names. Godot's yellow and orange differ.
const NAMED := {"red":Color(1,0,0),"green":Color(0,1,0),"blue":Color(0,0,1),"white":Color.WHITE,"black":Color.BLACK,
	"yellow":Color(1,0.92156863,0.015686275),"orange":Color8(255,128,0),"purple":Color8(160,32,240),
	"grey":Color8(128,128,128),"lightblue":Color8(173,216,230)}
static var tag := RegEx.create_from_string("<color=(#[a-fA-F0-9]{6}(?:[a-fA-F0-9]{2})?|[a-zA-Z]+)>|(</color>)|(?i:</?[bisu]>)")

# Runs of [text,color] for names drawn on the canvas. Server names may carry tags (#244).
# The canvas font has one weight, so <b> <i> <s> <u> are dropped without a style.
static func read(source:String,base:Color) -> Array:
	var result := []
	var stack := [base]
	var offset := 0
	for found in tag.search_all(source):
		if found.get_start()>offset:
			result.append([source.substr(offset,found.get_start()-offset),stack[-1]])
		offset = found.get_end()
		var value:String = found.get_string(1)
		if value:
			stack.append(Color(value) if value[0]=="#" else NAMED.get(value.to_lower(),stack[-1]))
		elif found.get_string(2) and stack.size()>1:
			stack.pop_back()
	if offset<source.length():
		result.append([source.substr(offset),stack[-1]])
	return result

# Tên để ghi vào ô chữ, bỏ thẻ màu. Bản ghi của server có thể thiếu tên (null).
static func plain(source) -> String:
	return "".join(read(source,Color.WHITE).map(func(part): return part[0])) if source else ""

# Draws one line centred on `at.x`, baseline at `at.y`.
static func draw(canvas:CanvasItem,font:Font,parts:Array,at:Vector2,pixels:int,rim_width:int,rim:Color):
	var widths := parts.map(func(part): return font.get_string_size(part[0],HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x)
	at.x -= widths.reduce(func(sum,width): return sum+width,0.0)/2
	for i in parts.size():
		canvas.draw_string_outline(font,at,parts[i][0],HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,rim_width,rim)
		canvas.draw_string(font,at,parts[i][0],HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,parts[i][1])
		at.x += widths[i]
