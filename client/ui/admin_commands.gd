extends RefCounted

# Help rows of UIGMCommand.cs. The public build carries no command list. An
# operator writes it with scripts/gm_commands.py and copies it next to the
# legacy profile. Without the file the sheet opens with an empty list.
const PATH := "user://gm-commands.json"
const LIMIT := 65536

static func rows(path:=PATH) -> Array:
	var file := FileAccess.open(path,FileAccess.READ) if FileAccess.file_exists(path) else null
	if file==null or file.get_length()>LIMIT:
		return []
	var parser := JSON.new()
	if parser.parse(file.get_as_text())!=OK or not parser.data is Array:
		return []
	var result := []
	for row in parser.data:
		if not row is Array or row.size()!=2 or not row[0] is String or not row[1] is String or row[0].strip_edges().is_empty():
			return []
		result.append([markup(row[0]),markup(row[1])])
	return result

# TextMesh Pro color tags to BBCode. Other brackets stay literal.
static func markup(text:String) -> String:
	text = text.replace("[","[lb]")
	text = RegEx.create_from_string("<color=(#[0-9a-fA-F]{6}|[a-z]+)>").sub(text,"[color=$1]",true)
	return text.replace("</color>","[/color]")
