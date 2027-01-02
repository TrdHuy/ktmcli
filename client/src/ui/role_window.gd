extends "prefab_view.gd"
# Bảng Nhân Vật theo prefab UIRoleInfo: phần đầu bảng, cột trang bị và bốn tab. File này chỉ biết tên node và cách hiện
# dữ liệu. Trạng thái nằm ở role_details.gd, standing.gd, titles.gd, profile_gear.gd; profile.gd nối nút bấm.

const Spans = preload("name_spans.gd")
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

# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd. SHADOWS là hình gợi ý của ô trống, cùng thứ tự với SLOTS.
const Kit = preload("kit.gd")
const SHADOWS := ["nhan-vat/tb_mu","nhan-vat/tb_ao","nhan-vat/tb_lung","nhan-vat/tb_vu_khi","nhan-vat/tb_giay","nhan-vat/tb_tay",
	"nhan-vat/tb_phu","nhan-vat/tb_nhan","nhan-vat/tb_lien","nhan-vat/tb_boi","nhan-vat/tb_ngua","nhan-vat/tb_mat_na",
	"nhan-vat/tb_mat_tich","nhan-vat/tb_tran","nhan-vat/tb_an","nhan-vat/tb_phi_phong","nhan-vat/tb_quan_an"]
const ART := Kit.RIMS+SHADOWS+["nhan-vat/tb_khoa","nhan-vat/san_khau","chung/nen","chung/khung","chung/bien_tieu_de",
	"chung/day_treo","chung/nut_dong","chung/nut_cong","chung/nut_chinh","chung/nut_phu","chung/dong_ds","chung/dong_ds_chon",
	"chung/dau_muc","chung/duong_ke","chung/khung_noi_dung","hud/khung_chan_dung","hud/thanh_khung","hud/ruot_mau","hud/ruot_noi",
	"hud/ruot_the","hud/the_muc","hud/the_muc_chon"]
const SHEET := "MainGame/RoleInfo/"
const LEAF := 32
const LIFT := 4
var page := ""

# Gọi trước build(). Bộ hình thiếu món nào thì giữ hình của prefab.
func ink(next):
	if not next or not next.ready(ART):
		return
	kit = next
	skins = {"MainGame/ItemBox/Left_Item":{"piece":"chung/o_thuong","ratio":0.36},
		"MainGame/ItemBox/Item_Khoa2":{"piece":"nhan-vat/tb_khoa","spread":[12,6,12,6]},
		"MainGame/MainUI/Line_Infor":{"piece":"chung/duong_ke","spread":[0,6,0,6]},
		"Frame":{},FACE:{},INFO+"Properties":{},INFO+"Base Attributes":{},
		INFO+"Remain Point Box":{"piece":"chung/dong_ds"},
		REPUTES+"/Category Prefab":{"piece":"chung/dau_muc","spread":[0,0,-240,0]},
		TITLE:{"piece":"chung/dong_ds"},TITLE+"/Background":{"piece":"chung/dong_ds_chon"},
		PAGES.titles+"/Title Bar":{"piece":"chung/dau_muc"},PAGES.titles+"/Scroll View":{},
		PAGES.titles+"/Title Description Box":{"piece":"chung/khung_noi_dung","ratio":0.5}}
	for name in ["Background_right_top1","Background_left_class","Input_Top_Chiso","Icon_thanh"]:
		skins[SHEET+name] = {}
	for pair in [["Btn_Close","chung/nut_dong"],["Btn_Plus","chung/nut_cong"],["Background_Right_Bg","hud/thanh_khung"]]:
		skins[SHEET+pair[0]] = {"piece":pair[1]}
	for pair in [["HP","hud/ruot_mau"],["Mana","hud/ruot_noi"],["Theluc","hud/ruot_the"]]:
		skins[SHEET+"Background_Right_Bg_"+pair[0]] = {"piece":pair[1],"frame":"hud/thanh_khung","full":527.0,"spread":[3,4.25,3,4.25]}    # prefab đặt ruột lọt trong khung, ở đây tính theo cả khung
	for pair in [["NhanVat","Nhân\nVật"],["DanhVong","Danh\nVọng"],["DanhHieu","Danh\nHiệu"],["ThuocTinh","Thuộc\nTính"]]:
		skins[SHEET+"Btn_"+pair[0]] = {"piece":"hud/the_muc","ratio":0.5,"text":pair[1]}
		skins[SHEET+"Btn_%s_%sctive"%[pair[0],"Â" if pair[0]=="NhanVat" else "A"]] = {"piece":"hud/the_muc_chon","ratio":0.5,"text":pair[1],"tint":Kit.INK}
	for row in [["Btn_DuPhong","nut_phu","Dự phòng"],["Btn_DuPhong_Active (2)","nut_chinh","Dự phòng"],
			["Btn_DoiTrangBi","nut_phu","Đổi trang bị"],["Btn_Xacnhan","nut_chinh","Xác nhận"],["Btn_SuaToanBo (4)","nut_phu","Sửa toàn bộ"]]:
		skins[SHEET+row[0]] = {"piece":"chung/"+row[1],"text":row[2],"size":29 if row[2].length()<10 else 23,"tint":Kit.INK if row[1]=="nut_phu" else Kit.CREAM}
	for path in STATS.slice(1)+[ENERGY,POTENTIAL]:           # cả hàng chung một nền, tên bên trái và số bên phải
		skins[path.get_base_dir().get_base_dir()] = {"piece":"chung/dong_ds","spread":[20,0,0,0]}
	for path in BAR_TEXTS+[CAMP+"/Toggle Name Text",PAGES.titles+"/Title Bar/Label Title Name"]:
		inks[path] = Kit.CREAM

# Phần không có sẵn node trong prefab: nền giấy, khung chân dung, sân khấu, hình gợi ý của ô trống.
func decorate():
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.backdrop(at("Frame"),"Nhân Vật",Rect2(0,30,1588,1050))
	# Chữ tránh lá tre ở đầu dòng, và nhích lên vì font của bộ nằm thấp trong ô.
	for path in STATS.slice(1)+[ENERGY,POTENTIAL]:
		nudge(path.get_base_dir().get_base_dir()+"/Label",LEAF if path in STATS else 0)
		nudge(path,0)
	nudge(INFO+"Remain Point Box/Label",LEAF-8)
	nudge(STATS[0],LEAF-8)
	at(FACE).add_child(kit.picture("hud/khung_chan_dung",Rect2(-18,-15,134,131)))
	var stage:TextureRect = kit.picture("nhan-vat/san_khau",Rect2(0,-14,specs[MODEL].rect[2],specs[MODEL].rect[3]),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	at(MODEL).add_sibling(stage)
	at(MODEL).move_to_front()
	for i in SLOTS.size():
		var caption := at(GEAR+SLOTS[i]+SLOT_CAPTION)
		caption.text = ""
		var shadow:TextureRect = kit.picture(SHADOWS[i],Rect2(20,-15,80,80))
		shadow.modulate.a = 0.5
		caption.add_child(shadow)

func nudge(path:String,aside:int):
	if at(path):
		at(path).position += Vector2(aside,-LIFT)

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
	if kit:
		decorate()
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
	write(FIELDS.name,Spans.plain(card.name))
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
		if kit:                                              # font của bộ to hơn, thu lại để tên vẫn nằm một dòng
			var name_text:Label = at(row+"/Title Text")
			var points:int = Kit.Fit.points(face,title.name,Vector2(specs[TITLE+"/Title Text"].rect[2]-8,60),name_text.get_theme_font_size("font_size"),20)
			name_text.add_theme_font_size_override("font_size",points)
		at(row+"/Mark Current Title").visible = title.current
		raise(row)
		found.append(press(row))
	return found

func show_title(index:int,about:String,confirm:Dictionary):
	var known:Array = rows.get(TITLES,[])
	if index>=0 and index<known.size():
		press(known[index]).button_pressed = true
	write(ABOUT,about)
	at(CHOICE).visible = true
	at(CONFIRM).visible = confirm.shown
	enable(CONFIRM,confirm.enabled)

# UIRoleInfo_AttributesTab.Build: mỗi lần mở lại tab thì thêm một lượt dòng.
func add_property(title:String,value:String):
	var row := add(PROPERTY)
	write(row+"/Property Name Text",title)
	write(row+"/Property Value Text",value)

func clear_properties():
	clear(PROPERTIES)
