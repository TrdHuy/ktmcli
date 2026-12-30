extends RefCounted
# Các màn trước khi vào game theo bộ Thủy Mặc (KiemTheMobile#315). account là module con nên không biết kit.gd: các món đi qua thuộc
# tính theme có sẵn của mọi Control. Thiếu một món thì các màn này giữ giao diện cũ. Nền màn nhân vật đã nằm trong gói intro.
const ART := ["chung/nut_chinh","chung/nut_phu","chung/nut_nguy_hiem","chung/nut_khoa","chung/o_nhap_toi","chung/o_tick","chung/o_tick_co",
	"chung/tab_doc","chung/tab_doc_chon","chung/khung_hop_thoai","chung/khung_menu","chung/bien_tieu_de","chung/nhan_nho","chung/dong_ds","hud/vong_dang_chon","vao-game/logo","vao-game/nen_dang_nhap",
	"vao-game/tai_khoan","vao-game/mat_khau","vao-game/email","vao-game/dien_thoai","vao-game/nut_quay_lai","vao-game/gioi_nam","vao-game/gioi_nu",
	"vao-game/o_ten","vao-game/the_nv","vao-game/the_nv_chon","vao-game/the_nv_moi"]

# Có thì ô mật khẩu có con mắt để hiện chữ, thiếu thì thôi (KiemTheMobile#433).
const EYES := ["vao-game/mat_hien","vao-game/mat_an"]

# Món của thẻ đăng nhập, màn hiện ngay khi mở app.
const FIRST := ["vao-game/nen_dang_nhap","vao-game/logo","vao-game/tai_khoan","vao-game/mat_khau","chung/nut_chinh","chung/nut_khoa","chung/nut_phu","chung/nhan_nho",
	"chung/o_nhap_toi","chung/o_tick","chung/o_tick_co"]

static func apply(view,kit,textures:Dictionary):
	view.cover.dress(kit)
	if view.form.theme or not kit.ready(ART):
		return
	var theme:Theme = kit.theme(ART+(EYES if kit.ready(EYES) else []))
	theme.get_stylebox("khung_hop_thoai",kit.KIND).ratio = 0.6
	theme.get_stylebox("khung_menu",kit.KIND).ratio = 0.5
	theme.get_stylebox("tab_doc_chon",kit.KIND).sides = [110,95,110,95]   # lề gốc dài hơn cả thẻ thì hở một vạch ở giữa
	view.form.theme = theme
	view.access.theme = theme
	view.servers.theme = theme
	kit.caption(view.build,18)
	view.form.set_logo(kit.image("vao-game/logo"))
	textures.login_scene = kit.image("vao-game/nen_dang_nhap")
