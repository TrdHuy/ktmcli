extends Control

var fields := Label.new()
var bars := []
var balance := Label.new()
var extra := ScrollContainer.new()
var entries := VBoxContainer.new()
var switch_tab := Button.new()
var repair := Button.new()
# Chế độ khán giả: không có nút sửa đồ.
var locked := false
var last_vitals := [null,null,null]
var last_energy := []
# Bảng dựng từ prefab (role_window.gd). Khi có, các Control ở đây bị ẩn và chỉ giữ trạng thái.
var window:Control
var descriptions := {}
var properties := {}
var tags := RegEx.create_from_string("<[a-zA-Z/].*?>")
var tokens := RegEx.create_from_string(":|\\{\\d+\\}")
const HEADERS := ["Sinh lực","Nội lực","Thể lực"]
const TITLES := ["Điểm còn lại","Sát thương","Chí mạng","Tốc độ chạy","Tốc độ đánh","Chính xác","Né tránh","Phòng thủ","Kháng độc","Kháng lôi","Kháng băng","Kháng hỏa"]

func _ready():
	size = Vector2(466,384)
	for i in 3:
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.0
		bar.size = Vector2(456,27)
		bar.position.y = i*30
		var fill := StyleBoxFlat.new()
		fill.bg_color = [Color("943139"),Color("294b95"),Color("2b6643")][i]
		bar.add_theme_stylebox_override("fill",fill)
		var caption := Label.new()
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.size = bar.size
		bar.add_child(caption)
		add_child(bar)
		bars.append(bar)
	balance.position = Vector2(0,92)
	add_child(balance)
	fields.position = Vector2(0,119)
	fields.add_theme_constant_override("line_spacing",3)
	add_child(fields)
	extra.size = Vector2(466,320)
	extra.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	entries.size_flags_horizontal = SIZE_EXPAND_FILL
	extra.add_child(entries)
	add_child(extra)
	switch_tab.position = Vector2(0,335)
	switch_tab.size = Vector2(286,48)
	# The reference exposes this button but has no registered repair handler.
	repair.position = Vector2(296,335)
	repair.size = Vector2(160,48)
	repair.text = "Sửa tất cả"
	add_child(repair)
	add_child(switch_tab)
	reset()

func reset():
	extra.hide()
	repair.visible = not locked
	last_energy.clear()
	last_vitals.fill(null)
	switch_tab.text = "Thuộc tính khác"
	for bar in bars:
		bar.show()
		bar.value = 0
		bar.get_child(0).text = ""
	fields.show()
	balance.show()
	balance.text = ""
	fields.text = ""
	if window:
		window.clear_stats()
	properties = {}
	descriptions = {}
	clear_entries()

func clear_entries():
	for child in entries.get_children():
		child.free()
	if window:
		window.clear_properties()
	extra.scroll_vertical = 0

func toggle():
	var details := not extra.visible
	for bar in bars:
		bar.visible = not details
	fields.visible = not details
	balance.visible = not details
	extra.visible = details
	repair.visible = not details and not locked
	switch_tab.text = "Thuộc tính" if details else "Thuộc tính khác"
	if details:
		build_entries()

func display(stats:Dictionary):
	properties = stats[17] if stats.get(17) is Dictionary else {}
	if extra.visible:
		return
	var lines := PackedStringArray()
	for i in range(0,TITLES.size(),2):
		lines.append("%s  %d     %s  %d"%[TITLES[i],stats[i+1],TITLES[i+1],stats[i+2]])
	fields.text = "\n".join(lines)
	if window:
		window.show_stats(stats)

func refresh(vitals:Dictionary,energy:Array,symbols:Dictionary):
	descriptions = symbols.get("ids",{})
	if extra.visible:
		return
	if energy.size()>=2 and last_energy!=energy:
		last_energy = energy.duplicate()
		balance.text = "Tinh lực  %d     Hoạt lực  %d"%[energy[1],energy[0]]
		if window:
			window.show_energy(energy[1],energy[0])
	if vitals.is_empty():
		return
	for i in 3:
		var limit:int = vitals.limits[i]
		var current:int = vitals.values[i]
		var state := Vector2i(current,limit)
		if limit>0 and state!=last_vitals[i]:
			last_vitals[i] = state
			bars[i].value = float(current)/limit
			bars[i].get_child(0).text = "%s   %d/%d"%[HEADERS[i],current,limit]
			if window:
				window.show_bar(i,current,limit)

func description(id:int) -> String:
	var record:Dictionary = descriptions.get(str(id),{})
	if record.is_empty():
		return "Symbol '%d' not found"%id
	var plain := tags.sub(record.Description,"",true)
	return preload("text_input.gd").trim(tokens.sub(plain,"",true))

func build_entries():
	# Unity clears on Awake only. Re-entering Attributes appends another set.
	for id in properties:
		var row := HBoxContainer.new()
		var title := Label.new()
		title.text = description(id)
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var value := Label.new()
		value.text = str(properties[id])
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.custom_minimum_size.x = 110
		row.add_child(title)
		row.add_child(value)
		entries.add_child(row)
		if window:
			window.add_property(title.text,value.text)
