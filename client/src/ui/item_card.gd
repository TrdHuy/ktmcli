extends RefCounted
# Một thẻ của khung chi tiết: đầu thẻ, phần cuộn (item_sheet.gd) và chân thẻ. item_details.gd lo hai thẻ, các nút và việc cuộn.
const Look = preload("item_skin.gd")
const Sheet = preload("item_sheet.gd")
const Stars = preload("item_stars.gd")
const Kit = preload("kit.gd")
const Shine = preload("item_shine.gd")
const WIDTH := 800.0
const SIDE := 30.0                                           # chữ cách mép thẻ
const NAME := Rect2(180,30,590,54)                           # chỗ của tên, chiều cao là của một dòng
const PITCH := 46.0                                          # một dòng của tên phải xuống dòng
const ICON := Rect2(34,34,120,120)
const LIMIT := 1060.0                                        # thẻ cao nhất trên khung màn cao 1080
const HEADER := 159.0                                        # phần mực trên đầu hình khung_chi_tiet, theo điểm của hình
const BAND := 80.0                                           # đoạn cạnh lấy từ hình viền
const STAR := 24.0
const SHINE := Color(1.3,1.25,1.1)                           # sao của bộ hơi tối trên nền mực
const HALO := 10                                             # viền tối quanh tên khi đầu thẻ là hình cũ, vốn có rồng mây vàng ngay sau chữ
const QUALITY := ["","green","blue","purple","orange","yellow"]
var skin := Look.new()
var box := Control.new()
var paper := Panel.new()
var head := Panel.new()
var rim := Rim.new()                                          # viền, nằm trên nền mực và dải "Hiện tại"
var hills := []
var backing := TextureRect.new()
var icon := TextureRect.new()
var title := Label.new()
var parting := ColorRect.new()                               # vạch dưới tên
var forge := Label.new()
var bar := ColorRect.new()                                   # vạch giữa mức cường hóa và sao
var stars := Stars.new()
var short := Label.new()
var body := Sheet.new()
var footer := Control.new()
var line := TextureRect.new()
var author := Label.new()
var pill := Panel.new()
var coin := TextureRect.new()
var price := Label.new()
var worn:Label
var ribbon:TextureRect
var shine:Shine                                              # chỉ có khi đã mặc bộ hình
var close_room := 0.0                                        # chỗ của nút đóng ở góc phải
var limit := LIMIT                                            # thẻ cao nhất ở màn này
var room := 0.0                                              # chiều cao dành cho chữ
var moved := 0                                               # lúc cuộn gần nhất, 0 là đã đứng yên
var glide = null                                             # đang tự đưa về mép dòng

# Phần trên của viền: hai góc, hai cạnh và mép trên, dài tới hết đầu thẻ. Dưới đó hình khung đã có viền, vẽ cả ô thì tốn một lớp trong suốt.
class Rim extends Control:
	var picture:Texture2D
	var sides := [0,0,0,0]

	func _draw():
		if not picture:
			return
		var wide := picture.get_width()
		var left:float = sides[0]
		var right:float = sides[2]
		var top:float = sides[1]
		var fit:float = Look.ART
		var corner := Vector2(left,top)*fit
		var far := size.x-right*fit
		var tall := size.y-corner.y
		for row in [[Rect2(Vector2.ZERO,corner),Rect2(0,0,left,top)],[Rect2(far,0,right*fit,corner.y),Rect2(wide-right,0,right,top)],
				[Rect2(corner.x,0,far-corner.x,corner.y),Rect2(left,0,wide-left-right,top)],
				[Rect2(0,corner.y,corner.x,tall),Rect2(0,top,left,BAND)],[Rect2(far,corner.y,right*fit,tall),Rect2(wide-right,top,right,BAND)]]:
			draw_texture_rect_region(picture,row[0],row[1])

func _init(current:bool):
	box.size.x = WIDTH
	close_room = 0.0 if current else 44.0
	for node in [paper,head]:
		add(box,node,Rect2())
	for i in 3:
		hills.append(add(box,TextureRect.new(),Rect2()))
		hills[i].flip_h = i==0
	add(box,backing,ICON)
	add(box,icon,ICON)
	for node in [backing,icon,coin,line]+hills:
		node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for node in [title,parting,forge,bar,stars,short]:
		add(box,node,Rect2())
	for node in [parting,bar]:
		node.color = Color(1,1,1,0.3)
	add(box,body,Rect2(SIDE,0,WIDTH-SIDE-14,100))
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	add(box,footer,Rect2(0,0,WIDTH,100))
	add(footer,line,Rect2(150,0,500,18))
	add(footer,author,Rect2())
	add(footer,pill,Rect2())
	add(pill,coin,Rect2())
	add(pill,price,Rect2())
	for node in [title,author]:
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for node in [author,price]:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if current:
		ribbon = add(box,TextureRect.new(),Rect2(12,12,150,150))
		ribbon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add(box,rim,Rect2())
	if current:
		worn = add(box,Label.new(),Rect2())
		worn.text = "Hiện tại"
		worn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		worn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dress(skin)

static func add(parent:Node,node:Control,area:Rect2) -> Control:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	node.position = area.position
	node.size = area.size
	return node

func dress(look:Look):
	skin = look
	body.skin = skin
	var kit = skin.kit
	paper.add_theme_stylebox_override("panel",skin.frame())
	head.add_theme_stylebox_override("panel",skin.plate("head"))
	head.visible = skin.modern()
	for node in [title,forge,short]:
		node.add_theme_color_override("font_outline_color",Kit.EDGE)
		node.add_theme_constant_override("outline_size",0 if skin.modern() else HALO)
	rim.visible = skin.picture(Look.RIM)!=null
	if rim.visible:
		rim.picture = skin.picture(Look.RIM)
		rim.sides = kit.piece(Look.RIM).get("lat",rim.sides)
	for node in hills:
		node.texture = skin.picture(Look.HILLS)
	line.texture = skin.picture("chung/duong_ke")
	pill.add_theme_stylebox_override("panel",skin.plate("price"))
	inscribe(skin.points("name"))
	skin.write(short,Look.TEXT,skin.points("text"),Kit.CREAM)
	skin.write(forge,Look.VALUE,skin.points("forge"),Kit.CREAM)
	skin.write(author,Look.TEXT,skin.points("text"),Kit.INK)
	skin.write(price,Look.VALUE,skin.points("price"),Kit.GOLD)
	if kit:
		stars.modulate = SHINE
		stars.drawn = [kit.image("chung/sao_vang"),kit.image("chung/sao_trong")]
		kit.scrollbar(body.get_v_scroll_bar())
	if kit and not shine:
		shine = add(box,Shine.new(),Rect2())
		shine.stars = stars
		box.move_child(shine,(ribbon if ribbon else rim).get_index())   # dưới dải "Hiện tại" và viền
	if worn:
		ribbon.texture = skin.picture(Look.RIBBON)
		skin.write(worn,Look.TEXT,skin.points("ribbon"),Kit.CREAM)
		var extent := Vector2(150,44)
		worn.size = extent
		worn.pivot_offset = extent/2
		worn.position = Vector2(66,66)-extent/2
		worn.rotation = -PI/4
		worn.remove_theme_stylebox_override("normal")
		if ribbon.texture==null:
			worn.add_theme_stylebox_override("normal",kit.box("chung/nhan_nho") if kit else Look.flat(Kit.SLATE,Color("b9a37c"),4,2))
			worn.position -= Vector2(8,8)

func fill(data:Dictionary,picture:Texture2D,textures:Dictionary):
	var bottom := top(data,textures)
	var skill:bool = data.get("skill",false)
	icon.texture = picture
	backing.visible = not skill
	backing.texture = skin.picture(Kit.RIMS[clampi(QUALITY.find(data.quality),0,4)])
	if not skin.kit and textures.get("tooltip"):
		backing.texture = Kit.Region.region(textures.tooltip,Rect2(16,174,120,120))
	var extent := Vector2(100,100)
	if picture and not skill:                                # hình giữ cỡ của nó, to hơn ô thì thu lại
		extent = picture.get_size()*minf(1,100/maxf(picture.get_width(),picture.get_height()))
	backing.position.y = (bottom-ICON.size.y)/2+4
	icon.size = extent
	icon.position = backing.position+(ICON.size-extent)/2
	if shine:
		shine.icon = Rect2(backing.position,ICON.size)
		shine.name_area = Rect2(title.position,title.size)
		shine.spark = Vector2(forge.position.x+forge.size.x+4,forge.position.y+12) if forge.visible else Vector2.INF
	if glide:
		glide.kill()
		glide = null
	moved = 0
	body.fill(data)
	foot(data)
	var tail:float = 10+footer.size.y if footer.visible else 24.0
	var most := limit-bottom-12-tail
	room = body.bottom if body.bottom<=most else body.stops.filter(func(y): return y<=most).max()
	body.position.y = bottom+12
	body.size.y = room
	footer.position.y = body.position.y+room+10
	box.size.y = body.position.y+room+tail
	paper.size = box.size
	rim.size = Vector2(WIDTH,bottom)
	rim.queue_redraw()
	var tall := box.size.y
	for row in [[0,Vector2(16,tall-165)],[1,Vector2(WIDTH-316,tall-190)],[2,Vector2(WIDTH-316,bottom+110)]]:
		hills[row[0]].position = row[1]
		hills[row[0]].size = Vector2(300,150)
	hills[2].visible = tall-bottom>500
	paper.queue_redraw()

func inscribe(points:int):
	skin.write(title,Look.VALUE,points,Kit.CREAM)
	title.add_theme_constant_override("line_spacing",roundi(PITCH-skin.font(Look.VALUE).get_height(points)))

# Đầu thẻ: tên, vạch, rồi mức cường hóa và sao cùng hàng. Tên dài thì thu chữ, vẫn dài thì xuống dòng. Trả về mép dưới.
func top(data:Dictionary,textures:Dictionary) -> float:
	var width := NAME.size.x-close_room
	var letters := skin.font(Look.VALUE)
	var words:String = data.get("title",data.name)
	# Chỉ hai cỡ, cỡ nhỏ trùng với cỡ của giá: mỗi cỡ chữ mới là một lần dựng nét, thẻ mở ra sẽ khựng.
	var points := skin.points("name")
	if skin.breadth(words,Look.VALUE,points)>width:
		points = skin.points("least")
	if title.get_theme_font_size("font_size")!=points:
		inscribe(points)
	title.add_theme_color_override("font_color",Kit.lift(data.color) if skin.kit else data.color)
	title.text = words
	title.position = NAME.position
	title.size = Vector2(width,0)
	title.size.y = maxf(NAME.size.y,title.get_minimum_size().y)
	var level:int = data.get("forge",0)
	stars.configure(data.units,data.quality,data.color,textures,true)
	forge.visible = level>0
	short.text = data.get("short","")
	var second:bool = forge.visible or stars.visible or short.text!=""
	var y := title.position.y+title.size.y+6
	parting.visible = second
	parting.position = Vector2(NAME.position.x,y)
	parting.size = Vector2(width,1.5)
	y += 8
	var x := NAME.position.x
	var steps := skin.points("forge")
	forge.text = "+%d"%level
	forge.add_theme_color_override("font_color",title.get_theme_color("font_color"))
	forge.position = Vector2(x,y+22-letters.get_height(steps)/2)
	forge.size = Vector2(skin.breadth(forge.text,Look.VALUE,steps),letters.get_height(steps))
	bar.visible = forge.visible and stars.visible
	if forge.visible:
		x += forge.size.x+20
		bar.position = Vector2(x,y+3)
		bar.size = Vector2(1.5,40)
		x += 20
	var count := maxi(1,stars.full+int(stars.half))
	stars.size = Vector2(count*STAR,STAR)
	stars.scale = Vector2.ONE*minf(1.875,(WIDTH-SIDE-x)/stars.size.x)
	stars.position = Vector2(x,y+22-STAR*stars.scale.y/2)
	short.position = Vector2(x,y)
	short.size = Vector2(WIDTH-SIDE-x,44)
	short.clip_text = true
	var bottom := maxf(y+(44 if second else 0)+22,ICON.end.y+18)
	if not second:
		title.position.y = (bottom-title.size.y)/2+4
	head.position = Vector2(12,12)
	head.size = Vector2(WIDTH-24,bottom-12)
	if not skin.modern():
		paper.get_theme_stylebox("panel").ratio = (bottom+14)/HEADER
		return bottom+10
	return bottom

# Chân thẻ: vạch có nút giữa, tên người chế hoặc điều kiện mua, rồi giá.
func foot(data:Dictionary):
	footer.visible = data.get("show_bottom",true) and (data.author!="" or data.price!="")
	author.text = data.author
	author.visible = data.author!=""
	author.add_theme_color_override("font_color",Look.tone(Color.RED if data.get("unmet",false) else Color("00ff0f")))
	var y := 30.0
	author.position = Vector2(SIDE,y)
	author.size = Vector2(WIDTH-2*SIDE,0)
	if author.visible:                                       # nhãn ẩn vẫn giữ chiều cao một dòng, đừng cộng vào
		y += author.get_minimum_size().y+6
	pill.visible = data.price!=""
	price.text = data.price
	var unit:int = data.get("coin",-1)
	coin.texture = skin.picture(Look.COINS[unit]) if unit in range(4) else null
	var mark := 68.0 if coin.texture else 0.0
	var most := WIDTH-2*SIDE-mark-60
	var words := minf(skin.breadth(data.price,Look.VALUE,skin.points("price"))+6,most)
	price.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if words==most else TextServer.AUTOWRAP_OFF
	price.size = Vector2(words,0)
	price.size.y = maxf(60,price.get_minimum_size().y)
	pill.size = Vector2(maxf(300,words+mark+60),price.size.y)
	pill.position = Vector2((WIDTH-pill.size.x)/2,y)
	price.position = Vector2((pill.size.x-words-mark)/2+mark,0)
	coin.size = Vector2(56,40)
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.position = Vector2(price.position.x-mark,(pill.size.y-40)/2)
	footer.size.y = y+(pill.size.y if pill.visible else 0.0)+24

func clear():
	body.clear()
	icon.texture = null
	for label in [title,forge,short,author,price]:
		label.text = ""
