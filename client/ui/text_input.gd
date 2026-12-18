extends RefCounted

# String.Trim() uses Unicode White_Space. Only ASCII spaces and tabs
# are collapsed inside the name, including in mixed-language shop names.
static func whitespace(code:int) -> bool:
	return (code>=9 and code<=13) or (code>=0x2000 and code<=0x200A) or code in [
		0x20,0x85,0xA0,0x1680,0x2028,0x2029,0x202F,0x205F,0x3000]

static func trim(value:String) -> String:
	var first := 0
	var end := value.length()
	while first<end and whitespace(value.unicode_at(first)):
		first += 1
	while end>first and whitespace(value.unicode_at(end-1)):
		end -= 1
	return value.substr(first,end-first)

static func normalize(value:String) -> String:
	return " ".join(trim(value).replace("\t"," ").split(" ",false))
