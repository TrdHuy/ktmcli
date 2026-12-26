extends "prefab_view.gd"
# Khung bảng Phúc Lợi theo prefab UIWelfare: nền có tiêu đề, cột sáu tab và nút đóng. Nội dung từng tab do welfare.gd và
# các trang của nó vẽ, chỗ đặt lấy từ chính prefab qua arrange().

const CLOSE := "Frame/Button Close"
const TABS := "Frame/Tab Panel"
const HINT := "/UIActivityHint"

func build(panel:Dictionary) -> bool:
	return super(panel) and complete()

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
