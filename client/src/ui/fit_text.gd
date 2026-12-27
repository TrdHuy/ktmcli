extends RefCounted

# Player text must never lose its ending. A label keeps the reference size
# while the text fits its box, and shrinks for a longer one.
static func points(font:Font,text:String,area:Vector2,largest:int,smallest:=10,wrap:=true) -> int:
	for size in range(largest,smallest,-1):
		var room := area.x-overhang(font,size)
		var extent := font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,room if wrap else -1.0,size)
		if extent.x<=room and extent.y<=area.y:
			return size
	return smallest

# Font nghiêng của bộ Thủy Mặc (kit.gd) có nét cuối nhô ra ngoài bề ngang đo được, tính theo cỡ chữ.
const TAIL := &"tail"
static func overhang(font:Font,size:int) -> float:
	return font.get_meta(TAIL,0.0)*size

# Nét đậm cho font chỉ có một nét.
static func embolden(letters:Font) -> Font:
	var result := FontVariation.new()
	result.base_font = letters
	result.variation_embolden = 0.6
	if letters and letters.has_meta(TAIL):
		result.set_meta(TAIL,letters.get_meta(TAIL))
	return result

# For text drawn without a label. Short text stays on one line. A longer one shrinks, then takes a second line.
static func block(font:Font,text:String,area:Vector2,largest:int) -> Dictionary:
	var size := points(font,text,area,largest,roundi(largest*0.75),false)
	if font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>area.x:
		size = points(font,text,area,largest)
	return {"text":text,"points":size,"height":font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,area.x,size).y}

# Một tên trên biển có bốn góc hoa văn: vừa một dòng thì để một dòng, không thì ngắt làm hai. Dòng trên nằm giữa hai góc nên hẹp hơn dòng dưới.
# Chọn chỗ ngắt cho chữ to nhất.
static func plaque(font:Font,text:String,one:float,above:float,below:float,largest:int) -> Dictionary:
	var least := roundi(largest*0.75)
	var best := {"lines":[text],"points":points(font,text,Vector2(one,INF),largest,least,false)}
	if font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,best.points).x<=one:
		return best
	best.points = 0
	var words := text.split(" ",false)
	for i in range(1,words.size()):
		var lines := [" ".join(words.slice(0,i))," ".join(words.slice(i))]
		var size := mini(points(font,lines[0],Vector2(above,INF),least,1,false),points(font,lines[1],Vector2(below,INF),least,1,false))
		if size>best.points:
			best = {"lines":lines,"points":size}
	if best.points==0:                                       # một từ dài, không có chỗ ngắt
		best.points = points(font,text,Vector2(one,INF),least,1,false)
	return best

static func fit(label:Label,text:String,largest:int,smallest:=10):
	# A label grows with its text. Later texts must fit the box it started with.
	if not label.has_meta("fit_box"):
		label.set_meta("fit_box",label.size)
	var box:Vector2 = label.get_meta("fit_box")
	var font := label.get_theme_font("font")
	var wrap := box.y>=2*font.get_height(smallest)
	label.text = text
	label.clip_text = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD if wrap else TextServer.AUTOWRAP_OFF
	label.add_theme_constant_override("line_spacing",0)
	label.add_theme_font_size_override("font_size",points(font,text.to_upper() if label.uppercase else text,box,largest,smallest,wrap))
	label.size = box
