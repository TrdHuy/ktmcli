extends RefCounted

# The unused recording export is separate from the one-byte chat protocol.
# Keep it in memory, with no implicit writes to the user's files.
static func mono16(samples:PackedFloat32Array,rate:int) -> PackedByteArray:
	if samples.is_empty() or rate<8000 or rate>192000:
		return PackedByteArray()
	var raw := "RIFF    WAVEfmt ".to_ascii_buffer()
	raw.resize(44+2*samples.size())
	raw.encode_u32(4,raw.size()-8)
	raw.encode_u32(16,16)
	raw.encode_u16(20,1)
	raw.encode_u16(22,1)
	raw.encode_u32(24,rate)
	raw.encode_u32(28,rate*2)
	raw.encode_u16(32,2)
	raw.encode_u16(34,16)
	raw.encode_u32(36,0x61746164)
	raw.encode_u32(40,2*samples.size())
	for i in samples.size():
		var value := clampf(samples[i],-1,1)*32767
		var integer := floori(value)
		if value-integer>0.5 or (value-integer==0.5 and integer%2!=0):
			integer += 1
		raw.encode_s16(44+2*i,integer)
	return raw
