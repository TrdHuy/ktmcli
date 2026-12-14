extends RefCounted

# RIFF chunks are word aligned. Metadata may precede or follow the audio.
static func inspect(raw:PackedByteArray) -> Dictionary:
	if raw.size()<44 or raw.size()>64*1024*1024 or raw.decode_u32(4)!=raw.size()-8:
		return {}
	if raw.slice(0,4)!="RIFF".to_ascii_buffer() or raw.slice(8,12)!="WAVE".to_ascii_buffer():
		return {}
	var p := 12
	var rate := 0
	var channels := 0
	var width := 0
	var start := 0
	var size := 0
	while p<raw.size():
		if raw.size()-p<8:
			return {}
		var chunk := raw.decode_u32(p)
		var length := raw.decode_u32(p+4)
		p += 8
		if p+length+(length%2)>raw.size():
			return {}
		match chunk:
			0x20746d66: # fmt
				if rate or length<16 or raw.decode_u16(p)!=1:
					return {}
				channels = raw.decode_u16(p+2)
				rate = raw.decode_s32(p+4)
				var bits := raw.decode_u16(p+14)
				if channels not in [1,2] or rate<8000 or rate>192000 or bits not in [8,16,24,32]:
					return {}
				width = bits>>3
				if raw.decode_u16(p+12)!=channels*width or raw.decode_s32(p+8)!=rate*channels*width:
					return {}
			0x61746164: # data
				if start:
					return {}
				start = p
				size = length
		p += length+(length%2)
	if not rate or not size or size%(channels*width):
		return {}
	return {"rate":rate,"channels":channels,"width":width,"start":start,"end":start+size}

static func samples(raw:PackedByteArray,meta:Dictionary) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for p in range(meta.start,meta.end,meta.width):
		match meta.width:
			1: result.append((raw[p]-128)/128.0)
			2: result.append(raw.decode_s16(p)/32768.0)
			3: result.append((raw.decode_u16(p)+raw.decode_s8(p+2)*65536)/8388608.0)
			4: result.append(raw.decode_s32(p)/2147483648.0)
	return result

static func stream(raw:PackedByteArray) -> AudioStreamWAV:
	var meta := inspect(raw)
	if meta.is_empty():
		return null
	var clip := AudioStreamWAV.new()
	clip.stereo = meta.channels==2
	clip.mix_rate = meta.rate
	# Godot WAV playback supports at most 16 signed bits per sample.
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	if meta.width==2:
		clip.data = raw.slice(meta.start,meta.end)
	else:
		var pcm := PackedByteArray()
		for p in range(meta.start,meta.end,meta.width):
			if meta.width==1:
				pcm.append(0)
				pcm.append(raw[p]^128)
			else:
				pcm.append(raw[p+meta.width-2])
				pcm.append(raw[p+meta.width-1])
		clip.data = pcm
	return clip
