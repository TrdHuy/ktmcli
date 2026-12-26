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

func build(panel:Dictionary) -> bool:
	return super(panel) and complete()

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
