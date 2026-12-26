extends "prefab_view.gd"
# Bảng Nhân Vật theo prefab UIRoleInfo: phần đầu bảng, cột trang bị và bốn tab. File này chỉ biết tên node và cách hiện
# dữ liệu. Trạng thái nằm ở role_details.gd, standing.gd, titles.gd, profile_gear.gd; profile.gd nối nút bấm.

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
# Tab Nhân Vật. STATS theo thứ tự trường của gói 50001, bắt đầu từ trường 1.
const INFO := PAGES.info+"/"
const PLUS := INFO+"Remain Point Box/Button Open Role Remain Point Frame"
const STATS := [INFO+"Remain Point Box/Remain Point Text",
	INFO+"Properties/Left Side/Damage Box/Image/Damage Text",
	INFO+"Properties/Left Side/Crit Atk Box/Image/Crit Atk Text",
	INFO+"Properties/Left Side/Move Speed Box/Image/Move Speed Text",
	INFO+"Properties/Left Side/Atk Speed Box/Image/Atk Speed Text",
	INFO+"Properties/Left Side/Hit Box/Image/Hit Text",
	INFO+"Properties/Left Side/Dodge Box/Image/Dodge Text",
	INFO+"Properties/Right Side/Physical Def Box/Image/Physical Def Text",
	INFO+"Properties/Right Side/Poison Res Box/Image/Poison Res Text",
	INFO+"Properties/Right Side/Lightning Res Box/Image/Lightning Res Text",
	INFO+"Properties/Right Side/Ice Res Box/Image/Ice Res Text",
	INFO+"Properties/Right Side/Fire Res Box/Image/Fire Res Text"]
const BARS := [INFO+"Base Attributes/HP Box/HP Bar",INFO+"Base Attributes/MP Box/MP Bar",
	INFO+"Base Attributes/Vitality Box/Vitality Bar"]
const BAR_TEXTS := [BARS[0]+"/HP Text",BARS[1]+"/MP Text",BARS[2]+"/Vitality Text"]
const ENERGY := INFO+"Base Attributes/Energy and Potential Box/Energy Box/Input Background/Energy Text"
const POTENTIAL := INFO+"Base Attributes/Energy and Potential Box/Potential Box/Input Background/Potential Text"
# Ba tab còn lại, mỗi tab có một danh sách cuộn với dòng mẫu.
const REPUTES := PAGES.standing+"/Scroll View/Viewport/Content"
const CAMP := REPUTES+"/Category Prefab"
const REPUTE := REPUTES+"/Repute Prefab"
const TITLES := PAGES.titles+"/Scroll View/Viewport/Content"
const TITLE := TITLES+"/Toggle Item - Prefab"
const ABOUT := PAGES.titles+"/Title Description Box/Description Text"
const CHOICE := PAGES.titles+"/Title Description Box/Select As Current Title Box"
const CONFIRM := CHOICE+"/Button Select As Current Title"
const PROPERTIES := PAGES.details+"/Scroll View/Viewport/Content"
const PROPERTY := PROPERTIES+"/Property Box Prefab"
const ROW_TEXTS := [CAMP+"/Toggle Name Text",REPUTE+"/Repute Name Text",REPUTE+"/Repute Level Text",
	REPUTE+"/Repute Exp Text",TITLE+"/Title Text",TITLE+"/Mark Current Title",PROPERTY+"/Property Name Text",
	PROPERTY+"/Property Value Text"]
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
	clear_stats()
	write(ABOUT,"")
	open_page("info")
	return true

# Gói nội dung có thể đi trước hoặc sau client. Thiếu một node cần dùng thì bên gọi giữ bảng cũ.
func complete() -> bool:
	var words := FIELDS.values()+SLOTS.map(func(slot): return GEAR+slot+SLOT_CAPTION)+STATS+BAR_TEXTS+ROW_TEXTS \
		+[ENERGY,POTENTIAL,ABOUT]
	var areas := PAGES.values()+SLOTS.map(func(slot): return GEAR+slot)+[MODEL,FACE_IMAGE,CHOICE]
	var tabs:Array = specs.get(TABS,{}).get("tabs",[]).map(func(tab): return tab.content)
	return words.all(func(path): return specs.get(path,{}).has("text")) and areas.all(func(path): return nodes.has(path)) \
		and [CLOSE,FACE,CHANGE,RESERVE,PLUS,CONFIRM,TITLE].all(func(path): return buttons.has(path)) \
		and [RESERVE,TITLE].all(func(path): return specs[path].has("toggle")) \
		and BARS.all(func(path): return specs.get(path,{}).has("slider")) \
		and [REPUTES,TITLES,PROPERTIES].all(func(path): return scrolls.has(path)) \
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

# UIRoleInfo_PropertiesTab: Tiềm năng, 11 chỉ số, ba thanh và Tinh lực, Hoạt lực.
func show_stats(stats:Dictionary):
	for i in STATS.size():
		write(STATS[i],str(stats[i+1]))

func show_bar(index:int,current:int,limit:int):
	write(BAR_TEXTS[index],"%d/%d"%[current,limit])
	fill(BARS[index],float(current)/limit)

func show_energy(energy:int,potential:int):
	write(ENERGY,str(energy))
	write(POTENTIAL,str(potential))

func clear_stats():
	for path in STATS+BAR_TEXTS+[ENERGY,POTENTIAL]:
		write(path,"")
	for path in BARS:
		fill(path,0)

# UIRoleInfo_ReputesTab: mỗi nhóm một dòng, dưới là các danh vọng đang có. Unity không thu gọn nhóm.
# groups: [{"name", "rows": [{"name","level","progress"}]}]
func show_reputes(groups:Array):
	clear(REPUTES)
	for group in groups:
		write(add(CAMP)+"/Toggle Name Text",group.name)
		for entry in group.rows:
			var row := add(REPUTE)
			write(row+"/Repute Name Text",entry.name)
			write(row+"/Repute Level Text",str(entry.level))
			write(row+"/Repute Exp Text",entry.progress)

# UIRoleInfo_TitlesTab. titles: [{"name","current"}]. Trả về nút của từng dòng để bên gọi nối vào việc chọn.
func show_titles(titles:Array) -> Array:
	clear(TITLES)
	var found := []
	for title in titles:
		var row := add(TITLE)
		write(row+"/Title Text",title.name)
		at(row+"/Mark Current Title").visible = title.current
		raise(row)
		found.append(press(row))
	return found

func show_title(index:int,about:String,confirm:Dictionary):
	var known:Array = rows.get(TITLES,[])
	if index>=0 and index<known.size():
		press(known[index]).button_pressed = true
	write(ABOUT,about)
	at(CHOICE).visible = not confirm.locked
	at(CONFIRM).visible = confirm.shown
	enable(CONFIRM,confirm.enabled)

# UIRoleInfo_AttributesTab.Build: mỗi lần mở lại tab thì thêm một lượt dòng.
func add_property(title:String,value:String):
	var row := add(PROPERTY)
	write(row+"/Property Name Text",title)
	write(row+"/Property Value Text",value)

func clear_properties():
	clear(PROPERTIES)
