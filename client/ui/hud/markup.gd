extends RefCounted

# Only translate color spans. Brackets in game text are literal, never BBCode.
static func colors(source:String) -> String:
	var text := source.replace("[","[lb]")
	var tags := RegEx.create_from_string("<color=(#[a-fA-F0-9]{6}(?:[a-fA-F0-9]{2})?|[a-zA-Z]+)>|</color>")
	var offset := 0
	var result := ""
	var depth := 0
	for tag in tags.search_all(text):
		result += text.substr(offset,tag.get_start()-offset)
		if tag.get_string()== "</color>":
			if depth>0:
				result += "[/color]"
				depth -= 1
		else:
			result += "[color="+tag.get_string(1)+"]"
			depth += 1
		offset = tag.get_end()
	return result+text.substr(offset)+"[/color]".repeat(depth)
