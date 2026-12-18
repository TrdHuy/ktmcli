extends RefCounted

const COMMAND := 675
const OUTDATED := "Phiên bản Client hiện tại đã cũ, hãy thoát game và tiến hành cập nhật để có trải nghiệm tốt nhất!"
var app := 0
var resources := 0
var warning := false

func configure(version:int,revision:String):
	app = version
	# Catalog revisions use vN. A scene fixture may not have a numeric
	# revision. The server uses zero for an unparseable version.
	var number := revision.trim_prefix("v")
	resources = number.to_int() if number.is_valid_int() and number.length()<=10 else 0
	if resources<0 or resources>2147483647:
		resources = 0

func report(role:int) -> String:
	return "%d:-1:%d:%d"%[role,app,resources]

func receive(packet:PackedByteArray):
	var fields := packet.get_string_from_utf8().split(":")
	# A two-field echo of the current executable and resource versions
	# is not an instruction to update, even when the app version is 1.
	if fields.size()==3 and fields[0].is_valid_int() and fields[0].to_int()==1:
		warning = true

func take_warning() -> String:
	if not warning:
		return ""
	warning = false
	return OUTDATED
