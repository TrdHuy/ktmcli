extends SceneTree

# Chạy test riêng của các module trong client/src và client/libs (docs/architecture.md §1, quy tắc 7).
# - tests/contract_test.gd: contract dùng được với một bản giả lập nhỏ. Luôn chạy.
# - tests/criteria_test.gd: tiêu chí xong của phần cài đặt. Chỉ chạy khi module.gd đã có hàm tạo make().
#   KTM_CRITERIA=1 buộc chạy, để xem module còn thiếu gì; khi đó module chưa có make() là lỗi.
# native/check_all_tests.sh gọi file này như mọi scripts/test_*.gd khác.

const ROOTS := ["res://src","res://libs"]
var failed := 0

func _initialize():
	start.call_deferred()

func find(folder:String,out:Array):
	for name in DirAccess.get_directories_at(folder):
		if name=="tests":
			out.append(folder)
		elif not name.begins_with("."):
			find(folder+"/"+name,out)

func report(name:String,problems):
	# null: test dừng giữa chừng vì lỗi script.
	if problems is Array and problems.is_empty():
		print("OK ",name)
		return
	failed += 1
	for text in (problems if problems is Array else ["test không chạy hết"]):
		printerr("SCRIPT ERROR: ",name,": ",text)

func start():
	var modules := []
	for folder in ROOTS:
		find(folder,modules)
	modules.sort()
	var pending := []
	for module in modules:
		var name:String = module.trim_prefix("res://")
		var door := load(module+"/module.gd") as Script
		var path:String = module+"/tests/contract_test.gd"
		if ResourceLoader.exists(path):
			var script := load(path) as Script
			report(name+" contract",script.new().run() if script and script.can_instantiate() else null)
		path = module+"/tests/criteria_test.gd"
		if not ResourceLoader.exists(path):
			continue
		var built:bool = door!=null and door.get_script_method_list().any(func(m): return m.name=="make")
		if built:
			var script := load(path) as Script
			report(name+" tiêu chí",await script.new().run(root) if script and script.can_instantiate() else null)
		elif OS.get_environment("KTM_CRITERIA")=="1":
			report(name+" tiêu chí",["module.gd chưa có make()"])
		else:
			pending.append(name)
	if pending:
		print("CHỜ CÀI ĐẶT ",", ".join(pending))
	if modules.is_empty():
		report("client",["không tìm thấy test nào của module"])
	# Node của tiêu chí dùng queue_free, chờ dọn xong rồi mới thoát.
	await process_frame
	await process_frame
	if not failed:
		print("PASS module contracts")
	quit(int(failed>0))
