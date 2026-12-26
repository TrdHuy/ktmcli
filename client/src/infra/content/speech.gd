extends RefCounted

# The voice message format uses a zero point of 127 and round-to-even.
static func encode(values:PackedFloat32Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(values.size())
	for i in values.size():
		var sample := values[i]*128
		var base := floori(sample)
		if sample-base>0.5 or (sample-base==0.5 and base%2!=0):
			base += 1
		bytes[i] = clampi(base+127,0,255)
	return bytes

static func decode(data:PackedByteArray,gain:=1.0) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(data.size())
	for i in data.size():
		samples[i] = (data[i]-127)*gain/128.0
	return samples

static func playback(data:PackedByteArray,channels:=1,frequency:=44100,gain:=1.0) -> AudioStreamWAV:
	if channels not in [1,2] or data.is_empty() or data.size()%channels or frequency<=0 or not is_finite(gain):
		return null
	var clip := AudioStreamWAV.new()
	clip.mix_rate = frequency
	clip.stereo = channels==2
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var pcm := PackedByteArray()
	pcm.resize(data.size()*2)
	for i in data.size():
		pcm.encode_s16(i*2,clampi(roundi((data[i]-127)*256*gain),-32768,32767))
	clip.data = pcm
	return clip
