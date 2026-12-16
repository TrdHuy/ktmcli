extends LineEdit

const EMPTY := "Hãy nhập tên cửa hàng!"

const LIMIT := 20
var letter := RegEx.new()
var lower := RegEx.new()
var upper := RegEx.new()

func _init():
	placeholder_text = "Nhập tên cửa hàng (tối đa 20 ký tự)..."
	max_length = LIMIT
	letter.compile(r"^\p{L}$")
	lower.compile(r"^\p{Ll}$")
	upper.compile(r"^\p{Lu}$")
	text_changed.connect(validate_input)

# The mobile keyboard validates the whole edited buffer in order.
func filtered(input:String) -> String:
	var result := ""
	for ch in input:
		if result.length()>=LIMIT:
			break
		if ch.unicode_at(0)>0xFFFF:
			continue
		var previous := " " if not result else result[-1]
		if letter.search(ch):
			if previous in [" ","-"] and lower.search(ch):
				ch = ch.to_upper()
			elif upper.search(ch) and previous not in [" ","-","'"] and not lower.search(previous):
				ch = ch.to_lower()
			result += ch
		elif ch=="'" and previous!=" " and not result.contains("'"):
			result += ch
		elif ch in [" ","-"] and previous not in [" ","-","'"]:
			result += ch
	return result

func validate_input(input:String):
	var valid := filtered(input)
	if input!=valid:
		var before := filtered(input.left(caret_column))
		text = valid
		caret_column = before.length()

static func normalize(value:String) -> String:
	return preload("res://ui/text_input.gd").normalize(value)

func submit() -> Dictionary:
	# Unity warns only before normalization. Whitespace alone leaves the form open.
	if text.is_empty():
		return {"op":"stall","action":6,"warning":EMPTY}
	var value := normalize(text)
	if value.is_empty():
		return {}
	return {"op":"stall","action":6,"text":value}
