extends ProgressBar

var suffix := "%"
var report := Label.new()
enum Format { SUFFIX, EXPERIENCE, MAX_LEVEL, UNAVAILABLE }
var format := Format.SUFFIX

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

func set_progress(amount:int):
	value = amount
	# Before startup the label receives the raw argument. Later updates
	# use the clamped range value, including an explicit refresh.
	if not is_node_ready():
		update_text(amount)

func update_text(amount:float):
	match format:
		Format.EXPERIENCE:
			report.text = "%d/%d"%[int(value),int(max_value)]
		Format.MAX_LEVEL:
			report.text = "Cấp tối đa"
		Format.UNAVAILABLE:
			report.text = "N/A"
		_:
			report.text = str(int(amount))+suffix

func force_update_text():
	update_text(value)

func experience(current:int,threshold:int):
	# The crafting label reads the live range on every change and forced refresh.
	format = Format.UNAVAILABLE if current==-1 else (Format.MAX_LEVEL if threshold<=0 else Format.EXPERIENCE)
	min_value = 0
	max_value = threshold if format==Format.EXPERIENCE else 1
	set_progress(current if format==Format.EXPERIENCE else 0)
	force_update_text()
