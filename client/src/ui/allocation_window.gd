extends "prefab_view.gd"
# Bảng cộng điểm tiềm năng theo prefab UIRoleRemainPoint. File này chỉ biết tên node và cách hiện dữ liệu; điểm đang cộng,
# giữ nút và hỏi lại trước khi gửi nằm ở allocation.gd.

const BASE := "Frame/Base Attributes Box/"
# Cùng thứ tự với allocation.gd: Sức, Thân, Ngoại, Nội. Tên node của nút trừ Thân có dấu cách ở cuối trong prefab.
const VALUES := [BASE+"Str Box/Image/Str Text",BASE+"Dex Box/Image/Dex Text",BASE+"Sta Box/Image/Sta Text",BASE+"Int Box/Image/Int Text"]
const LESS := [BASE+"Str Box/Button Sub Str",BASE+"Dex Box/Button Sub Dex ",BASE+"Sta Box/Button Sub Sta",BASE+"Int Box/Button Sub Int"]
const MORE := [BASE+"Str Box/Button Add Str",BASE+"Dex Box/Button Add Dex",BASE+"Sta Box/Button Add Sta",BASE+"Int Box/Button Add Int"]
const LEFT := BASE+"Remain Point Box/Image/Remain Point Text"
const ACCEPT := "Frame/Button Accept"
const RESET := "Frame/Button Cancel"
const CLOSE := "Frame/Button Close"

# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const Kit = preload("kit.gd")
const ART := ["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_tru","chung/nut_them",
	"chung/o_nhap","chung/nut_chinh","chung/nut_phu","chung/nut_khoa"]
const SHEET := "MainGame/RoleInfo/"

# Gọi trước build(). Bộ hình thiếu món nào thì giữ hình của prefab.
func ink(next):
	if not next or not next.ready(ART):
		return
	kit = next
	skins = {"Frame":{},SHEET+"Btn_Close_CongDiem":{"piece":"chung/nut_dong","spread":[12,8,12,8]},SHEET+"Input_CongDiem":{"piece":"chung/o_nhap"}}
	for sign in [["Minus","chung/nut_tru"],["Plus","chung/nut_them"]]:
		for state in ["","_Active"]:                         # nút bị khóa đã mờ đi theo màu của prefab
			skins[SHEET+"Background_CongDiem_"+sign[0]+state] = {"piece":sign[1]}
	for row in [["Btn_Xacnhan","nut_chinh","Xác nhận"],["Btn_Xacnhan_Disable (3)","nut_khoa","Xác nhận"],
			["Btn_Huybo","nut_phu","Hủy bỏ"],["Btn_HuyBo_Disable (2)","nut_khoa","Hủy bỏ"]]:
		skins[SHEET+row[0]] = {"piece":"chung/"+row[1],"text":row[2],"tint":Kit.INK if row[1]=="nut_phu" else Kit.CREAM}

func build(panel:Dictionary) -> bool:
	if not super(panel) or not complete():
		return false
	if kit:
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		kit.backdrop(at("Frame"),"Phân Phối Tiềm Năng",Rect2(-16,0,721,706),540.0)
		if at("Frame/Title Text"):
			at("Frame/Title Text").hide()                    # tiêu đề đã nằm trên biển
	return true

# Gói nội dung có thể đi trước hoặc sau client. Thiếu một node cần dùng thì bên gọi giữ bảng cũ.
func complete() -> bool:
	return (VALUES+[LEFT]).all(func(path): return specs.get(path,{}).has("text")) \
		and (LESS+MORE+[ACCEPT,RESET,CLOSE]).all(func(path): return buttons.has(path))

func show_points(values:Array,left:int):
	for i in VALUES.size():
		write(VALUES[i],str(values[i]))
	write(LEFT,str(left))

# Chế độ khán giả: chỉ còn số và nút đóng.
func read_only():
	for path in LESS+MORE+[ACCEPT,RESET]:
		press(path).hide()
		at(path).hide()
