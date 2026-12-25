extends "prefab_view.gd"
# Khung Bản Đồ theo prefab UILocalMap: tiêu đề, bốn tab, vùng nhập tọa độ, dòng vị trí. File này chỉ biết tên node và mẫu
# vẽ. Hình bản đồ và thao tác nằm ở local_map.gd, world_map.gd; danh sách bên phải ở locations.gd.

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

func build(panel:Dictionary) -> bool:
	mixed = [PLACE]
	if not super(panel) or not complete():
		return false
	for path in FIELDS:
		at(path+"/Placeholder").hide()
		at(path+"/Text").hide()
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

# Vùng của một node, tính trong khung đã phóng theo màn hình.
func area(path:String) -> Rect2:
	var corner := Vector2.ZERO
	var above := path
	while above:
		corner += at(above).position
		above = above.get_base_dir()
	return Rect2(corner*scale,at(path).size*scale)

# Đặt ô nhập có sẵn vào ô của prefab, chữ và gợi ý theo kiểu của prefab.
func seat_input(path:String,input:LineEdit):
	seat(path,input)
	var text:Dictionary = specs[path+"/Text"].text
	var hint:Dictionary = specs[path+"/Placeholder"].text
	for state in ["normal","focus","read_only"]:
		input.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	if face:
		input.add_theme_font_override("font",face)
	input.add_theme_font_size_override("font_size",letter_size(text))
	input.add_theme_color_override("font_color",shade(text.color))
	input.add_theme_color_override("caret_color",shade(text.color))
	input.add_theme_color_override("font_placeholder_color",shade(hint.color))
	input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	input.placeholder_text = hint.value

# Vẽ một mẫu: hình rồi chữ căn giữa, tâm của mẫu nằm tại where.
func stamp(board:Control,tag:String,where:Vector2,title:String,factor:float):
	var spec:Dictionary = specs[MARKERS[tag]]
	var center := Vector2(spec.rect[2],spec.rect[3])/2
	for part in spec.children:
		var rect := Rect2(part.rect[0],part.rect[1],part.rect[2],part.rect[3])
		rect = Rect2(where+(rect.position-center)*factor,rect.size*factor)
		if part.has("image"):
			board.draw_texture_rect(sprite(part.image.sprite),rect,false,shade(part.image.color))
		elif part.has("text"):
			label(board,part.text,Vector2(rect.get_center().x,rect.position.y),title,factor)

# Hình có chân nằm tại where, như vị trí người chơi và cờ đích.
func pin(board:Control,path:String,where:Vector2,factor:float):
	var spec:Dictionary = specs[path]
	var span := Vector2(spec.rect[2],spec.rect[3])*factor
	board.draw_texture_rect(sprite(spec.image.sprite),Rect2(where-Vector2(span.x/2,span.y),span),false,shade(spec.image.color))

func label(board:Control,text:Dictionary,top:Vector2,title:String,factor:float):
	var font := font_of(text.get("style",[]))
	if not font:
		font = ThemeDB.fallback_font
	if "upper" in text.get("style",[]):
		title = title.to_upper()
	var pixels := maxi(8,roundi(letter_size(text)*factor))
	var from := top+Vector2(-font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x/2,font.get_ascent(pixels))
	board.draw_string_outline(font,from,title,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,maxi(2,roundi(pixels*RIM_SIZE)),RIM)
	board.draw_string(font,from,title,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,shade(text.color))
