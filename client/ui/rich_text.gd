extends RichTextLabel

# Text is never parsed as BBCode. Only a link registered for this row can
# produce metadata, even when a later row reuses the same ID.
var links := RegEx.create_from_string('(?s)<link="([^"]+)">(.*?)</link>')
var tags := RegEx.create_from_string("<[a-zA-Z/].*?>")
var tint := RegEx.create_from_string('^<color=#([0-9a-fA-F]{6}(?:[0-9a-fA-F]{2})?)>')

func plain(raw:String) -> String:
	return tags.sub(raw,"",true)

func fragments(raw:String,registered:Dictionary) -> Array:
	var pieces := []
	var start := 0
	for link in links.search_all(raw):
		var key:String = link.get_string(1)
		if not registered.has(key) or registered[key]==null:
			continue
		var caption := plain(link.get_string(2))
		if caption.is_empty():
			continue
		if link.get_start()>start:
			pieces.append({"label":plain(raw.substr(start,link.get_start()-start))})
		var color := tint.search(link.get_string(2))
		var piece := {"label":caption,"meta":{"id":key,"label":caption,"payload":registered[key]}}
		if color:
			piece.color = Color(color.get_string(1))
		pieces.append(piece)
		start = link.get_end()
	if start<raw.length():
		pieces.append({"label":plain(raw.substr(start))})
	return pieces

# A single link may span several colors. Keep names and item captions literal,
# including brackets, and let the caller specify the only clickable payload.
func write_link(meta,parts:Array):
	push_meta(meta)
	for part in parts:
		if part[1] is Color:
			push_color(part[1])
		add_text(part[0])
		if part[1] is Color:
			pop()
	pop()

func write(raw:String,registered:Dictionary,colors:Dictionary={}):
	for part in fragments(raw,registered):
		if not part.has("meta"):
			add_text(part.label)
			continue
		var color = part.get("color",colors.get(part.meta.id))
		write_link(part.meta,[[part.label,color]])
