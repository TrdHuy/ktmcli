# Một lệnh game muốn gửi server. SENDS ghi trường bắt buộc; mỗi op phải có trong bảng lệnh của infra
# (test src/tests kiểm).
const SENDS := {
	"motion": ["direction"], "location": ["point"], "travel": ["goal","item","use_npc"],
	"portal": ["map","key","x","y"], "mount": [],
	"cast": ["skill","direction","target","point"], "sit": ["point","direction"], "toggle_aura": [],
	"fight": ["role","confirmed"],
	"use_items": ["ids"], "bag_modify": ["action","item"], "sell": ["label"], "sort_bag": [],
	"take": ["take","goods"], "collect": ["collect"], "forge": ["command"], "submission": ["command"],
	"craft": ["id","profession"],
	"stall": ["action"], "team": ["action","other"],
	"profile": [], "distribute": ["route","changes"], "hotkey": [], "save_auto": ["values"], "save_settings": ["text"],
	"talk": ["npc"], "abandon": ["db","id"], "shells": ["action"], "draw": ["action"],
	"dojo": ["action","faction","route"],
	# Không gửi server: infra ghi tiến độ hướng dẫn của nhân vật đang chơi vào máy
	"save_guide": ["skipped","seen"],
}

var op := ""
var data := {}
