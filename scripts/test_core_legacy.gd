extends SceneTree

# Login envelope policy with a synthetic profile. No real parameters.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Envelope = preload("res://infra/network/driver/legacy_envelope.gd")

var checks := 0

func same(actual,expected,label:String):
	checks += 1
	assert(actual==expected,"%s %s != %s"%[label,actual,expected])

func _initialize():
	verify.call_deferred()

func verify():
	var mode := Core.mode("legacy")
	assert((Envelope.core()!=null)==(mode!="script"))
	var table := Envelope.ALPHABET+"abcdefghijklmnopqrstuvwxyz"
	assert(table.length()==65)
	var spec := {"table":table,"salt":"synthetic","vector":"0123456789abcdef"}
	var broken := [{},{"table":table,"salt":"","vector":"0123456789abcdef"},{"table":table.substr(1),"salt":"s","vector":"0123456789abcdef"},
		{"table":table.replace("Q","q"),"salt":"s","vector":"0123456789abcdef"},{"table":table,"salt":"s","vector":"short"},
		{"table":table,"salt":5,"vector":"0123456789abcdef"}]
	same(Envelope.configured(spec),true,"configured")
	for bad in broken:
		same(Envelope.configured(bad),false,"broken")
		same(Envelope.prefix_from(bad,PackedByteArray([1,2,3,4])),PackedByteArray(),"broken prefix")
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for round in 80:
		var samples := PackedByteArray()
		for i in random.randi_range(3,8):
			samples.append(random.randi_range(0,Envelope.ALPHABET.length()-1))
		var prefix := Envelope.prefix_from(spec,samples)
		same(prefix.is_empty(),samples.size()<4 or samples.size()>7,"prefix size")
		if prefix.is_empty():
			continue
		var plain := PackedByteArray()
		for i in random.randi_range(0,70):
			plain.append(random.randi_range(0,255))
		var frame := Envelope.encrypt(plain,prefix,spec)
		same(frame.is_empty(),plain.is_empty(),"encrypt")
		if frame.is_empty():
			continue
		same(Envelope.decrypt(frame,spec),plain,"round trip")
		same(Envelope.decrypt(frame.slice(0,-4),spec),PackedByteArray(),"cut")
		var other := frame.duplicate()
		other[0] = 8
		same(Envelope.decrypt(other,spec),PackedByteArray(),"length byte")
	for prefix in [PackedByteArray(),PackedByteArray([3,1,2,3]),PackedByteArray([4,1,2,3]),PackedByteArray([4,1,2,3,65])]:
		same(Envelope.encrypt(PackedByteArray([1]),prefix,spec),PackedByteArray(),"bad prefix")
	same(Envelope.random_prefix(spec).size()>=5,true,"random")
	print("PASS legacy ",mode," ",checks)
	quit()
