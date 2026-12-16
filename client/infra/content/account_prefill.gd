extends RefCounted

# A form receives one reply on startup. A failed read leaves the provider's
# data alone. A successful read consumes it even when the XML is malformed.
# No file access and no retained account fields.
var finished := false
var consumed := false

func receive(decoded:PackedByteArray,available:bool) -> Dictionary:
	if finished:
		return {}
	finished = true
	if not available:
		return {}
	consumed = true
	return consume(decoded)

static func consume(decoded:PackedByteArray) -> Dictionary:
	var text := decoded.get_string_from_utf8()
	decoded.fill(0)
	decoded.clear()
	var end := text.find("-->")
	if end<0:
		return {}
	var body := text.substr(end+3).strip_edges()
	if not body.begins_with("<AccountInfo ") or not body.ends_with("/>"):
		return {}
	var parser := XMLParser.new()
	if parser.open_buffer(body.to_utf8_buffer())!=OK or parser.read()!=OK:
		return {}
	if parser.get_node_type()!=XMLParser.NODE_ELEMENT or parser.get_node_name()!="AccountInfo" or not parser.is_empty():
		return {}
	if not parser.has_attribute("Account") or not parser.has_attribute("Password"):
		return {}
	var fields := {"user":parser.get_named_attribute_value("Account"),"password":parser.get_named_attribute_value("Password")}
	return fields if parser.read()==ERR_FILE_EOF else {}
