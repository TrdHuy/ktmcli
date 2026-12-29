extends RichTextLabel

# Text is never parsed as BBCode. Only a link registered for this row can
# produce metadata, even when a later row reuses the same ID.
var links := RegEx.create_from_string('(?s)<link="([^"]+)">(.*?)</link>')
var tags := RegEx.create_from_string("<[a-zA-Z/].*?>")
var tint := RegEx.create_from_string('^<color=#([0-9a-fA-F]{6}(?:[0-9a-fA-F]{2})?)>')

# Biểu tượng chat (KiemTheMobile#307): thẻ <sprite=N> vẽ hình thứ N. Để trống thì thẻ bị xóa như mọi thẻ khác.
var icons := []
var faces = null                                             # kit.gd: thay từng hình trong icons bằng biểu cảm của bộ Thủy Mặc, thiếu thì giữ
var kit = null                                               # kit.gd khi chữ nằm trên giấy: màu đậm lại cho đọc được, vẫn giữ sắc
var icon_tag := RegEx.create_from_string("^<sprite=([0-9]{1,3})>$")

func plain(raw:String) -> String:
	return tags.sub(raw,"",true)

# TextMesh Pro names used by the client texts and the server messages.
const NAMED := {"red":Color("ff0000"),"yellow":Color("ffeb04"),"green":Color("00ff00"),"orange":Color("ff8000"),
	"white":Color("ffffff"),"black":Color("000000"),"blue":Color("0000ff"),"purple":Color("a020f0")}
var paint_tag := RegEx.create_from_string('^<color="?(#[0-9a-fA-F]{8}|#[0-9a-fA-F]{6}|[a-z]+)"?>$')

func dye(color:Color):
	push_color(kit.shade(color) if kit else color)

# Literal text split by nested color tags: [text, Color or null].
func spans(raw:String) -> Array:
	var rows := []
	var stack := [null]
	var start := 0
	for tag in tags.search_all(raw):
		if tag.get_start()>start:
			rows.append([raw.substr(start,tag.get_start()-start),stack.back()])
		start = tag.get_end()
		var word:String = tag.get_string()
		if word=="</color>":
			if stack.size()>1:
				stack.pop_back()
		elif word.begins_with("<color="):
			var found := paint_tag.search(word)
			var code := found.get_string(1) if found else ""
			stack.append(Color(code) if code.begins_with("#") else NAMED.get(code,stack.back()))
		else:
			var icon := icon_tag.search(word)
			var index := icon.get_string(1).to_int() if icon else icons.size()
			if index<icons.size():
				rows.append([faces.sticker(index,icons[index]) if faces else icons[index],null])
	if start<raw.length():
		rows.append([raw.substr(start),stack.back()])
	return rows

func paint(raw:String):
	for part in spans(raw):
		if part[0] is Texture2D:
			# TextMesh Pro cho hình cao bằng phần chữ trên đường gốc.
			add_image(part[0],0,roundi(get_theme_font("normal_font").get_ascent(get_theme_font_size("normal_font_size"))))
			continue
		if part[1] is Color:
			dye(part[1])
		add_text(part[0])
		if part[1] is Color:
			pop()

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
			var before := raw.substr(start,link.get_start()-start)
			pieces.append({"label":plain(before),"raw":before})
		var color := tint.search(link.get_string(2))
		var piece := {"label":caption,"meta":{"id":key,"label":caption,"payload":registered[key]}}
		if color:
			piece.color = Color(color.get_string(1))
		pieces.append(piece)
		start = link.get_end()
	if start<raw.length():
		pieces.append({"label":plain(raw.substr(start)),"raw":raw.substr(start)})
	return pieces

# A single link may span several colors. Keep names and item captions literal,
# including brackets, and let the caller specify the only clickable payload.
func write_link(meta,parts:Array):
	push_meta(meta)
	for part in parts:
		if part[1] is Color:
			dye(part[1])
		add_text(part[0])
		if part[1] is Color:
			pop()
	pop()

func write(raw:String,registered:Dictionary,colors:Dictionary={}):
	for part in fragments(raw,registered):
		if not part.has("meta"):
			paint(part.raw)
			continue
		var color = part.get("color",colors.get(part.meta.id))
		write_link(part.meta,[[part.label,color]])
