extends TextureRect

const ORIGIN := Vector2(365.5831,351.5)
const BUTTON_SPREAD := (619.1663+40)/4
# Hình của bộ Thủy Mặc hộp này cần, xem kit.gd.
const ART := ["chung/khung_hop_thoai","chung/bien_tieu_de","chung/nut_chinh","chung/nut_phu","chung/cuon_nen","chung/cuon_num"]
const PLATE := Rect2(160,-30,400,70)
var kit = null
var plate:Panel
var accept := TextureButton.new()
var cancel := TextureButton.new()
var title := Label.new()
var body := RichTextLabel.new()

func _ready():
	hide()
	size = Vector2(720,433)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for node in [title,body,accept,cancel]:
		add_child(node)
	title.add_theme_color_override("font_color",Color(0,1,0.18722677))
	title.add_theme_font_size_override("font_size",36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.uppercase = true
	title.size = Vector2(700,55)
	title.position = Vector2(10,0)
	title.clip_text = true
	body.size = Vector2(578.2,182.5)
	body.position = Vector2(362.1,187.8)-body.size/2
	body.add_theme_font_size_override("normal_font_size",30)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	accept.accessibility_name = "Đồng ý"
	cancel.accessibility_name = "Hủy bỏ"
	for button in [accept,cancel]:
		button.size = Vector2(160,55)
		button.button_down.connect(button.set_modulate.bind(Color("c8c8c8")))
		button.button_up.connect(button.set_modulate.bind(Color.WHITE))

# Thay hình và font, nút giữ nguyên chỗ và cỡ. Từ đó bỏ qua ảnh cũ đưa vào decorate().
func dress(next):
	if kit or not next.ready(ART):
		return
	decorate(null)
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var paper := Panel.new()
	add_child(kit.place(paper,Rect2(0,22,720,411)))
	move_child(paper,0)
	plate = kit.dialog(paper,0.55,PLATE)
	title.uppercase = false
	title.position.y = paper.position.y+PLATE.position.y
	title.size.y = PLATE.size.y
	kit.write(body,kit.TEXT,36)
	kit.scrollbar(body.get_v_scroll_bar())
	for row in [[accept,"Đồng ý","chung/nut_chinh",kit.CREAM],[cancel,"Hủy bỏ","chung/nut_phu",kit.INK]]:
		var face := Label.new()
		face.text = row[1]
		face.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		face.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		kit.write(face,kit.TITLE,31,row[3])
		face.add_theme_stylebox_override("normal",kit.box(row[2]))
		row[0].add_child(kit.place(face,Rect2(Vector2.ZERO,row[0].size)))
		kit.Motion.mark(row[0],row[2])
	kit.headline(plate,title,PLATE.size.x,42)

func decorate(atlas:Texture2D):
	if kit:
		return
	if not atlas or atlas.get_size()!=Vector2(700,457):
		texture = null
		accept.texture_normal = null
		cancel.texture_normal = null
		return
	if texture is AtlasTexture and texture.atlas==atlas:
		return
	texture = piece(atlas,Rect2(0,0,700,400))
	accept.texture_normal = piece(atlas,Rect2(0,402,160,55))
	cancel.texture_normal = piece(atlas,Rect2(162,402,160,55))

static func piece(sheet:Texture2D,region:Rect2) -> AtlasTexture:
	var part := AtlasTexture.new()
	part.atlas = sheet
	part.region = region
	part.filter_clip = true
	return part

func layout(view:Vector2):
	scale = Vector2.ONE*minf(view.x/2230,view.y/1080)
	position = (view-size*scale)/2

func present(data:Dictionary):
	title.text = data.title
	body.text = data.content
	if kit:
		kit.headline(plate,title,PLATE.size.x,42)
	body.scroll_to_line(0)
	accept.visible = data.ok!=null
	cancel.visible = data.cancel!=null
	var offset := Vector2(BUTTON_SPREAD,0) if accept.visible and cancel.visible else Vector2.ZERO
	accept.position = ORIGIN-accept.size/2-offset
	cancel.position = ORIGIN-cancel.size/2+offset
	accept.modulate = Color.WHITE
	cancel.modulate = Color.WHITE
	show()

func clear():
	hide()
	title.text = ""
	body.text = ""
