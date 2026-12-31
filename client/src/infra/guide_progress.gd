# Tiến độ hướng dẫn người chơi mới của từng nhân vật, chỉ nhớ trên máy này (KiemTheMobile#437).
extends RefCounted

const PATH := "user://guide-progress.json"
const LIMIT := 262144
# Máy thử tạo nhiều nhân vật: quá số này thì quên người lâu nhất chưa lưu.
const KEPT := 100

var path := PATH
var rows := {}
var loaded := false

# Bản web: user:// xuống trình duyệt trễ hàng chục giây vì phải dò lại mọi file, tải lại trang sớm là mất.
# localStorage ghi xong ngay. Máy khác thì không có, dùng file.
var vault = Engine.get_singleton("JavaScriptBridge").get_interface("localStorage") if OS.has_feature("web") else null

# Nguồn nội dung và máy chủ đang vào: hai server có thể trùng mã nhân vật.
var realm := ""

func enter(origin:String,server:int):
	realm = "%s|%d"%[origin,server]

func read(role:int) -> Dictionary:
	load_once()
	return rows.get("%s:%d"%[realm,role],{})

func save(role:int,progress:Dictionary):
	load_once()
	var name := "%s:%d"%[realm,role]
	rows.erase(name)
	rows[name] = {"skipped":progress.skipped,"seen":progress.seen.duplicate()}
	while rows.size()>KEPT:
		rows.erase(rows.keys()[0])
	if vault:
		vault.setItem(path,JSON.stringify(rows))
		return
	# Ghi file tạm rồi đổi tên: tắt app giữa chừng vẫn còn bản trước.
	var file := FileAccess.open(path+".part",FileAccess.WRITE)
	if not file:
		push_warning("Không ghi được tiến độ hướng dẫn")
		return
	file.store_string(JSON.stringify(rows))
	file.close()
	if DirAccess.rename_absolute(path+".part",path)!=OK:
		push_warning("Không ghi được tiến độ hướng dẫn")

func load_once():
	if loaded:
		return
	loaded = true
	var text := stored()
	var parser := JSON.new()
	if not text or parser.parse(text)!=OK or not parser.data is Dictionary:
		return
	for name in parser.data:
		var row = parser.data[name]
		if row is Dictionary and row.get("skipped") is bool and row.get("seen") is Dictionary:
			# JSON chỉ có số thực.
			var seen := {}
			for id in row.seen:
				if row.seen[id] is float:
					seen[id] = int(row.seen[id])
			rows[name] = {"skipped":row.skipped,"seen":seen}

func stored() -> String:
	if vault:
		var kept = vault.getItem(path)
		return kept if kept is String and kept.length()<=LIMIT else ""
	var file := FileAccess.open(path,FileAccess.READ) if FileAccess.file_exists(path) else null
	return file.get_as_text() if file and file.get_length()<=LIMIT else ""
