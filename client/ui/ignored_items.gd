extends Panel

# The reference client ships this component without a prefab or an entry point.
# No field in the pickup configuration stores these IDs.
var input := LineEdit.new()
var search := Button.new()
var close := Button.new()
var matches := ItemList.new()
var output := ItemList.new()
var add := Button.new()
var remove := Button.new()
var notice := Label.new()
var items := {}
var blocked := {}
var markup := RegEx.create_from_string("<[a-zA-Z/].*?>")

func _ready():
	hide()
	size = Vector2(780,470)
	search.text = "Tìm"
	close.text = "Đóng"
	add.text = "Thêm"
	remove.text = "Xóa"
	for row in [[input,15,15,460,46],[search,488,15,104,46],[close,650,15,112,46],
			[matches,15,78,304,318],[output,458,78,304,318],[add,335,150,106,48],
			[remove,335,226,106,48],[notice,15,405,750,50]]:
		add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	close.pressed.connect(hide)
	search.pressed.connect(find_items)
	matches.item_selected.connect(func(_index): add.disabled = false)
	output.item_selected.connect(func(_index): remove.disabled = false)
	add.pressed.connect(attempt.bind(matches))
	remove.pressed.connect(attempt.bind(output))

func open(definitions:Dictionary,ids:Array=[]):
	items = definitions
	blocked.clear()
	input.clear()
	matches.clear()
	output.clear()
	notice.text = ""
	add.disabled = true
	remove.disabled = true
	for id in ids:
		var item:Dictionary = items.get(str(id),{})
		if item:
			blocked[item.Name.to_lower()] = true
			output.set_item_metadata(output.add_item(item.Name),id)
	show()

func find_items():
	var token := markup.sub(input.text,"",true).strip_edges().replace("\t"," ").to_lower()
	while token.contains("  "):
		token = token.replace("  "," ")
	if token.is_empty():
		notice.text = "Nhập tên vật phẩm cần tìm!"
		return
	# Refresh clears the selection, but the add button keeps its last state
	# until the frame reopens. The original does not persist a changed list.
	matches.clear()
	var names := blocked.duplicate()
	for key in items:
		var item:Dictionary = items[key]
		if item.IsEquip:
			continue
		var normalized:String = item.Name.to_lower()
		if names.has(normalized) or not normalized.contains(token):
			continue
		names[normalized] = true
		matches.set_item_metadata(matches.add_item(item.Name),int(key))
		if matches.item_count==10:
			break
	notice.text = "" if matches.item_count else "Không tìm thấy kết quả!"

func attempt(list:ItemList):
	# Both original guards return early when a valid selection exists.
	if list.is_anything_selected():
		notice.text = "Chưa có vật phẩm nào được chọn!"
