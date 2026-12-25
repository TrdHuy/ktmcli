extends "prefab_view.gd"
# Khung bảng Nhân Vật theo prefab UIRoleInfo: phần đầu bảng, cột trang bị và bốn tab. File này chỉ biết tên node và
# cách hiện dữ liệu. profile.gd nối nút bấm và đặt các phần có sẵn vào đúng vùng.

const HEAD := "Frame/Role Info/"
const GEAR := "Frame/Role Equip Info/Equip Info/"
const CLOSE := "Frame/Button Close"
const FACE := "Frame/Avarta Box"
const FACE_IMAGE := FACE+"/Avarta"
const RESERVE := GEAR+"Toggle Reserved Set"
const CHANGE := GEAR+"Button Change Set"
const MODEL := GEAR+"Role Preview Background/Role Preview"
const TABS := "Frame/Right Tab Panel"
const FIELDS := {
	"name":HEAD+"Role Name/Background/Name Text",
	"level":HEAD+"Role Level/Background/Level Text",
	"pk":HEAD+"Role PK Value/Background/PK Value Text",
	"wealth":HEAD+"Role Pelf Honor Point/Background/Pelf Honor Point Text",
	"school":HEAD+"Role Faction/Background/Faction Text",
	"element":HEAD+"Role Elemental/Background/Elemental Text",
	"prestige":HEAD+"Role Famous Point/Background/Famous Point Text",
	"honor":HEAD+"Role World Honor Point/Background/World Honor Point Text"}
# Tên node của nút tab trong prefab không khớp nội dung, nên tra tab theo vùng nội dung.
const PAGES := {
	"info":TABS+"/Contents/UIRoleInfo_Properties",
	"standing":TABS+"/Contents/UIRoleInfo_Reputes",
	"titles":TABS+"/Contents/UIRoleInfo_Titles",
	"details":TABS+"/Contents/UIRoleInfo_OtherAttributes"}
# Cùng thứ tự với POSITIONS của role_preview.gd, tức vị trí trang bị của máy chủ.
const SLOTS := ["Equip Hat","Equip Armor","Equip Belt","Equip Weapon","Equip Shoe","Equip Wristband","Equip Amulet",
	"Equip Ring","Equip Necklace","Equip Aromatic Handbag","Equip Horse","Equip Mask","Equip Book","Equip Trap",
	"Equip Five Element Seal","Equip Coat","Equip Heroic Seal"]
const LOCKED_SLOT := "Equip Unopened"
const SLOT_CAPTION := "/Item Type Text"
# Phần của ô vật phẩm do item_box.gd tự vẽ khi ô có đồ.
const SLOT_DATA := ["/Unbound Icon","/Lock Icon","/Item Icon","/Quantity Text","/Durability Text","/Duration Text",
	"/Item Used Successfully Effect"]

var page := ""

func build(panel:Dictionary) -> bool:
	if not super(panel) or not complete():
		return false
	for key in FIELDS:
		write(FIELDS[key],"")
	for slot in SLOTS+[LOCKED_SLOT]:
		for part in SLOT_DATA:
			if at(GEAR+slot+part):
				at(GEAR+slot+part).hide()
	for path in PAGES.values():
		for child in at(path).get_children():
			child.hide()
	open_page("info")
	return true

# Gói nội dung có thể đi trước hoặc sau client. Thiếu một node cần dùng thì bên gọi giữ bảng cũ.
func complete() -> bool:
	var texts := FIELDS.values()+SLOTS.map(func(slot): return GEAR+slot+SLOT_CAPTION)
	var areas := PAGES.values()+SLOTS.map(func(slot): return GEAR+slot)+[MODEL,FACE_IMAGE]
	var tabs:Array = specs.get(TABS,{}).get("tabs",[]).map(func(tab): return tab.content)
	return texts.all(func(path): return specs.get(path,{}).has("text")) and areas.all(func(path): return nodes.has(path)) \
		and [CLOSE,FACE,CHANGE,RESERVE].all(func(path): return buttons.has(path)) and specs[RESERVE].has("toggle") \
		and PAGES.values().all(func(path): return path in tabs)

func open_tab(path:String,index:int):
	super(path,index)
	page = str(PAGES.find_key(specs[path].tabs[index].content))

func open_page(key:String):
	for index in specs[TABS].tabs.size():
		if specs[TABS].tabs[index].content==PAGES[key]:
			open_tab(TABS,index)

func tab_button(key:String) -> Button:
	for tab in specs[TABS].tabs:
		if tab.content==PAGES[key]:
			return press(tab.header)
	return null

# UIRoleInfo.UpdateRoleData: Phái và Ngũ hành cùng đổi màu theo hệ, các ô khác giữ màu của prefab.
func show_role(card:Dictionary,state:Dictionary):
	write(FIELDS.name,card.name)
	write(FIELDS.level,str(card.level))
	write(FIELDS.school,card.school,card.color)
	write(FIELDS.element,card.element,card.color)
	write(FIELDS.wealth,str(state.wealth))
	write(FIELDS.prestige,str(state.prestige))
	write(FIELDS.honor,str(state.world))

func clear_role():
	for key in FIELDS:
		if key!="pk":
			write(FIELDS[key],"")

func show_face(texture:Texture2D):
	if texture:
		at(FACE_IMAGE).texture = texture
	else:
		show_sprite(FACE_IMAGE,specs[FACE_IMAGE].image.sprite)

func show_caption(slot:int,on:bool):
	at(GEAR+SLOTS[slot]+SLOT_CAPTION).visible = on
