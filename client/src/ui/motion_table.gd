extends RefCounted
# Thông số chuyển động anh Huy đã chốt trên trang thử (KiemTheMobile#416). Các bảng chép nguyên từ
# UI/ThuyMac/asset/chuyen-dong/chuyen-dong.json của repo Sketch, chỉ lấy phần client đang dùng. Đổi số thì sửa ở đó trước.
const TABLE := {
 "chung": {
  "nhan_ms": 70, "hoi_ms": 300, "quet_ms": 320, "loang_ms": 430,
  "co": 0.055, "co_toi_da_px": 14, "do_sang": 1.0, "cuong_do": 1.0,
  "am_khi_nha": false, "giam_chuyen_dong": false, "rung_ms": 12
 },
 "nut": {
  "ngoc":  {"mau": "#6fd6ad", "dam": 0.75, "cong": 1, "anh": "#ffe0a0", "sang": 0.95, "than": 0.22, "am": "jade_click"},
  "menu":  {"mau": "#8fdcc0", "dam": 0.55, "cong": 1, "anh": "#ffe2a6", "sang": 0.85, "than": 0.20, "am": "jade_click"},
  "giay":  {"mau": "#1b2529", "dam": 0.78, "cong": 0, "anh": "#fff4d6", "sang": 0.35, "than": 0.05, "am": "paper_touch"},
  "son":   {"mau": "#ffb08a", "dam": 0.60, "cong": 1, "anh": "#ffd79a", "sang": 0.90, "than": 0.20, "am": "jade_click"},
  "tab":   {"mau": "#1f2b30", "dam": 0.62, "cong": 0, "anh": "#ffe6b4", "sang": 0.60, "than": 0.12, "am": "paper_touch"},
  "bat":   {"mau": "#7fd8b4", "dam": 0.60, "cong": 1, "anh": "#ffd98c", "sang": 1.00, "than": 0.25, "am": "antique_metal"},
  "o":     {"mau": "#ffe2a0", "dam": 0.45, "cong": 1, "anh": "#ffe6ae", "sang": 1.00, "than": 0.30, "am": "antique_metal"},
  "loi":   {"mau": "#a3241c", "dam": 0.80, "cong": 0, "anh": "#000000", "sang": 0.00, "than": 0.00, "am": "wooden_knock"},
  "thuong":{"mau": "#ffdf96", "dam": 0.70, "cong": 1, "anh": "#fff0c4", "sang": 1.30, "than": 0.70, "am": "golden_shimmer"}
 },
 "ky_nang": {
  "co": 0.10, "khi_ms": 480, "chem_ms": 300, "loe_ms": 620, "loi_ms": 420,
  "mau": "#9ff2d2", "mau_danh": "#ffcf9a", "dam_danh": 0.3, "kim": "#ffde8c",
  "am_ra_chieu": "qi_release", "am_danh": "sword_whoosh", "am_hoi_xong": "energy_recharge", "am_loi": "wooden_knock"
 },
 "thanh": {"cho_ms": 260, "tut_ms": 420, "hoi_ms": 500, "nguy": 0.3, "nhip_ms": 1150},
 "hien": {
  "thong_bao": {"ms": 420, "quet": 1, "tan_ms": 320, "am": "brush_stroke"},
  "cua_so":    {"ms": 380, "quet": 0, "tan_ms": 200, "am": "silk_whoosh", "am_dong": "silk_whoosh"},
  "con_dau":   {"ms": 230, "dung_ms": 1500, "tan_ms": 380, "am": "seal_impact"}
 }
}
# Nhiệm vụ vừa đủ điều kiện trả. Trang thử không có ca này.
const FULFILLED := "jade_chime"
# Món của bộ hình -> loại nút, dáng, và "muon": nút đóng, hủy kêu lúc bấm xong chứ không kêu lúc chạm.
# Món không có ở đây thì button_audio.gd đoán: nút trong nhóm là tab, nút bật tắt là bat, còn lại là menu.
const PLAIN := {"loai":"menu","dang":"vuong","muon":false}
const PIECES := {
	"chung/nut_chinh":{"loai":"ngoc"},"chung/nut_phu":{"loai":"giay","muon":true},"chung/nut_nguy_hiem":{"loai":"son"},
	"chung/nut_dong":{"loai":"son","dang":"tron","muon":true},
	"chung/nut_cong":{"dang":"tron"},"chung/nut_them":{"dang":"tron"},"chung/nut_tru":{"dang":"tron"},
	"chung/nut_mui_ten_xuong":{"dang":"tron"},"hud/nut_thu_gon":{"dang":"tron"},"hud/nut_mo_rong":{"dang":"tron"},
	"chung/tab_ngang":{"loai":"tab"},"chung/tab_ngang_chon":{"loai":"tab"},"chung/tab_doc":{"loai":"tab"},"chung/tab_doc_chon":{"loai":"tab"},
	"hud/the_muc":{"loai":"tab"},"chung/dong_ds":{"loai":"giay"},"chung/dong_ds_chon":{"loai":"giay"},"chung/o_thuong":{"loai":"o"}}

# Ghi loại nút lên node theo món nó đang mặc.
static func mark(node:Control,key:String):
	if PIECES.has(key):
		var row:Dictionary = PLAIN.merged(PIECES[key],true)
		for name in row:
			node.set_meta(name,row[name])
