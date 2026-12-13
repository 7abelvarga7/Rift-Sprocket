extends RefCounted
const Episodes = preload("res://scripts/episodes.gd")
const Parts = preload("res://scripts/parts.gd")
const PATH := "user://oakhaven.json"

static func encode(story: Episodes, parts: Parts, look: int, salvage: int, sync: int) -> String:
	return JSON.stringify({"version":1,"stage":story.stage,"flags":story.choices,
		"reset":story.reset_used,"parts":parts.items,"look":look,"salvage":salvage,"sync":sync})

static func valid_number(value: Variant, bound: int) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and value>=0 and value<bound and float(int(value))==value

static func decode(text: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(text)!=OK: return {}
	var parsed: Variant = parser.data
	if typeof(parsed)!=TYPE_DICTIONARY: return {}
	var data: Dictionary = parsed
	if not valid_number(data.get("look"),4) or not valid_number(data.get("salvage"),1000000000) or not valid_number(data.get("sync"),3):
		return {}
	var parts := Parts.new()
	if typeof(data.get("parts"))!=TYPE_ARRAY or data.parts.size()!=parts.items.size():
		return {}
	for i in parts.items.size():
		if not valid_number(data.parts[i],Parts.OPTIONS[i].size()): return {}
		parts.items[i] = int(data.parts[i])
	var story := Episodes.new()
	if not story.restore(data): return {}
	return {"parts":parts,"story":story,"look":int(data.look),"salvage":int(data.salvage),"sync":int(data.sync)}

static func read_save(path := PATH) -> Dictionary:
	for candidate: String in [path,path+".bak"]:
		if FileAccess.file_exists(candidate):
			var result := decode(FileAccess.get_file_as_string(candidate))
			if not result.is_empty(): return result
	return {}

static func write_save(text: String, path := PATH) -> bool:
	if decode(text).is_empty(): return false
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not file: return false
	file.store_string(text)
	file.flush()
	var ok := file.get_error()==OK
	file.close()
	if not ok or FileAccess.get_file_as_string(path+".tmp")!=text: return false
	if FileAccess.file_exists(path) and not decode(FileAccess.get_file_as_string(path)).is_empty():
		if DirAccess.copy_absolute(path,path+".bak")!=OK: return false
	return DirAccess.rename_absolute(path+".tmp",path)==OK
