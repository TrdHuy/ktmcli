extends RefCounted

static var protocol_core := KtmProtocol.new()

# .NET tests each UTF-16 code unit. Neither surrogate of a supplementary
# character is a word character, even for letters and decimal digits.
static func has_word(title:String) -> bool:
	return protocol_core.has_word(title)
