extends RefCounted
## Full, independently decodable world frames. Never queue stale snapshots in
## an ordered relay stream: at most three frames await the receiver's ACK.
const MAX_IN_FLIGHT := 3
const MAX_FLIGHT_BYTES := 49152
const MAX_RAW_BYTES := 2097152
const MAX_PACKET_BYTES := 524288
const ARGUMENT_COUNT := 14
var sequence := 0
var pending: Dictionary = {}

static func encode(arguments: Array) -> PackedByteArray:
	var raw := var_to_bytes(arguments)
	if raw.size() > MAX_RAW_BYTES: return PackedByteArray()
	var packet := PackedByteArray()
	packet.resize(4)
	packet.encode_u32(0,raw.size())
	packet.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return packet if packet.size() <= MAX_PACKET_BYTES else PackedByteArray()

static func decode(packet: PackedByteArray) -> Array:
	if packet.size() < 5 or packet.size() > MAX_PACKET_BYTES: return []
	var size := packet.decode_u32(0)
	if size < 1 or size > MAX_RAW_BYTES: return []
	var raw := packet.slice(4).decompress(size,FileAccess.COMPRESSION_ZSTD)
	if raw.size() != size: return []
	# Objects are deliberately disabled; only the host's ordinary Variant data.
	var arguments: Variant = bytes_to_var(raw)
	if not arguments is Array or arguments.size() != ARGUMENT_COUNT: return []
	return arguments

func available(peer: int,size: int=1) -> bool:
	var frames: Dictionary = pending.get(peer,{})
	# One large initial state must be able to make progress by itself.
	if frames.is_empty(): return true
	if frames.size() >= MAX_IN_FLIGHT: return false
	var bytes := 0
	for pending_size: int in frames.values(): bytes += pending_size
	return bytes+size <= MAX_FLIGHT_BYTES

func sent(peer: int,serial: int,size: int) -> void:
	if not pending.has(peer): pending[peer] = {}
	pending[peer][serial] = size

func acknowledge(peer: int,serial: int) -> void:
	if pending.has(peer): pending[peer].erase(serial)

func forget(peer: int) -> void:
	pending.erase(peer)

func clear() -> void:
	pending.clear()
	# Retain the serial across expeditions so delayed ACKs cannot free a newer
	# frame. Leave() may reconnect to the same server ID before old callbacks end.
