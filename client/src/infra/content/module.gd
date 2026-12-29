# Cửa của content. Ba phần không biết nhau; infra lấy âm thanh từ Library rồi đưa cho Speakers.
const Library = preload("contract/library.gd")
const Speakers = preload("contract/speakers.gd")
const Recorder = preload("contract/recorder.gd")
const MapLayers = preload("contract/map_layers.gd")

static func make() -> Library:
	return preload("library.gd").new()

static func make_speakers() -> Speakers:
	return preload("speakers.gd").new()

# library là bản make() trả về: MapLayers tải và giữ gói qua kho của nó.
static func make_layers(library:Library) -> MapLayers:
	return preload("layer_pack.gd").new(library)

static func make_recorder() -> Recorder:
	return preload("recorder.gd").new()
