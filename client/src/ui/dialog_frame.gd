extends TextureRect

const ORIGIN := Vector2(365.5831,351.5)
const BUTTON_SPREAD := (619.1663+40)/4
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

func decorate(atlas:Texture2D):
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
