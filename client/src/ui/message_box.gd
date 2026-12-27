extends ColorRect

const Markup = preload("markup.gd")
const Fit = preload("fit_text.gd")
# Hình của bộ Thủy Mặc hộp này cần, xem kit.gd.
const ART := ["chung/khung_hop_thoai","chung/bien_tieu_de","chung/nut_chinh","chung/nut_phu","chung/nut_khoa","chung/nut_tru",
	"chung/nut_them","chung/o_nhap"]
const PLATE := Rect2(130,-17,300,52)                         # biển tiêu đề đè lên mép trên của khung
const PLATE_ENDS := 146.0                                    # phần hoa văn hai đầu biển, chữ không đè lên
var panel := Panel.new()
var title := Label.new()
var content := Label.new()
var rich := RichTextLabel.new()
var edit := LineEdit.new()
var less := Button.new()
var more := Button.new()
var accept := Button.new()
var cancel := Button.new()
var warning := ""
var details := {}
var events := []
var low := 0
var high := 0
var kit = null
var plate:Panel

func _ready():
	hide()
	color = Color("111720bf")
	panel.size = Vector2(560,355)
	add_child(panel)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",22)
	content.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rich.autowrap_mode = content.autowrap_mode
	rich.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rich.mouse_filter = MOUSE_FILTER_IGNORE
	for row in [[title,15,14,530,42],[content,24,60,512,108],[rich,24,60,512,108],[less,52,190,60,52],
			[edit,116,190,328,52],[more,448,190,60,52],[accept,68,273,198,55],[cancel,294,273,198,55]]:
		panel.add_child(row[0])
		row[0].position = Vector2(row[1],row[2])
		row[0].size = Vector2(row[3],row[4])
	less.text = "−"
	more.text = "+"
	accept.text = "Đồng ý"
	cancel.text = "Hủy bỏ"
	less.pressed.connect(adjust.bind(-1))
	more.pressed.connect(adjust.bind(1))
	edit.text_changed.connect(changed)
	accept.pressed.connect(reply.bind(true))
	cancel.pressed.connect(reply.bind(false))

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

# Thay hình và font, không đổi chỗ hay cỡ của nút và ô nhập. Bộ hình thiếu món nào thì giữ nguyên hộp cũ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	panel.add_theme_stylebox_override("panel",kit.box("chung/khung_hop_thoai",0.37))
	plate = kit.panel("chung/bien_tieu_de",PLATE)
	panel.add_child(plate)
	panel.move_child(plate,0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	content.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rich.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kit.button(accept,"chung/nut_chinh",25)
	kit.button(cancel,"chung/nut_phu",25,kit.INK)
	kit.symbol(less,"chung/nut_tru",50)
	kit.symbol(more,"chung/nut_them",50)
	kit.write(edit,kit.TEXT,28)
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.add_theme_color_override("caret_color",kit.INK)
	edit.add_theme_color_override("font_placeholder_color",Color(kit.INK,0.75))
	for state in ["normal","focus","read_only"]:
		var field = kit.box("chung/o_nhap") if state!="focus" else StyleBoxEmpty.new()
		field.content_margin_left = 24
		field.content_margin_right = 24
		edit.add_theme_stylebox_override(state,field)

# Biển dài theo tiêu đề. Câu ngắn thì chữ to, câu dài thì nhỏ dần cho vừa chỗ cũ.
func fit_words():
	plate.visible = not title.text.is_empty()
	var face:Font = kit.font(kit.TITLE)
	var points := Fit.points(face,title.text,Vector2(title.size.x-PLATE_ENDS,INF),28,14,false)
	kit.write(title,kit.TITLE,points,kit.CREAM)
	plate.size.x = maxf(PLATE.size.x,face.get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x+PLATE_ENDS)
	plate.position.x = (panel.size.x-plate.size.x)/2
	title.position.y = PLATE.position.y
	title.size.y = PLATE.size.y
	points = Fit.points(kit.font(kit.TEXT),rich.get_parsed_text() if rich.visible else content.text,content.size,28,15)
	for node in [content,rich]:
		kit.write(node,kit.TEXT,points)

static func integer(text:String) -> bool:
	var trimmed := text.strip_edges()
	if not trimmed.is_valid_int() or trimmed.lstrip("+-0").length()>10:
		return false
	return trimmed.to_int()>=-2147483648 and trimmed.to_int()<=2147483647

# Local notices supply ordered literal spans, never markup from a player. Server prompts may carry tags.
func highlight(parts:Array):
	rich.clear()
	var tagged := parts.is_empty() and Markup.tags.search(content.text)!=null
	rich.visible = tagged or not parts.is_empty()
	content.visible = not rich.visible
	if tagged:
		var words := Markup.colors(content.text)
		rich.append_text(kit.on_paper(words) if kit else words)
	if parts.is_empty():
		return
	var offset := 0
	for pair in parts:
		var label:String = pair[0]
		var start := content.text.find(label,pair[2] if pair.size()>2 else offset)
		if start<0 or label.is_empty():
			continue
		rich.add_text(content.text.substr(offset,start-offset))
		rich.push_color(kit.shade(Color(pair[1])) if kit else Color(pair[1]))
		rich.add_text(label)
		rich.pop()
		offset = start+label.length()
	rich.add_text(content.text.substr(offset))

func present(row:Dictionary,local_input:=false):
	if row.has("pin") and details.has("pin"):
		return
	var params:Array = row[5] if row[5] is Array else []
	var kind:int = row[2]
	if kind not in [0,1,2]:
		return
	if kind==0 and (params.is_empty() or not integer(params[0])):
		return
	# Unity reads the three values in order in a single try block.
	# Preserve each successful parse even if the next value is missing.
	var numbers := [-2147483648,2147483647,0]
	if kind==1:
		for i in mini(3,params.size()):
			if not integer(params[i]):
				break
			numbers[i] = params[i].to_int()
	low = numbers[0]
	high = numbers[1]
	details = row
	accept.disabled = false
	title.text = str(row[3]) if kind==0 and row[3]!=null else ""
	content.text = str(row[4]) if row[4]!=null else ""
	highlight(row.get("highlights",[]))
	less.visible = kind==1
	more.visible = kind==1
	edit.visible = kind!=0
	warning = ""
	edit.secret = row.has("pin")
	edit.secret_character = "*"
	edit.max_length = 6 if edit.secret else 0
	edit.placeholder_text = "Mật khẩu gồm 6 chữ số" if edit.secret else ""
	if edit.secret:
		title.text = content.text
		content.text = "Mật khẩu cấp 2 giúp bảo vệ tài khoản. Bạn chỉ có thể đổi mật khẩu trên website.\nMật khẩu phải gồm đúng 6 chữ số.\nTuyệt đối không cung cấp mật khẩu cấp 2 cho người khác."
	edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER if kind==1 or edit.secret else LineEdit.KEYBOARD_TYPE_DEFAULT
	edit.text = ""
	if kind==1:
		edit.text = str(numbers[2])
		changed(edit.text)
	elif kind==2 and not params.is_empty():
		edit.text = params[0]
	accept.visible = not local_input or kind!=0 or row.get("show_ok",true)
	cancel.visible = kind!=0 or params[0].to_int()==1
	accept.position.x = 68 if cancel.visible else 181
	if kit:
		fit_words()
	show()
	if not local_input and OS.is_debug_build():
		print("SERVER_PROMPT ",kind)

func changed(value:String):
	if details.get(2)!=1:
		return
	accept.disabled = not integer(value)
	if accept.disabled:
		less.disabled = true
		more.disabled = true
		return
	var n := maxi(low,mini(high,value.to_int()))
	less.disabled = n<=low
	more.disabled = n>=high
	if n!=value.to_int():
		edit.text = str(n)

func adjust(delta:int):
	if integer(edit.text):
		edit.text = str(clampi(edit.text.to_int()+delta,low,high))
		changed(edit.text)

func reply(ok:bool):
	if not visible or not (accept.visible if ok else cancel.visible):
		return
	if details.has("pin"):
		if ok:
			var pin := edit.text.strip_edges()
			if not integer(pin):
				warning = "Mật khẩu cấp 2 chỉ bao gồm số!"
				return
			if pin.length()!=6:
				warning = "Mật khẩu cấp 2 phải bao gồm 6 chữ số!"
				return
			events.append({"op":"second_password","value":pin})
		dismiss()
		return
	if details.has("top_up"):
		if ok:
			events.append({"op":"shop","action":"top_up"})
		dismiss()
		return
	if details.has("fight"):
		if ok:
			events.append({"op":"fight","role":details.fight,"confirmed":true})
		dismiss()
		return
	if details.has("trade"):
		events.append(details.trade.merged({"accepted":ok}))
		dismiss()
		return
	if details.has("guild"):
		events.append(details.guild.merged({"accepted":ok}))
		dismiss()
		return
	if details.has("duel"):
		events.append({"op":"duel","role":details.duel,"accepted":ok})
		dismiss()
		return
	var value := "-1"
	if ok and details[2]==1:
		if not integer(edit.text):
			return
		value = str(maxi(low,mini(high,edit.text.to_int())))
	if ok and details[2]==2:
		value = RegEx.create_from_string("<[a-zA-Z/].*?>").sub(edit.text,"",true)
		value = preload("text_input.gd").normalize(value)
		if value.is_empty():
			warning = "Hãy nhập giá trị!"
			return
	events.append({"op":"message_reply","id":details[1],"kind":details[2],"accepted":ok,"value":value})
	dismiss()

func dismiss():
	hide()
	edit.clear()
	edit.secret = false
	edit.max_length = 0
	edit.placeholder_text = ""
	warning = ""
	details = {}
