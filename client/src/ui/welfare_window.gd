extends "prefab_view.gd"
# Khung bảng Phúc Lợi theo prefab UIWelfare: nền có tiêu đề, cột sáu tab và nút đóng. Nội dung từng tab do welfare.gd và
# các trang của nó vẽ, chỗ đặt lấy từ chính prefab qua arrange().

const CLOSE := "Frame/Button Close"
const TABS := "Frame/Tab Panel"
const HINT := "/UIActivityHint"

# Hình của bộ Thủy Mặc cả bảng này cần, xem kit.gd.
const Kit = preload("kit.gd")
const GIFT := "hoat-dong/bieu_ngu"
const ART := Kit.RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_chinh","chung/nut_nguy_hiem",
	"chung/nut_khoa","chung/tab_doc","chung/tab_doc_chon","chung/dong_ds","chung/khung_sang","chung/khung_hop_thoai","chung/duong_ke","chung/o_nhap_toi",
	"chung/o_dang_chon","chung/tien_do_khung","chung/tien_do_ruot","chung/cuon_nen","chung/cuon_num","chung/cham_do","chung/dong","chung/khoa","chung/dau_check",
	"hoat-dong/the_hang_vip","hoat-dong/ruong_mo","hoat-dong/ruong_qua","hoat-dong/lich","hoat-dong/hop_ngay","hoat-dong/dong_ho",
	"hoat-dong/len_cap","hoat-dong/qua_dao","hoat-dong/dau_da_nhan","hoat-dong/dau_chua_dat",GIFT]
const SHEET := "MainGame/Welfare/"
const LABELS := {"Btn_Uudainap":"Ưu đãi nạp","Btn_onlinengay":"Online ngày","Btn_Dangnhap":"Đăng nhập","btn_tichluy":"Tích lũy",
	"Btn_thuongcap":"Thưởng cấp","Btn_TheThang":"Thẻ tháng"}

# Gọi trước build(). Bộ hình thiếu món nào thì giữ hình của prefab.
func ink(next:Kit):
	if not next or not next.ready(ART):
		return
	kit = next
	skins = {"Frame":{},SHEET+"Btn_Close":{"piece":"chung/nut_dong"}}
	for key in LABELS:
		skins[SHEET+key] = {"piece":"chung/tab_doc","text":LABELS[key],"size":36}
		for suffix in ["_Active","_active"]:
			skins[SHEET+key+suffix] = {"piece":"chung/tab_doc_chon","text":LABELS[key],"tint":Kit.INK,"size":36}

# Màu đỏ để dành cho lời nhắc bấm nhận.
func tone(path:String,color:Color) -> Color:
	var result := super(path,color)
	return Kit.GOLD if kit and result==Kit.ACCENT else result

func decorate():
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.rule(at("Frame"),Rect2(430,90,20,760))
	kit.backdrop(at("Frame"),"Phúc Lợi",Rect2(74,-10,1486,914))

# Biểu ngữ đầu trang: hình có túi quà ở bên phải, lời mời là chữ thật. Đoạn giấy trống ở giữa giãn theo bề ngang.
func banner(node:TextureRect,lines:Array,picture:=""):
	for old in node.get_children():
		old.free()
	node.texture = null
	node.show()
	var paper:Panel = kit.panel(GIFT,Rect2(Vector2.ZERO,node.size))
	paper.get_theme_stylebox("panel").sides = [420,0,1000,0]
	node.add_child(paper)
	if picture:
		node.add_child(kit.picture(picture,Rect2(34,(node.size.y-126)/2,126,126)))
	for i in lines.size():
		var line := Label.new()
		line.text = lines[i]
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		kit.write(line,Kit.TITLE,40-6*i,[Kit.ACCENT,Kit.INK][i])
		node.add_child(Kit.place(line,Rect2((186 if picture else 100)+30*i,node.size.y/2-56+56*i,560,56)))

func build(panel:Dictionary) -> bool:
	if not super(panel) or not complete():
		return false
	if kit:
		decorate()
	return true

# Gói nội dung có thể đi trước hoặc sau client. Thiếu nút hoặc thiếu chỗ đặt của tab nào thì bên gọi giữ bảng cũ.
func complete() -> bool:
	var tabs:Array = specs.get(TABS,{}).get("tabs",[])
	return buttons.has(CLOSE) and tabs.size()==6 and tabs.all(func(tab):
		return buttons.has(tab.header) and specs.has(tab.header+HINT) and specs.has(tab.content))

func tab(index:int) -> Dictionary:
	return specs[TABS].tabs[index]

# Tên node con thứ index, cho các node cùng vai trò mà prefab đặt tên khác nhau ở từng tab.
func child(path:String,index:int) -> String:
	return "/"+str(specs[path].children[index].name)
