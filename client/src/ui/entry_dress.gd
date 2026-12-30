extends RefCounted
# Các màn trước khi vào game theo bộ Thủy Mặc (KiemTheMobile#315). account là module con nên không biết kit.gd: các món đi qua thuộc
# tính theme có sẵn của mọi Control. Thiếu một món thì các màn này giữ giao diện cũ. Nền màn nhân vật đã nằm trong gói intro.
const ART := ["chung/nut_chinh","chung/nut_phu","chung/nut_nguy_hiem","chung/nut_khoa","chung/o_nhap_toi","chung/o_tick","chung/o_tick_co",
	"chung/tab_doc","chung/tab_doc_chon","chung/khung_hop_thoai","chung/khung_menu","chung/bien_tieu_de","chung/nhan_nho","chung/dong_ds","hud/vong_dang_chon","vao-game/logo","vao-game/nen_dang_nhap",
	"vao-game/tai_khoan","vao-game/mat_khau","vao-game/email","vao-game/dien_thoai","vao-game/nut_quay_lai","vao-game/gioi_nam","vao-game/gioi_nu",
	"vao-game/o_ten","vao-game/the_nv","vao-game/the_nv_chon","vao-game/the_nv_moi"]

# Có đủ một nhóm thì màn đăng nhập có thêm nút của nhóm đó, thiếu thì thôi (KiemTheMobile#433): khung góc ngọc và thẻ vàng,
# con mắt hiện mật khẩu, hàng đăng nhập nhanh, ba nút bên phải.
const EYES := ["vao-game/mat_hien","vao-game/mat_an"]
const FRAME := ["vao-game/khung_dang_nhap","vao-game/the_ngang","vao-game/the_ngang_chon","vao-game/khung_tai_khoan"]
const SOCIAL := ["vao-game/dn_google","vao-game/dn_apple","vao-game/dn_facebook","vao-game/dn_tay_cam"]
const SIDE := ["vao-game/thoi_thong_bao","vao-game/thoi_ho_tro","vao-game/thoi_cai_dat"]

# Món của thẻ đăng nhập, màn hiện ngay khi mở app.
const FIRST := ["vao-game/nen_dang_nhap","vao-game/logo","vao-game/tai_khoan","vao-game/mat_khau","chung/nut_chinh","chung/nut_khoa","chung/nut_phu","chung/nhan_nho",
	"chung/o_nhap_toi","chung/o_tick","chung/o_tick_co"]

static func apply(view,kit,textures:Dictionary):
	view.cover.dress(kit)
	if view.form.theme or not kit.ready(ART):
		return
	var names := ART.duplicate()
	for group in [FRAME,EYES,SOCIAL,SIDE]:
		if kit.ready(group):
			names.append_array(group)
	var theme:Theme = kit.theme(names)
	theme.get_stylebox("khung_hop_thoai",kit.KIND).ratio = 0.6
	theme.get_stylebox("khung_menu",kit.KIND).ratio = 0.5
	if theme.has_stylebox("khung_dang_nhap",kit.KIND):
		theme.get_stylebox("khung_dang_nhap",kit.KIND).ratio = 0.6
		theme.get_stylebox("khung_tai_khoan",kit.KIND).ratio = 0.55
	theme.get_stylebox("tab_doc_chon",kit.KIND).sides = [110,95,110,95]   # lề gốc dài hơn cả thẻ thì hở một vạch ở giữa
	view.form.theme = theme
	view.quick.theme = theme
	view.access.theme = theme
	view.servers.theme = theme
	kit.caption(view.build,18)
	view.form.set_logo(kit.image("vao-game/logo"))
	textures.login_scene = kit.image("vao-game/nen_dang_nhap")
