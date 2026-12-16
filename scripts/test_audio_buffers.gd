extends SceneTree

const Browser = preload("res://infra/content/pcm.gd")
const Speech = preload("res://infra/content/speech.gd")
const Recording = preload("res://infra/content/wave_data.gd")

static func fixture(width:int,channels:int) -> PackedByteArray:
	var raw := "RIFF    WAVEfmt ".to_ascii_buffer()
	raw.resize(44+4*width)
	raw.encode_u32(4,raw.size()-8)
	raw.encode_u32(16,16)
	raw.encode_u16(20,1)
	raw.encode_u16(22,channels)
	raw.encode_u32(24,32000)
	raw.encode_u32(28,32000*width*channels)
	raw.encode_u16(32,width*channels)
	raw.encode_u16(34,width*8)
	raw.encode_u32(36,0x61746164)
	raw.encode_u32(40,4*width)
	for i in 4:
		var signed_byte:int = [-128,-64,0,64][i]
		raw[43+(i+1)*width] = signed_byte+128 if width==1 else (signed_byte&255)
	return raw

static func browser():
	for channels in [1,2]:
		for width in [1,2,3,4]:
			var raw := fixture(width,channels)
			var info := Browser.inspect(raw)
			assert(Browser.samples(raw,info)==PackedFloat32Array([-1,-0.5,0,0.5]))
			var clip := Browser.stream(raw,"cue")
			assert(clip.resource_name=="cue" and clip.mix_rate==32000 and clip.stereo==(channels==2))
			assert(clip.data.hex_encode()=="008000c000000040")
			assert(is_equal_approx(clip.get_length(),4.0/(channels*32000)))
			var ref:WeakRef = weakref(clip)
			assert(Browser.forget(clip) and not Browser.forget(clip))
			clip = null
			assert(ref.get_ref()==null)
	assert(not Browser.forget(null) and not Browser.forget(AudioStreamWAV.new()))
	var source := fixture(1,1)
	var odd := source.slice(0,12)
	odd.append_array("JUNK".to_ascii_buffer())
	odd.append_array(PackedByteArray([1,0,0,0,255,0]))
	odd.append_array(source.slice(36))
	odd.append_array(source.slice(12,36))
	odd.encode_u32(4,odd.size()-8)
	assert(Browser.stream(odd).data==Browser.stream(source).data)
	odd.append_array(source.slice(36))
	odd.encode_u32(4,odd.size()-8)
	assert(Browser.stream(odd)==null)

static func speech():
	var data := PackedByteArray()
	for i in 256:
		data.append(i)
	assert(Speech.encode(Speech.decode(data))==data)
	var ties := PackedFloat32Array([-1.5,-0.5,0.5,1.5])
	for i in ties.size():
		ties[i] /= 128.0
	assert(Speech.encode(ties)==PackedByteArray([125,127,127,129]))
	var clip := Speech.playback(data,2,22050,0.5)
	assert(clip.mix_rate==22050 and clip.stereo and clip.data.size()==512)
	for i in 256:
		assert(clip.data.decode_s16(i*2)==(i-127)*128)
	assert(Speech.playback(PackedByteArray([1]),2)==null)
	assert(not Browser.forget(clip))

static func recordings():
	assert(Recording.estimated_depth(44100*4,1,44100)==16)
	assert(Recording.estimated_depth(44100*4,2,44100)==32)
	assert(Recording.estimated_depth(44100*2,2,44100)==8)
	var samples := PackedFloat32Array([-1,-0.5,0.5,1])
	var raw := Recording.mono16(samples,44100)
	assert(raw.slice(44).hex_encode()=="018000c00040ff7f")
	var output := Recording.read_recording(raw,"preview")
	assert(output.name=="preview" and output.rate==44100 and output.channels==1)
	assert(output.samples==PackedFloat32Array([-1,-16384.0/32767,16384.0/32767,1]))
	var stereo := Recording.export16(samples,44100,2)
	assert(stereo.size()==52 and stereo.decode_u32(40)==4 and stereo.decode_u32(4)==40)
	assert(Browser.stream(stereo)==null)
	var legacy := Recording.read_recording(stereo)
	assert(legacy.frames==2 and legacy.samples==PackedFloat32Array([-1,-16384.0/32767,0,0]))
	var eight := Recording.read_recording(fixture(1,1))
	assert(eight.samples==PackedFloat32Array([82.0/127,73.0/127,70.0/127,70.0/127]))
	for width in [3,4]:
		var extended := fixture(width,1)
		extended.encode_u16(20,65534)
		assert(Browser.stream(extended)==null)
		assert(Recording.read_recording(extended).samples==PackedFloat32Array([-1,-0.5,0,0.5]))
	assert(Recording.read_recording(raw.slice(0,-1)).is_empty())

static func check():
	browser()
	speech()
	recordings()
	print("PASS audio buffers, runtime release, speech and recording")

func _initialize():
	check()
	quit()
