extends RefCounted

const HEADER := 136
const KEY_LENGTH := 128
var block := PackedByteArray()
var mask := PackedByteArray()
var width := 0
var count := 0
var tail := 0
var cursor := 0

static func label_hash(text:String) -> String:
	var plain := ""
	for symbol in text:
		var value := symbol.unicode_at(0)
		plain += symbol if value<128 else ("??" if value>65535 else "?")
	return plain.md5_text().to_upper()

func open(bytes:PackedByteArray,key:PackedByteArray) -> bool:
	if key.size()!=KEY_LENGTH or bytes.size()<HEADER:
		return false
	block = bytes
	mask = key.duplicate()
	count = block.size()-HEADER
	width = (count+3)>>2
	tail = maxi(0,count-3*width)
	cursor = 0
	return true

func swap(a:int,b:int):
	var original := block[HEADER+a]
	block[HEADER+a] = block[HEADER+b]
	block[HEADER+b] = original

func encode():
	for i in count:
		block[HEADER+i] ^= mask[i%KEY_LENGTH]
	for i in range(0,tail,2):
		swap(2*width+i,3*width+i)
	for i in range(1,width,2):
		swap(i,width+i)

func step(budget:int) -> Error:
	if budget<=0 or mask.is_empty():
		return ERR_INVALID_PARAMETER
	var total := width+tail+count
	var end := mini(total,cursor+budget)
	while cursor<end:
		if cursor<width:
			if cursor%2==1:
				swap(cursor,cursor+width)
		elif cursor<width+tail:
			var j := cursor-width
			if j%2==0:
				swap(2*width+j,3*width+j)
		else:
			var j := cursor-width-tail
			block[HEADER+j] ^= mask[j%KEY_LENGTH]
		cursor += 1
	return OK if cursor==total else ERR_BUSY
