extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")

# .NET tests each UTF-16 code unit. Neither surrogate of a supplementary
# character is a word character, even for letters and decimal digits.
static func has_word(title:String) -> bool:
	var native := Core.stateless("protocol",&"KtmProtocol")
	if native and Core.mode("protocol")=="native":
		return native.has_word(title)
	var original := script_has_word(title)
	if native:
		Core.check("protocol","group name",native.has_word(title),original)
	return original

static func script_has_word(title:String) -> bool:
	var word := RegEx.create_from_string(r"(?![\x{10000}-\x{10ffff}])[\p{L}\p{Mn}\p{Nd}\p{Pc}]")
	return word.search(title)!=null
