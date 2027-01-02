extends RefCounted
# Màn chính theo bộ Thủy Mặc (KiemTheMobile#315). Mọi mảnh của màn đổi cùng lúc: thiếu một món thì cả màn giữ giao diện cũ.

# Tên hình cũ -> món cùng vai trò. Nơi vẽ vẫn tra textures theo tên cũ nên không phải đổi gì.
const SWAPS := {"Avarta_Class":"hud/khung_chan_dung","Background_Level":"hud/huy_hieu_cap","Joytick":"hud/can_nen","Joytick_Click":"hud/can_num",
	"Btn_Support_KhinhCong":"hud/nut_khinh_cong","Btn_Support_Thien":"hud/nut_ngoi","btn_dung":"hud/nut_khoa_di_chuyen","btn_dung_active":"hud/nut_khoa_di_chuyen",
	"Btn_gan":"hud/nut_gan","Icon_chat":"hud/nut_chat","btn_auto":"hud/nut_auto","Brn_ngua2":"hud/nut_len_ngua","bottom_base":"hud/cn_menu","bottom_toggle":"hud/cn_menu",
	"cham":"chung/cham_do","Bottom_Icon_NhanVat":"hud/menu_nhan_vat","Bottom_Icon_TuiDo":"hud/menu_tui_do","Bottom_Icon_KyNang":"hud/menu_ky_nang",
	"Bottom_Icon_KyNangSong":"hud/menu_ky_nang_song","Bottom_Icon_BangHoi":"hud/menu_bang_hoi","Bottom_Icon_GiaToc":"hud/menu_gia_toc","Bottom_Icon_HaoHuu":"hud/menu_hao_huu",
	"Bottom_Icon_NhiemVu":"hud/menu_nhiem_vu","Bottom_Icon_TimNguoiChoi_2":"hud/menu_tim_nguoi_choi","Bottom_Icon_HopThu":"hud/menu_hop_thu","Bottom_Icon_CaiDat":"hud/menu_cai_dat",
	"PK_HoaBinh":"hud/pk_luyen_cong","PK_ToDoi":"hud/pk_to_doi","Pk_Bang":"hud/pk_bang_hoi","Pk_TatCa":"hud/pk_do_sat","Pk_ThienAc":"hud/pk_thien_ac","Pk_Custom":"hud/pk_server"}

static func parts(view) -> Array:
	return [view.hud,view.hud.popup,view.hud.skill_bar,view.radar,view.top_functions,view.team.mini,view.chat.preview,
		view.monster_face,view.nearby.target,view.profile.modes,view.auto_panel.launch,view.quick_items,view.board,view.board.streak,view.stall_labels,view.npc_talk]

static func art(view) -> Array:
	var result := SWAPS.values()+["chung/nhan_nho","chung/nut_khoa"]
	for piece in parts(view):
		result.append_array(piece.ART)
	return result

static func apply(view,kit,textures:Dictionary):
	if view.hud.kit or not kit.ready(art(view)):
		return
	for key in SWAPS:
		textures[key] = kit.image(SWAPS[key])
	for piece in [view.hud,view.hud.skill_bar]:
		piece.clicks = view.clicks
	for piece in parts(view)+[view.bottom,view.hud.strip]:         # hai mảnh này không có món riêng
		piece.dress(kit)
	kit.hush(view.profile.fold)
	view.profile.arrow.texture = kit.image("hud/nut_thu_gon")    # mini_team.gd đã khai món này
	var bar = view.bottom
	for row in [[bar.jump,"ngoc","tron"],[bar.setup,"menu","tron"],[view.auto_panel.launch,"bat","thoi"],[view.mount,"ngoc","thoi"],[bar.lock_move,"bat","thoi"],[bar.sit,"menu","thoi"],[bar.quick.friends,"menu","tron"],
			[bar.quick.guild,"menu","tron"],[bar.toggle,"menu","tron"],[view.nearby.launch,"menu","thoi"],[view.chat.preview.launcher,"menu","thoi"],
			[view.profile.portrait_hit,"menu","tron"],[view.profile.fold,"menu","tron"]]:
		row[0].set_meta("loai",row[1])                       # loại và dáng của nút, xem motion_table.gd
		row[0].set_meta("dang",row[2])
	kit.button(view.team.launcher,"chung/nhan_nho",30)
	for state in kit.STATES:
		view.team.launcher.get_theme_stylebox(state).spread = [0,-12,0,-12]
