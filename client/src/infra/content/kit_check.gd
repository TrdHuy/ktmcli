extends "background_jobs.gd".Job
# Kiểm SHA rồi đọc bảng món của các gói hình ở luồng nền: băm 40 MB trên luồng chính làm màn đọc dữ liệu đứng lại.
const Bundle = preload("bundle_index.gd")
const Kit = preload("interface_kit.gd")
var files := {}                                              # tên nhóm -> đường dẫn
var items := {}                                              # tên nhóm -> gói trong ui.json. Nhóm không có ở đây thì vừa kiểm lúc tải xong
var rows := {}                                               # tên nhóm -> món. Nhóm có gói hỏng thì vắng

func execute():
	for group in files:
		if not items.has(group) or Bundle.matches(files[group],items[group].sha256,int(items[group].size)):
			rows.merge(Kit.read({group:files[group]}))
