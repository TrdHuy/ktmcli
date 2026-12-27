extends RefCounted

# TextMesh Pro 3.0.6 tags used by server texts. <br> is a line break, </color=#...>
# still closes a color. Anything else, and brackets in game text, stays literal.
static var tags := RegEx.create_from_string(
	"(?i)<(?:(br)|(/?)([bisu])|color=(#[a-f0-9]{6}(?:[a-f0-9]{2})?|[a-z]+)|/color(?:=[^<>]*)?)>")

const SIZES := ["normal_font_size","bold_font_size","italics_font_size","bold_italics_font_size"]

# Cỡ chữ cho ô nhận chữ từ colors(). Phần đậm và nghiêng có cỡ riêng, chỉ đặt cỡ thường thì chúng về cỡ mặc định của Godot.
static func resize(node:RichTextLabel,points:int):
	for key in SIZES:
		node.add_theme_font_size_override(key,points)

static func colors(source:String) -> String:
	var text := source.replace("[","[lb]")
	var offset := 0
	var result := ""
	# Open tags as [name,opening]. BBCode must nest, TextMesh Pro styles may cross.
	var open := []
	for tag in tags.search_all(text):
		result += text.substr(offset,tag.get_start()-offset)
		offset = tag.get_end()
		var style := tag.get_string(3).to_lower()
		if tag.get_string(1):
			result += "\n"
		elif tag.get_string(4):
			open.append(["color","[color=%s]"%tag.get_string(4)])
			result += open[-1][1]
		elif style and tag.get_string(2).is_empty():
			open.append([style,"[%s]"%style])
			result += open[-1][1]
		else:
			result += close(open,style if style else "color")
	result += text.substr(offset)
	for i in range(open.size()-1,-1,-1):
		result += "[/%s]"%open[i][0]
	return result

# Ends the last open tag of this name and keeps the ones opened after it.
static func close(open:Array,tag:String) -> String:
	var found := open.size()-1
	while found>=0 and open[found][0]!=tag:
		found -= 1
	if found<0:
		return ""
	var result := ""
	for i in range(open.size()-1,found-1,-1):
		result += "[/%s]"%open[i][0]
	open.remove_at(found)
	for i in range(found,open.size()):
		result += open[i][1]
	return result
