extends RefCounted
## Build-time verification for the shipped graph. Any graph or schema change
## falls back to live edge checks; no original terrain/bridge data is modified.
## Bump SCHEMA and regenerate when edge-clearance semantics change.
const SCHEMA := 1
const PATH := "res://assets/navigation-edges.json"
static var catalog: Dictionary={}

static func digest(value: Variant) -> String:
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(var_to_bytes(value))
	return hash.finish().hex_encode()

static func fingerprint(nav: RefCounted,exclusion_identity: Variant=null) -> String:
	return digest([SCHEMA,nav.width,nav.depth,nav.cell_size,nav.origin,nav.base_size,
		nav.size,nav.heights,nav.blocked,nav.links,nav.extras,nav.neighbors,
		nav.deck_planes,exclusion_identity])

static func record_digest(record: Dictionary) -> String:
	return digest([SCHEMA,str(record.get("fingerprint","")),
		PackedInt64Array(record.get("invalid_edges",[])),int(record.get("checked_edges",0))])

static func read_record(name: String) -> Dictionary:
	if catalog.is_empty() and FileAccess.file_exists(PATH):
		var parsed=JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:catalog=parsed
	if int(catalog.get("schema",0))!=SCHEMA:return {}
	return catalog.get("graphs",{}).get(name,{})

static func matches(nav: RefCounted,record: Dictionary,exclusion_identity: Variant=null) -> bool:
	if not record.get("invalid_edges") is Array or int(record.get("checked_edges",0))<=0:return false
	if str(record.get("checksum",""))!=record_digest(record):return false
	return str(record.get("fingerprint",""))==fingerprint(nav,exclusion_identity)

static func bake(nav: RefCounted,exclusion_identity: Variant=null) -> Dictionary:
	nav._invalidate_graph()
	var invalid:=PackedInt64Array()
	var checked:=0
	for from: int in nav.neighbors:
		for to: int in nav.neighbors[from]:
			if from>=to:continue
			checked+=1
			if not nav.edge_clear(from,to):invalid.append((from<<32)|to)
	invalid.sort()
	var record: Dictionary={"fingerprint":fingerprint(nav,exclusion_identity),
		"checked_edges":checked,"invalid_edges":Array(invalid)}
	record.checksum=record_digest(record)
	return record
