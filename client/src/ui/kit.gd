extends RefCounted
# Bộ hình Thủy Mặc (KiemTheMobile#315): chỗ duy nhất tra món theo "nhóm/tên" và biết cỡ, lề, quầng sáng, font, màu chữ của bộ.
# Màn muốn dùng thì hỏi ready() với mọi món nó cần. false thì giữ nguyên giao diện cũ của cả màn.
const InkBox = preload("ink_box.gd")
const Region = preload("recharge_card.gd")
const FACES := "chan-dung"
const SKILLS := "ky-nang"
const TITLE := "font/ChiTangBong-Title"                      # tiêu đề, nút
const TEXT := "font/ChiTangBong-Text"                        # nội dung, số
const INK := Color("23282d")                                 # chữ trên giấy
const CREAM := Color("f6e7c1")                               # chữ trên nền mực và nút màu
const EDGE := Color("14191c")                                # viền chữ trên cảnh game
const ACCENT := Color("a02a25")                              # chữ cần chú ý trên giấy
const PAPER := Color("e2d2c1")                               # chỗ sẫm nhất của giấy có chữ, để tính tương phản
const CONTRAST := 4.5
# Lỗ của khung tròn: đường kính theo bề ngang hình, rồi tâm theo hai cạnh hình.
const HOLES := {"hud/khung_chan_dung":Vector3(0.7,0.506,0.492),"hud/khung_muc_tieu":Vector3(0.69,0.498,0.522),
	"hud/vong_ky_nang":Vector3(0.84,0.497,0.508),"hud/vong_dang_chon":Vector3(0.71,0.503,0.512)}
const KIND := "ThuyMac"                                      # kiểu của các món trong theme()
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

# Ruột của một thanh, nằm lọt trong viền của thanh. full là bề ngang của cả thanh.
func filling(key:String,full:float,flipped:=false) -> StyleBox:
	var result := box(key)
	result.glow = [-16,-15,-16,-15]
	result.full = full
	result.flipped = flipped
	return result

func gauge(bar:ProgressBar,frame:String,key:String):
	bar.add_theme_stylebox_override("background",box(frame))
	bar.add_theme_stylebox_override("fill",filling(key,bar.size.x,bar.fill_mode==ProgressBar.FILL_END_TO_BEGIN))

# Chỗ của khung tròn để lỗ của nó vừa khít một đĩa hình tâm center, đường kính diameter.
func around(key:String,center:Vector2,diameter:float) -> Rect2:
	var hole:Vector3 = HOLES[key]
	var extent:Vector2 = image(key).get_size()*diameter/(image(key).get_width()*hole.x)
	return Rect2(center-extent*Vector2(hole.y,hole.z),extent)

# Các món này trong một Theme, cho module con không được biết file này: icon và stylebox cùng tên món, bỏ tên nhóm.
func theme(names:Array) -> Theme:
	var result := Theme.new()
	result.default_font = font(TEXT)
	result.set_font("font","Button",font(TITLE))
	result.set_color("muc",KIND,INK)
	result.set_color("kem",KIND,CREAM)
	for key in names:
		result.set_icon(key.get_slice("/",1),KIND,image(key))
		result.set_stylebox(key.get_slice("/",1),KIND,box(key))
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
func backdrop(window:Control,caption:String,area:Rect2,plate:=460.0):
	var heading := Label.new()
	heading.text = caption
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	write(heading,TITLE,44,CREAM)
	var sign := Rect2(area.position+Vector2((area.size.x-plate)/2,-20),Vector2(plate,82))
	var paper := picture("chung/nen",area.grow_individual(-20,-24,-20,-20),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	paper.clip_contents = true
	var layers := [paper,panel("chung/khung",area,0.5),panel("chung/bien_tieu_de",sign),place(heading,sign),
		picture("chung/day_treo",Rect2(area.position+Vector2(-14,82),Vector2(46,168)))]
	for i in layers.size():
		window.add_child(layers[i])
		window.move_child(layers[i],i)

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

# Chữ sáng viền tối nằm trên cảnh game hoặc trên hình. Dòng của font này cao hơn font cũ nên nới ô đều trên dưới, chữ không lệch.
func caption(label:Label,points:int,color:=CREAM,key:=TEXT):
	write(label,key,points,color)
	label.add_theme_constant_override("outline_size",6)
	label.add_theme_color_override("font_outline_color",EDGE)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var extra := maxf(0,font(key).get_height(points)-label.size.y)
	label.position.y -= extra/2+points*0.1                   # chữ của font này nằm thấp hơn giữa dòng
	label.size.y += extra

# Như caption() cho chỗ tự vẽ: một dòng chữ giữa bề ngang width, chân chữ ở left.y.
func inscribe(canvas:CanvasItem,text:String,left:Vector2,width:float,points:int,color:=CREAM):
	canvas.draw_string_outline(font(TITLE),left,text,HORIZONTAL_ALIGNMENT_CENTER,width,points,maxi(3,points/4),EDGE)
	canvas.draw_string(font(TITLE),left,text,HORIZONTAL_ALIGNMENT_CENTER,width,points,color)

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
# nên đổi sang màu nhấn của bộ.
static func shade(color:Color) -> Color:
	if color.s>0.3 and color.h>0.1 and color.h<0.19:
		return ACCENT
	while contrast(color)<CONTRAST and color.v>0:
		color.v -= 0.02
	return color

static func contrast(color:Color,ground:=PAPER) -> float:
	var levels := [color,ground].map(func(tone): return tone.srgb_to_linear().get_luminance()+0.05)
	return levels.max()/levels.min()

static func on_paper(bbcode:String) -> String:
	var result := ""
	var offset := 0
	for tag in tints.search_all(bbcode):
		result += bbcode.substr(offset,tag.get_start()-offset)+"[color=#%s]"%shade(Color.from_string(tag.get_string(1),INK)).to_html()
		offset = tag.get_end()
	return result+bbcode.substr(offset)
