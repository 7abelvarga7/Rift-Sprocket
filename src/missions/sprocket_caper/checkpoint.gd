extends RefCounted
## A separate save namespace; retired episode saves are never read or replaced.
const PATH := "user://sprocket_caper.json"
const STAGES := ["ready","briefing","van","courier","tag_found","truck","parcel","parcel_found",
	"alarm","sprocket","sprocket_found","install","installing","flight_ready","flight","flight_done","finale","complete"]

static func encode(stage: String, ring: int) -> String:
	return JSON.stringify({"version":1,"stage":stage,"ring":ring})

static func decode(text: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(text)!=OK or typeof(parser.data)!=TYPE_DICTIONARY: return {}
	var value: Dictionary = parser.data
	if typeof(value.get("version")) not in [TYPE_INT,TYPE_FLOAT] or value.version!=1: return {}
	if typeof(value.get("stage"))!=TYPE_STRING or value.stage not in STAGES: return {}
	var ring: Variant = value.get("ring")
	if typeof(ring) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(ring)):
		return {}
	if ring<0 or ring>3 or float(int(ring))!=ring: return {}
	if value.stage in ["flight_done","finale","complete"]:
		if ring!=3: return {}
	elif value.stage=="flight":
		if ring>=3: return {}
	elif ring!=0: return {}
	return {"stage":String(value.stage),"ring":int(ring)}

static func read_save(path := PATH) -> Dictionary:
	for candidate: String in [path,path+".bak"]:
		if not FileAccess.file_exists(candidate): continue
		var result := decode(FileAccess.get_file_as_string(candidate))
		if not result.is_empty():
			result.recovered = candidate!=path
			return result
	return {}

static func write_save(text: String, path := PATH) -> bool:
	if decode(text).is_empty(): return false
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not file: return false
	file.store_string(text)
	file.flush()
	var complete := file.get_error()==OK
	file.close()
	if not complete or FileAccess.get_file_as_string(path+".tmp")!=text: return false
	if FileAccess.file_exists(path) and not decode(FileAccess.get_file_as_string(path)).is_empty():
		if DirAccess.copy_absolute(path,path+".bak")!=OK: return false
	return DirAccess.rename_absolute(path+".tmp",path)==OK
