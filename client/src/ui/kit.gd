extends RefCounted
# Bộ hình Thủy Mặc (KiemTheMobile#315): chỗ duy nhất tra món theo "nhóm/tên" và biết cỡ, lề, quầng sáng, font, màu chữ của bộ.
# Màn muốn dùng thì hỏi ready() với mọi món nó cần. false thì giữ nguyên giao diện cũ của cả màn.
const InkBox = preload("ink_box.gd")
const Region = preload("recharge_card.gd")
const Fit = preload("fit_text.gd")
const FACES := "chan-dung"
const SKILLS := "ky-nang"
const TITLE := "font/ChiTangBong-Title"                      # tiêu đề, nút
const TEXT := "font/ChiTangBong-Text"                        # nội dung, số
const INK := Color("23282d")                                 # chữ trên giấy
const CREAM := Color("f6e7c1")                               # chữ trên nền mực và nút màu
const ACCENT := Color("a02a25")                              # chữ cần chú ý trên giấy
const PAPER := Color("e2d2c1")                               # chỗ sẫm nhất của giấy có chữ, để tính tương phản
const CONTRAST := 4.5
const GOLD := Color("7a5400")                               # chữ vàng trên giấy ở chỗ đỏ đã mang nghĩa khác
const EMBER := Color("a03a00")                              # chữ cam trên giấy
# Ô vật phẩm theo phẩm chất: món thường, rồi trang bị xanh lá, lam, tím, từ cam trở lên.
const RIMS := ["chung/o_thuong","chung/o_tot","chung/o_hiem","chung/o_tran_quy","chung/o_tuyet_pham"]
const PLATE_ENDS := 146.0/52                                 # hoa văn hai đầu biển so với chiều cao, chữ không đè lên
const STATES := ["normal","hover","pressed","hover_pressed"]

static var tints := RegEx.create_from_string("\\[color=([^\\]]+)\\]")
var groups := {}
var made := {}
var skills := {}                                             # ô trong ảnh ghép cũ -> món trong gói

func _init(data:Dictionary):
	groups = data

# Đưa hai nhóm thay theo từng món vào bảng hình mà mọi bảng đang dùng: chân dung thế đúng tên cũ, icon kỹ năng tra qua
# skill(). Món nào gói thiếu hoặc hỏng thì hình cũ còn nguyên. icons: mã icon -> ô trong ảnh ghép cũ.
func install(textures:Dictionary,icons:Dictionary):
	for face in groups.get(FACES,{}):
		var picture := image(FACES+"/"+face)
		if picture:
			textures[face] = picture
	for code in groups.get(SKILLS,{}):
		if icons.has(code):
			skills[tile(icons[code])] = SKILLS+"/"+code
	if skills:
		textures.kit = self

static func tile(box:Array) -> Rect2:
	return Rect2(box[0],box[1],box[2],box[3])

# Hình của một icon kỹ năng hoặc hiệu ứng theo ô trong ảnh ghép cũ, vì game gửi ô chứ không gửi mã. null khi không có hình.
static func skill(textures:Dictionary,box:Array) -> Texture2D:
	if box.size()!=4 or not textures.get("skill_icons"):
		return null
	var kit = textures.get("kit")
	var cache:Dictionary = kit.made if kit else {}
	var key := tile(box)
	if not cache.has(key):
		var picture:Texture2D = kit.image(kit.skills[key]) if kit and kit.skills.has(key) else null
		cache[key] = picture if picture else Region.region(textures.skill_icons,key)
	return cache[key]

func ready(names:Array) -> bool:
	return names.all(func(key): return image(key)!=null) and font(TITLE)!=null and font(TEXT)!=null

func piece(key:String) -> Dictionary:
	return groups.get(key.get_slice("/",0),{}).get(key.get_slice("/",1),{})

func image(key:String) -> Texture2D:
	if not made.has(key):
		made[key] = null
		var picture := Image.new()
		var row := piece(key)
		if row.has("rong") and picture.load_webp_from_buffer(row.data)==OK and picture.get_size()==Vector2i(row.rong,row.cao):
			picture.generate_mipmaps()                        # hình lớn hơn cỡ hiện, không có mipmap thì răng cưa
			made[key] = ImageTexture.create_from_image(picture)
	return made[key]

# Ký tự bộ font không có thì lấy ở font mặc định của client.
func font(key:String) -> Font:
	if not made.has(key):
		made[key] = null
		var row := piece(key)
		if row:
			var letters := FontFile.new()
			letters.data = row.data
			letters.generate_mipmaps = true
			if letters.get_face_count()>0:
				letters.fallbacks = [ThemeDB.fallback_font]
				made[key] = letters
	return made[key]

func box(key:String,ratio:=0.0) -> StyleBox:
	var result := InkBox.new()
	result.picture = image(key)
	result.sides = piece(key).get("lat",result.sides)
	result.glow = piece(key).get("quang",result.glow)
	result.ratio = ratio
	return result

# Một Panel chỉ để nhìn, không nhận chạm.
func panel(key:String,area:Rect2,ratio:=0.0) -> Panel:
	var node := Panel.new()
	node.add_theme_stylebox_override("panel",box(key,ratio))
	return place(node,area)

func picture(key:String,area:Rect2,stretch:=TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var node := TextureRect.new()
	node.texture = image(key)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = stretch
	return place(node,area)

# Nền giấy, khung, biển tiêu đề và dây treo của một bảng, nằm dưới mọi thứ có sẵn trong bảng. area là chỗ của khung.
# cord là chỗ của dây treo so với mép trái khung, bảng sát mép màn hình thì kéo vào.
func backdrop(window:Control,caption:String,area:Rect2,plate:=460.0,cord:=-14.0):
	var heading := Label.new()
	heading.text = caption
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	write(heading,TITLE,44,CREAM)
	var sign := Rect2(area.position+Vector2((area.size.x-plate)/2,-20),Vector2(plate,82))
	var paper := picture("chung/nen",area.grow_individual(-20,-24,-20,-20),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	paper.clip_contents = true
	var layers := [paper,panel("chung/khung",area,0.5),panel("chung/bien_tieu_de",sign),place(heading,sign),
		picture("chung/day_treo",Rect2(area.position+Vector2(cord,82),Vector2(46,168)))]
	for i in layers.size():
		window.add_child(layers[i])
		window.move_child(layers[i],i)

# Khung gỗ của một hộp hỏi và biển tiêu đề đè lên mép trên, đều nằm dưới mọi thứ có sẵn trong hộp. Trả về biển.
func dialog(frame:Panel,ratio:float,sign:Rect2) -> Panel:
	frame.add_theme_stylebox_override("panel",box("chung/khung_hop_thoai",ratio))
	var plate := panel("chung/bien_tieu_de",sign)
	frame.add_child(plate)
	frame.move_child(plate,0)
	return plate

# Biển dài theo tiêu đề, giữ nguyên tâm. Tiêu đề dài quá chỗ của nó thì chữ nhỏ dần.
func headline(plate:Panel,title:Label,least:float,points:int):
	plate.visible = not title.text.is_empty()
	var ends := plate.size.y*PLATE_ENDS
	var middle := plate.position.x+plate.size.x/2
	points = Fit.points(font(TITLE),title.text,Vector2(title.size.x-ends,INF),points,points/2,false)
	write(title,TITLE,points,CREAM)
	plate.size.x = maxf(least,font(TITLE).get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x+ends)
	plate.position.x = middle-plate.size.x/2

func rims() -> Array:
	return RIMS.map(func(key): return box(key,0.36))

# Thanh cuộn dọc hoặc ngang. Hình vẽ tràn ra hai bên, bề rộng của thanh giữ nguyên nên nội dung không bị dồn.
func scrollbar(bar:ScrollBar):
	var upright := bar is VScrollBar
	for row in [["scroll","chung/cuon_nen",6.0],["scroll_focus","chung/cuon_nen",6.0],["grabber","chung/cuon_num",16.0],
			["grabber_highlight","chung/cuon_num",16.0],["grabber_pressed","chung/cuon_num",16.0]]:
		var style:StyleBox = box(row[1],row[2]/piece(row[1]).cao)
		var spill:float = (row[2]-8)/2/style.ratio
		style.glow = [0,spill,0,spill]
		if upright:
			style.picture = upright_image(row[1])
			style.sides = [style.sides[1],style.sides[0],style.sides[3],style.sides[2]]
			style.glow = [spill,0,spill,0]
		style.set_content_margin_all(4)
		bar.add_theme_stylebox_override(row[0],style)

func upright_image(key:String) -> Texture2D:
	if not made.has(key+"|"):
		var turned := image(key).get_image()
		turned.clear_mipmaps()
		turned.rotate_90(CLOCKWISE)
		turned.generate_mipmaps()
		made[key+"|"] = ImageTexture.create_from_image(turned)
	return made[key+"|"]

static func place(node:Control,area:Rect2) -> Control:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = area.position
	node.size = area.size
	return node

func write(node:Control,key:String,points:int,color:=INK):
	var rich := node is RichTextLabel
	node.add_theme_font_override("normal_font" if rich else "font",font(key))
	node.add_theme_font_size_override("normal_font_size" if rich else "font_size",points)
	node.add_theme_color_override("default_color" if rich else "font_color",color)

# Nút có chữ. Co và sáng khi nhấn do button_audio.gd lo cho mọi nút, bị khóa thì đổi sang hình xám.
func button(node:Button,key:String,points:int,color:=CREAM):
	write(node,TITLE,points,color)
	for state in STATES:
		node.add_theme_stylebox_override(state,box(key))
		if state!="normal":
			node.add_theme_color_override("font_%s_color"%state,color)
	node.add_theme_stylebox_override("disabled",box("chung/nut_khoa"))
	node.add_theme_color_override("font_disabled_color",CREAM)
	node.add_theme_color_override("font_focus_color",color)
	node.add_theme_stylebox_override("focus",StyleBoxEmpty.new())

# Nút chỉ có hình, vẽ giữa vùng chạm với cỡ extent.
func symbol(node:Button,key:String,extent:float):
	node.text = ""
	node.flat = true
	node.icon = image(key)
	node.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_constant_override("icon_max_width",roundi(extent))
	node.add_theme_color_override("icon_disabled_color",Color(1,1,1,0.4))
	for state in STATES+["disabled","focus"]:
		node.add_theme_stylebox_override(state,StyleBoxEmpty.new())

# Màu server hoặc game chọn cho nền tối: giữ sắc, hạ độ sáng tới khi đọc được trên giấy. Vàng hạ sáng thì thành màu ô liu,
# nên đổi sang màu nhấn của bộ; cam thì thành nâu, nên cũng có màu riêng. Trắng là chữ thường.
static func shade(color:Color,yellow:=ACCENT) -> Color:
	if color.s>0.3 and color.h>0.1 and color.h<0.19:
		return yellow
	if color.s>0.3 and color.h>0.04 and color.h<=0.1:
		return EMBER
	if color.s<0.1 and color.v>0.9:
		return INK
	while contrast(color)<CONTRAST and color.v>0:
		color.v -= 0.02
	return color

static func contrast(color:Color,ground:=PAPER) -> float:
	var levels := [color,ground].map(func(tone): return tone.srgb_to_linear().get_luminance()+0.05)
	return levels.max()/levels.min()

static func on_paper(bbcode:String,yellow:=ACCENT) -> String:
	var result := ""
	var offset := 0
	for tag in tints.search_all(bbcode):
		result += bbcode.substr(offset,tag.get_start()-offset)+"[color=#%s]"%shade(Color.from_string(tag.get_string(1),INK),yellow).to_html()
		offset = tag.get_end()
	return result+bbcode.substr(offset)
