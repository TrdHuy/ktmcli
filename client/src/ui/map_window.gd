extends "prefab_view.gd"
# Khung Bản Đồ theo prefab UILocalMap: tiêu đề, bốn tab, vùng nhập tọa độ, dòng vị trí. File này chỉ biết tên node và mẫu
# vẽ. Hình bản đồ và thao tác nằm ở local_map.gd, world_map.gd; danh sách bên phải ở locations.gd.

const Spans = preload("name_spans.gd")
const CLOSE := "Frame/Button Close"
const PLACE := "Frame/Location Text"
const TABS := "Frame/Tab Panel"
const PAGE := TABS+"/Tab Contents/Content - "
# Cùng thứ tự với tab của prefab.
enum Tab { LOCAL, WORLD, COLONY, CROSS }
const PAGES := [PAGE+"Local Map",PAGE+"World Map",PAGE+"Colony Map",PAGE+"CrossServer Map"]
const BOARD := "/Map Scroll View"
const INPUTS := PAGE+"Local Map/Input Position To Move Box/"
const FIELDS := [INPUTS+"Input Pos X/Text Area",INPUTS+"Input Pos Y/Text Area"]
const GO := INPUTS+"Button Goto Pos"
const LIST := "Frame/Scroll View"
const GROUP := LIST+"/Viewport/Content/Location Prefabs/Toggle"
const ENTRY := LIST+"/Viewport/Content/Location Prefabs/Toggle Item Prefab"
const ARROWS := ["MainGame/LocalMap/Right_Icon_Xuong","MainGame/LocalMap/Right_Icon_Len"]
const GUILDS := PAGE+"Colony Map/Right Panel/Guild Colony List/Scroll View"
# Mẫu các điểm trên bản đồ khu vực, theo nhãn của local_map.gd. Tâm của mẫu nằm đúng tọa độ của điểm.
const SPOTS := PAGE+"Local Map/Map Scroll View/Viewport/Content/Map Image/"
const MARKERS := {"NPC":SPOTS+"NPC Prefab","TrainArea":SPOTS+"Train Area Prefab","Zone":SPOTS+"Zone Prefab",
	"Teleport":SPOTS+"Teleport Prefab","TeamMember":SPOTS+"TeamMember Prefab","SpecialBoss":SPOTS+"Special Boss Prefab",
	"SpecialMonster":SPOTS+"Special Monster Prefab","DragonPillard":SPOTS+"DragonPillard Prefab"}
const LEADER := SPOTS+"Leader Icon"
const FLAG := SPOTS+"Destination Icon"
const PATH := SPOTS+"Path Line"
# UILocalMap.UpdateLeaderLocation
const NAME_COLOR := Color("00ff00")
const POINT_COLOR := Color("fcff2e")

# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd. Hình bản đồ và các điểm trên bản đồ không thuộc phần này.
const Kit = preload("kit.gd")
const ART := ["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/tab_ngang","chung/tab_ngang_chon",
	"chung/khung_sang","chung/dong_ds","chung/dong_ds_chon","chung/nut_nho","chung/mui_len","chung/mui_xuong","chung/o_nhap","chung/nut_chinh",
	"chung/nut_khoa","chung/nut_phu","chung/khung_hop_thoai","hoat-dong/bd_di_bo"]
const SHEET := "MainGame/LocalMap/"
var map_face:Font
const LABELS := {"HienTai":"Hiện Tại","TheGioi":"Thế Giới","LanhTho":"Lãnh Thổ","LienMayChu":"Liên Máy Chủ"}

# Gọi trước build(). Bộ hình thiếu món nào thì giữ hình của prefab.
func ink(next:Kit):
	if not next or not next.ready(ART):
		return
	kit = next
	skins = {"Frame":{},SHEET+"Close":{"piece":"chung/nut_dong"},SHEET+"Right_Btn":{"piece":"chung/nut_nho","ratio":0.45},
		SHEET+"Right_Btn_Active":{"piece":"chung/dong_ds_chon","ratio":0.5},SHEET+ARROWS[0].get_file():{"piece":"chung/mui_xuong"},
		SHEET+ARROWS[1].get_file():{"piece":"chung/mui_len"},SHEET+"Right_Icon_Boss":{"piece":"hoat-dong/bd_di_bo"},
		"MainGame/MainUI/Background_Chat":{"piece":"chung/o_nhap"},"MainGame/MainUI/Btn_ThongTin_ClassKhac":{"piece":"chung/nut_chinh"}}
	for key in LABELS:
		for state in ["","_Active"]:
			skins[SHEET+"Left_Btn_"+key+state] = {"piece":"chung/tab_ngang"+("_chon" if state else ""),"text":LABELS[key],"tint":Kit.INK,
				"size":25 if key=="LienMayChu" else 29}
	for page in PAGES.slice(1):
		skins[page+"/Right Panel"] = {"piece":"chung/khung_sang","ratio":0.4,"spread":[0,0,2,-12]}
	inks = {GO+"/Label":Kit.CREAM}

func decorate():
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.backdrop(at("Frame"),"Bản Đồ",Rect2(0,-6,1588,1015))
	for page in PAGES:                                       # viền ôm ngoài hình bản đồ
		var edge:Panel = kit.panel("chung/khung_sang",Rect2(at(page+BOARD).position,at(page+BOARD).size).grow(8),0.4)
		at(page).add_child(edge)
		at(page).move_child(edge,0)

# Danh sách bên phải và mũi tên của nó do locations.gd vẽ theo tên hình của prefab.
func box(key:String) -> StyleBox:
	return kit.box(skins[key].piece,skins[key].get("ratio",0.0)) if kit and skins.has(key) else super(key)

func sprite(key:String) -> Texture2D:
	return kit.image(skins[key].piece) if kit and skins.has(key) else super(key)

func build(panel:Dictionary) -> bool:
	map_face = panel.get("font")
	mixed = [PLACE]
	if not super(panel) or not complete():
		return false
	if kit:
		decorate()
	return true

# Thiếu một node cần dùng thì bên gọi giữ bảng cũ.
func complete() -> bool:
	var tabs:Array = specs.get(TABS,{}).get("tabs",[]).map(func(tab): return tab.content)
	var templates := MARKERS.values()+[LEADER,FLAG,PATH,GROUP+"/Background",GROUP+"/Label",GROUP+"/Icon",
		ENTRY+"/Icon",ENTRY+"/TextMeshPro Text"]
	return tabs==PAGES and PAGES.all(func(path): return nodes.has(path+BOARD)) \
		and [CLOSE,GO].all(func(path): return buttons.has(path)) and nodes.get(PLACE) is RichTextLabel \
		and FIELDS.all(func(path): return nodes.has(path) and specs.get(path+"/Placeholder",{}).has("text") and specs.get(path+"/Text",{}).has("text")) \
		and [LIST,GUILDS].all(func(path): return nodes.has(path)) and templates.all(func(path): return specs.has(path))

func tab_button(index:int) -> Button:
	return press(specs[TABS].tabs[index].header)

func show_place(title:String,cell:Vector2i):
	write_runs(PLACE,[[title,NAME_COLOR],[" (%d,%d)"%[cell.x,cell.y],POINT_COLOR]])
	fit(PLACE)

# Vùng của một node, tính trong khung đã phóng theo màn hình.
func area(path:String) -> Rect2:
	var corner := Vector2.ZERO
	var above := path
	while above:
		corner += at(above).position
		above = above.get_base_dir()
	return Rect2(corner*scale,at(path).size*scale)

# Vẽ một mẫu: hình rồi chữ căn giữa, tâm của mẫu nằm tại where. Trả về vùng chữ đã vẽ.
func mark(board:Control,tag:String,where:Vector2,title:String,factor:float) -> Rect2:
	var written := Rect2()
	var spec:Dictionary = specs[MARKERS[tag]]
	var center := Vector2(spec.rect[2],spec.rect[3])/2
	for part in spec.children:
		var rect := Rect2(part.rect[0],part.rect[1],part.rect[2],part.rect[3])
		rect = Rect2(where+(rect.position-center)*factor,rect.size*factor)
		if part.has("image"):
			board.draw_texture_rect(sprite(part.image.sprite),rect,false,shade(part.image.color))
		elif part.has("text"):
			written = label(board,part.text,Vector2(rect.get_center().x,rect.position.y),title,factor)
	return written

# Hình có chân nằm tại where, như vị trí người chơi và cờ đích.
func pin(board:Control,path:String,where:Vector2,factor:float):
	var spec:Dictionary = specs[path]
	var span := Vector2(spec.rect[2],spec.rect[3])*factor
	board.draw_texture_rect(sprite(spec.image.sprite),Rect2(where-Vector2(span.x/2,span.y),span),false,shade(spec.image.color))

func label(board:Control,text:Dictionary,top:Vector2,title:String,factor:float) -> Rect2:
	var own = [face,kit]                                     # tên trên bản đồ luôn theo font và cỡ của prefab
	face = map_face
	kit = null
	var font := font_of(text.get("style",[]))
	var points := letter_size(text)
	face = own[0]
	kit = own[1]
	if not font:
		font = ThemeDB.fallback_font
	var parts := Spans.read(title,shade(text.color))
	if "upper" in text.get("style",[]):
		for part in parts:
			part[0] = part[0].to_upper()
	var pixels := maxi(8,roundi(points*factor))
	Spans.draw(board,font,parts,top+Vector2(0,font.get_ascent(pixels)),pixels,maxi(2,roundi(pixels*RIM_SIZE)),RIM)
	var wide:float = parts.reduce(func(sum,part): return sum+font.get_string_size(part[0],HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x,0.0)
	return Rect2(top.x-wide/2,top.y,wide,font.get_height(pixels))
