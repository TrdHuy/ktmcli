extends ScrollContainer
# Phần cuộn được của một thẻ chi tiết: hàng nhãn rồi các mục (KiemTheMobile#447). Dựng theo dữ liệu, mục nào có thì hiện, xem CARD trong
# contract/panel_view.gd. stops là các mép ngang không cắt qua chữ, để cửa sổ dừng cuộn đúng chỗ (KiemTheMobile#431).
const Look = preload("item_skin.gd")
const LINE := 44.0                                           # một dòng chữ
const TAG := 44.0                                            # chiều cao nhãn
const PAD := 28.0                                            # chừa hai đầu nhãn
const HEADING := 42.0
const INDENT := 60.0                                         # chữ của mục lùi vào ngang với tiêu đề
const EDGE := 26.0                                           # chừa bên phải cho thanh cuộn
const GAP := 12.0
const INLINE := ["require","enhance","set"]                  # tên và giá trị đi liền, không tách hai bên
const LIGHT := ["require","basic"]                           # giá trị chữ thường
var skin := Look.new()
var page := Control.new()
var stops := []
var words := PackedStringArray()
var bottom := 0.0

func _init():
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	page.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(page)

func get_parsed_text() -> String:
	return "\n".join(words)

func clear():
	for node in page.get_children():
		page.remove_child(node)
		node.queue_free()
	stops = [0.0]
	words.clear()
	bottom = 0.0
	scroll_vertical = 0

func fill(data:Dictionary):
	clear()
	tags(data.get("tags",[]))
	for part in data.sections if data.has("sections") else [loose(data.get("lines",[]))]:
		section(part)
	page.custom_minimum_size.y = bottom
	page.size = Vector2(size.x,bottom)

# Thẻ chỉ có dãy dòng phẳng. Dòng hai phần tử là chữ người chơi hoặc server gửi, giữ nguyên văn.
static func loose(lines:Array) -> Dictionary:
	return {"kind":"","title":"","value":"","rows":lines.map(func(row):
		return {"text":row[2] if row.size()>2 else row[0],"value":"","tint":row[1],"change":0,"literal":row.size()<3})}

func advance(height:float):
	bottom += height
	stops.append(bottom)

func plate(name:String,area:Rect2) -> Panel:
	var node := Panel.new()
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel",skin.plate(name))
	page.add_child(node)
	node.position = area.position
	node.size = area.size
	return node

func tags(rows:Array):
	if rows.is_empty():
		return
	var points := skin.points("tag")
	# Thu chữ một hai điểm nếu nhờ vậy mà vừa một hàng. Vẫn không vừa thì giữ cỡ và xuống hàng.
	for less in 3:
		if rows.reduce(func(sum,row): return sum+skin.breadth(row.text,Look.TEXT,points-less)+PAD+8,-8.0)<=size.x-EDGE:
			points -= less
			break
	var at := Vector2(0,4)
	for row in rows:
		var width := minf(skin.breadth(row.text,Look.TEXT,points)+PAD,size.x-EDGE)
		if at.x+width>size.x-EDGE and at.x>0:
			at = Vector2(0,at.y+TAG+8)
			stops.append(at.y-4)
		var node := Label.new()
		skin.write(node,Look.TEXT,points,Look.Kit.CREAM if row.is_type else Look.Kit.INK)
		node.text = row.text
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plate("type" if row.is_type else "tag",Rect2(at,Vector2(width,TAG))).add_child(node)
		node.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		words.append(row.text)
		at.x += width+8
	advance(at.y+TAG+GAP)

func section(part:Dictionary):
	var compared:bool = part.kind=="compare"
	var from := bottom
	var ground:Panel
	if part.title:
		if from>0 and not compared:
			var rule := ColorRect.new()
			rule.color = Color(0.48,0.38,0.24,0.35)
			rule.mouse_filter = MOUSE_FILTER_IGNORE
			page.add_child(rule)
			rule.position = Vector2(4,bottom)
			rule.size = Vector2(size.x-EDGE,1.5)
		if compared:
			ground = plate("compare",Rect2(0,bottom,size.x-EDGE+8,1))
		bottom += 8
		heading(part)
	var left := INDENT if part.title else 8.0
	for row in part.rows:
		line(row,part.kind,left)
	advance(GAP)
	if ground:
		ground.size.y = bottom-from-4

func heading(part:Dictionary):
	var width := skin.breadth(part.title,Look.SECTION,skin.points("heading"))
	if part.kind!="compare":
		plate("strip",Rect2(0,bottom,minf(size.x-EDGE,maxf(INDENT+width+120,260)),HEADING))
	var picture := skin.icon(part.kind)
	if picture:
		var node := TextureRect.new()
		node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		node.mouse_filter = MOUSE_FILTER_IGNORE
		node.texture = picture
		page.add_child(node)
		node.position = Vector2(14,bottom+5)
		node.size = Vector2(36,36)
	else:
		var mark := Polygon2D.new()
		mark.polygon = [Vector2(0,-9),Vector2(9,0),Vector2(0,9),Vector2(-9,0)]
		mark.color = Look.NAVY
		mark.position = Vector2(32,bottom+HEADING/2)
		page.add_child(mark)
	var room := size.x-EDGE-INDENT
	var title := piece({"text":part.title,"tint":"ffffff"},Look.SECTION,skin.points("heading"),Look.NAVY)
	put(title,Rect2(INDENT,bottom-1,room,LINE))
	words.append(part.title+(": "+Look.Markup.tags.sub(part.value,"",true) if part.value else ""))
	if not part.value:
		advance(HEADING)
		return
	var quiet:bool = part.kind=="compare"
	var points := skin.points("wealth" if part.kind=="wealth" else "text")
	var role := Look.TEXT if quiet else Look.VALUE
	var value := piece({"text":part.value,"tint":"ffffff"},role,points)
	var extent := skin.breadth(value.get_parsed_text(),role,points)
	var gap := 14.0 if quiet else 36.0
	if width+gap+extent<=room:
		put(value,Rect2(INDENT+width+gap,bottom-1,room-width-gap,LINE))
		advance(HEADING)
	else:
		advance(HEADING)
		advance(LINE*put(value,Rect2(INDENT,bottom,room,LINE)))

# Một dòng: câu chạy hết bề ngang, hoặc tên bên trái và giá trị căn phải. Không vừa một hàng thì giá trị xuống hàng dưới.
func line(row:Dictionary,kind:String,left:float):
	var room := size.x-EDGE-left
	var points := skin.points("text")
	if row.text=="" and row.value=="":
		return advance(LINE*0.4)
	if row.value and kind in INLINE:
		row = row.merged({"text":row.text+": "+row.value,"value":""},true)
	var name := piece(row,Look.TEXT,points)
	if not row.value:
		words.append(name.get_parsed_text())
		return lines(name,Rect2(left,bottom,room,LINE))
	name.add_text(":")
	words.append(name.get_parsed_text()+" "+Look.Markup.tags.sub(row.value,"",true))
	var role := Look.TEXT if kind in LIGHT else Look.VALUE
	var better:int = row.change
	var value := piece({"text":row.value,"tint":row.tint},role,points,Look.BETTER if better>0 else Look.WORSE if better<0 else null)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if better:
		arrow(better)
		room -= 34
	var extent := skin.breadth(value.get_parsed_text(),role,points)
	if skin.breadth(name.get_parsed_text(),Look.TEXT,points)+24+extent>room:
		lines(name,Rect2(left,bottom,room,LINE))
		if better:
			page.get_child(-1).position.y = bottom+LINE/2
		lines(value,Rect2(left,bottom,room,LINE))
	else:
		put(name,Rect2(left,bottom,room,LINE))
		put(value,Rect2(left+room-extent-4,bottom,extent+4,LINE))
		advance(LINE)

func arrow(better:int):
	var node := Polygon2D.new()
	var shape := [Vector2(0,-14),Vector2(11,-1),Vector2(4,-1),Vector2(4,13),Vector2(-4,13),Vector2(-4,-1),Vector2(-11,-1)]
	node.polygon = shape.map(func(point): return Vector2(point.x,point.y*better))
	node.color = Look.BETTER if better>0 else Look.WORSE
	node.position = Vector2(size.x-EDGE-12,bottom+LINE/2)
	page.add_child(node)

# fixed: màu cố định, bỏ màu của dữ liệu.
func piece(row:Dictionary,role:String,points:int,fixed=null) -> RichTextLabel:
	var node := RichTextLabel.new()
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.scroll_active = false
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.clip_contents = false
	skin.write(node,role,points,fixed if fixed!=null else Look.tone(Color(row.tint)))
	node.add_theme_constant_override("line_separation",roundi(LINE-skin.font(role).get_height(points)))
	if fixed!=null:
		node.add_text(Look.Markup.tags.sub(row.text,"",true))
	elif row.get("literal",false):
		node.add_text(row.text)
	else:
		node.append_text(Look.words(row.text))
	return node

# Đặt chữ sao cho mỗi dòng nằm giữa một hàng cao LINE. Trả về số hàng.
func put(node:RichTextLabel,area:Rect2) -> int:
	var tall := node.get_theme_font("normal_font").get_height(node.get_theme_font_size("normal_font_size"))
	page.add_child(node)
	node.position = area.position+Vector2(0,(LINE-tall)/2)
	node.size = Vector2(area.size.x,tall)
	var count := maxi(1,node.get_line_count())
	node.size.y = tall+(count-1)*LINE
	return count

func lines(node:RichTextLabel,area:Rect2):
	for i in put(node,area):
		advance(LINE)
