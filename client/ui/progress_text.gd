extends ProgressBar

var suffix := "%"
var report := Label.new()
var custom_text:Variant = null

func _init():
	show_percentage = false
	step = 1
	report.mouse_filter = Control.MOUSE_FILTER_IGNORE
	report.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	report.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	report.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(report)
	value_changed.connect(update_text)
	force_update_text()

func _ready():
	force_update_text()

func set_progress(amount:int):
	value = amount
	# Range does not emit value_changed before entering the tree.
	if not is_node_ready():
		update_text(amount)

func update_text(amount:float):
	report.text = str(int(amount))+suffix if custom_text==null else str(custom_text)

func force_update_text():
	update_text(value)

func experience(current:int,threshold:int):
	min_value = 0
	if current==-1 or threshold<=0:
		max_value = 1
		value = 0
		custom_text = "N/A" if current==-1 else "Cấp tối đa"
	else:
		max_value = threshold
		value = current
		custom_text = "%d/%d"%[int(value),int(max_value)]
	force_update_text()
