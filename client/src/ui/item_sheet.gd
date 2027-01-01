extends ScrollContainer
# Phần cuộn được của một thẻ chi tiết: hàng nhãn rồi các mục (KiemTheMobile#447). Dựng theo dữ liệu, mục nào có thì hiện, xem CARD trong
# contract/panel_view.gd. Cả phần này là một node tự vẽ: mở thẻ không phải dựng lại hàng chục nhãn, và chữ chỉ đo một lượt.
# stops là các mép ngang không cắt qua chữ, để cửa sổ dừng cuộn đúng chỗ (KiemTheMobile#431).
const Look = preload("item_skin.gd")
const PITCH := 44.0                                          # một dòng chữ; font có dấu cao hơn thì dòng nới theo, xem skin.ink()
const TAG := 44.0                                            # chiều cao nhãn
const PAD := [24.0,50.0]                                     # chừa hai đầu nhãn: ít nhất và nhiều nhất. Co lại để cả hàng nhãn vừa một dòng
const HEADING := 42.0
const INDENT := 60.0                                         # chữ của mục lùi vào ngang với tiêu đề
const EDGE := 26.0                                           # chừa bên phải cho thanh cuộn
const GAP := 12.0
const INLINE := ["require","enhance","set"]                  # tên và giá trị đi liền, không tách hai bên
const LIGHT := ["require","basic"]                           # giá trị chữ thường
var skin := Look.new()
var paper := Control.new()                                   # ô dài bằng cả nội dung, chứa các mục
var pages := []                                              # mỗi mục một node: mục nằm ngoài khung cuộn thì Godot khỏi vẽ. Dùng lại giữa các lần mở
var used := 0
var page:Page
var stops := []
var words := PackedStringArray()
var bottom := 0.0
var pitch := PITCH                                           # chiều cao một dòng với font đang dùng

# Nền, hình và chữ theo thứ tự thêm vào. Chữ luôn nằm trên cùng.
class Page extends Control:
	var plates := []                                         # [StyleBox, Rect2]
	var pictures := []                                       # [Texture2D, Rect2]
	var shapes := []                                         # [các đỉnh, màu]
	var texts := []                                          # {"text","line","at","color","role","points"}

	func wipe():
		for list in [plates,pictures,shapes,texts]:
			list.clear()

	func _draw():
		var canvas := get_canvas_item()
		for row in plates:
			draw_style_box(row[0],row[1])
		for row in pictures:
			draw_texture_rect(row[0],row[1],false)
		for row in shapes:
			draw_colored_polygon(row[0],row[1])
		for row in texts:
			row.line.draw(canvas,row.at,row.color)

func _init():
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	paper.mouse_filter = MOUSE_FILTER_IGNORE
	paper.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(paper)

func turn():
	if used==pages.size():
		pages.append(Page.new())
		pages[-1].mouse_filter = MOUSE_FILTER_IGNORE
		paper.add_child(pages[-1])
	page = pages[used]
	page.position = Vector2(0,bottom)
	page.show()
	page.queue_redraw()
	used += 1

# Mục phải có đúng chỗ và đúng cỡ: Godot bỏ vẽ node nào có khung nằm ngoài phần đang cuộn tới.
func close():
	page.size = Vector2(size.x,bottom-page.position.y)

# Chữ theo thứ tự đọc, mỗi câu một dòng.
func get_parsed_text() -> String:
	return "\n".join(words)

static func plain(runs:Array) -> String:
	return "".join(runs.map(func(run): return run[0]))

func clear():
	for old in pages:
		old.wipe()
		old.hide()
	used = 0
	stops = [0.0]
	words.clear()
	bottom = 0.0
	scroll_vertical = 0

func fill(data:Dictionary):
	clear()
	var ink := skin.ink("text")
	pitch = maxf(PITCH,ink.x+ink.y)
	tags(data.get("tags",[]))
	for part in data.sections if data.has("sections") else [loose(data.get("lines",[]))]:
		section(part)
	paper.custom_minimum_size.y = bottom
	paper.size = Vector2(size.x,bottom)

# Thẻ chỉ có dãy dòng phẳng. Dòng hai phần tử là chữ người chơi hoặc server gửi, giữ nguyên văn.
static func loose(lines:Array) -> Dictionary:
	return {"kind":"","title":"","value":"","rows":lines.map(func(row):
		return {"text":row[2] if row.size()>2 else row[0],"value":"","tint":row[1],"change":0,"literal":row.size()<3})}

func advance(height:float):
	bottom += height
	stops.append(bottom)

func plate(name:String,area:Rect2) -> Array:
	area.position -= page.position
	var row := [skin.plate(name),area]
	page.plates.append(row)
	return row

func tags(rows:Array):
	if rows.is_empty():
		return
	turn()
	var points := skin.points("tag")
	var widths := rows.map(func(row): return skin.breadth(row.text,Look.TAG,points))
	var room := size.x-EDGE
	var pad:float = clampf(floorf((room-8*(rows.size()-1)-widths.reduce(func(sum,width): return sum+width,0.0))/rows.size()),PAD[0],PAD[1])
	var at := Vector2(0,4)
	var base := (TAG+skin.capital(Look.TAG,points))/2
	for i in rows.size():
		var width := minf(widths[i]+pad,room)
		if at.x+width>room+1 and at.x>0:
			at = Vector2(0,at.y+TAG+8)
			stops.append(at.y-4)
		plate("type" if rows[i].is_type else "tag",Rect2(at,Vector2(width,TAG)))
		put([[rows[i].text,Look.Kit.CREAM if rows[i].is_type else Look.Kit.INK]],Look.TAG,points,Vector2(at.x+(width-widths[i])/2,at.y),TAG,base)
		words.append(rows[i].text)
		at.x += width+8
	advance(at.y+TAG+GAP)
	close()

func section(part:Dictionary):
	turn()
	var compared:bool = part.kind=="compare"
	var from := bottom
	var ground := []
	if part.title:
		if from>0 and not compared:
			var edge := Rect2(4,bottom,size.x-EDGE,1.5)
			shape([edge.position,Vector2(edge.end.x,edge.position.y),edge.end,Vector2(edge.position.x,edge.end.y)],Vector2.ZERO,Color(0.48,0.38,0.24,0.35))
		if compared:
			ground = plate("compare",Rect2(0,bottom,size.x-EDGE+8,1))
		bottom += 8
		heading(part)
	var left := INDENT if part.title else 8.0
	for row in part.rows:
		line(row,part.kind,left)
	advance(GAP)
	if ground:
		ground[1].size.y = bottom-from-4
	close()

func heading(part:Dictionary):
	var points := skin.points("heading")
	var width := skin.breadth(part.title,Look.SECTION,points)
	if part.kind!="compare":
		plate("strip",Rect2(0,bottom,minf(size.x-EDGE,maxf(INDENT+width+120,260)),HEADING))
	var picture := skin.icon(part.kind)
	if picture:
		page.pictures.append([picture,Rect2(Vector2(14,bottom+3)-page.position,Vector2(36,36))])
	else:
		shape([Vector2(0,-9),Vector2(9,0),Vector2(0,9),Vector2(-9,0)],Vector2(32,bottom+HEADING/2),Look.NAVY)
	var room := size.x-EDGE-INDENT
	put([[part.title,Look.NAVY]],Look.SECTION,points,Vector2(INDENT,bottom),HEADING)
	var ink := skin.ink("heading",Look.SECTION)
	var tall := maxf(HEADING,ink.x+ink.y)
	if not part.value:
		words.append(part.title)
		return advance(tall)
	var quiet:bool = part.kind=="compare"
	var role := Look.TEXT if quiet else Look.VALUE
	points = skin.points("wealth" if part.kind=="wealth" else "text")
	var runs := skin.runs(part.value,Look.Kit.INK)
	words.append(part.title+": "+plain(runs))
	var extent := skin.span(runs,role,points)
	var gap := 14.0 if quiet else 36.0
	if width+gap+extent<=room:
		put(runs,role,points,Vector2(INDENT+width+gap,bottom),HEADING)
		ink = skin.ink_at(role,points)
		advance(maxf(tall,ink.x+ink.y))
	else:
		advance(tall)
		lines(runs,role,INDENT,room)

# Một dòng: câu chạy hết bề ngang, hoặc tên bên trái và giá trị căn phải. Không vừa một hàng thì giá trị xuống hàng dưới.
func line(row:Dictionary,kind:String,left:float):
	var room := size.x-EDGE-left
	var points := skin.points("text")
	if row.text=="" and row.value=="":
		return advance(PITCH*0.4)
	var base := Look.tone(Color(row.tint))
	var value:String = row.value
	var text:String = row.text
	if value and kind in INLINE:
		text += ": "+value
		value = ""
	var name := [[text,base]] if row.get("literal",false) else skin.runs(text,base)
	if not value:
		words.append(plain(name))
		return lines(name,Look.TEXT,left,room)
	if name[-1][1]==base:
		name[-1][0] += ":"
	else:
		name.append([":",base])
	var role := Look.TEXT if kind in LIGHT else Look.VALUE
	var better:int = row.change
	var worth := skin.runs(value,base)
	words.append(plain(name)+" "+plain(worth))
	if better:
		var tint := Look.BETTER if better>0 else Look.WORSE
		worth = [[plain(worth),tint]]
		room -= 34
	var extent := skin.span(worth,role,points)
	if skin.span(name,Look.TEXT,points)+24+extent>room:
		lines(name,Look.TEXT,left,room)
	else:
		put(name,Look.TEXT,points,Vector2(left,bottom),pitch)
	if better:
		arrow(better)
	if extent>room:
		lines(worth,role,left,room)
	else:
		put(worth,role,points,Vector2(left+room-extent,bottom),pitch)
		advance(pitch)

func arrow(better:int):
	var points := [Vector2(0,-14),Vector2(11,-1),Vector2(4,-1),Vector2(4,13),Vector2(-4,13),Vector2(-4,-1),Vector2(-11,-1)]
	shape(points.map(func(point): return Vector2(point.x,point.y*better)),Vector2(size.x-EDGE-12,bottom+pitch/2),Look.BETTER if better>0 else Look.WORSE)

func shape(points:Array,at:Vector2,color:Color):
	page.shapes.append([PackedVector2Array(points.map(func(point): return point+at-page.position)),color])

# Một hàng chữ, phần nhìn thấy nằm giữa ô cao tall, hoặc chân chữ cách đầu ô một khoảng foot. runs là [chữ, màu] nối nhau.
func put(runs:Array,role:String,points:int,at:Vector2,tall:float,foot:=-1.0):
	at -= page.position
	var ink := skin.ink_at(role,points)
	var base := at.y+(foot if foot>=0 else (tall-ink.x-ink.y)/2+ink.x)
	for run in runs:
		if run[0]=="":
			continue
		var shaped := skin.shaped(run[0],role,points)
		page.texts.append({"text":run[0],"line":shaped,"at":Vector2(at.x,base-shaped.get_line_ascent()),"color":run[1],
			"role":role,"points":points})
		at.x += shaped.get_line_width()

# Câu dài xuống dòng ở khoảng trắng.
func lines(runs:Array,role:String,left:float,room:float):
	var points := skin.points("text")
	for row in skin.wrap(runs,role,points,room):
		put(row,role,points,Vector2(left,bottom),pitch)
		advance(pitch)
