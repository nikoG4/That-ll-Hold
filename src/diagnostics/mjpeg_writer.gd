extends RefCounted
## Small indexed RIFF AVI writer, one MJPEG video stream, no audio.
var file: FileAccess
var entries: Array[Vector2i] = []
var riff_size: int
var header_frames: int
var stream_frames: int
var movi_size: int
var movi_start: int
var width: int
var height: int
var fps: int
func tag(value: String) -> void:
	file.store_buffer(value.to_ascii_buffer())
func u32(value: int) -> void:
	file.store_32(value)
func u16(value: int) -> void:
	file.store_16(value)
func patch(at: int, value: int) -> void:
	var end := file.get_position()
	file.seek(at)
	u32(value)
	file.seek(end)
func open(path: String, w: int, h: int, rate: int) -> bool:
	file = FileAccess.open(path,FileAccess.WRITE)
	if file == null:
		return false
	width = w
	height = h
	fps = rate
	tag("RIFF")
	riff_size = file.get_position()
	u32(0)
	tag("AVI ")
	tag("LIST")
	u32(192)
	tag("hdrl")
	tag("avih")
	u32(56)
	u32(int(1000000.0/fps))
	u32(0)
	u32(0)
	u32(0x10)
	header_frames = file.get_position()
	u32(0)
	u32(0)
	u32(1)
	u32(width*height*3)
	u32(width)
	u32(height)
	for i in range(4):
		u32(0)
	tag("LIST")
	u32(116)
	tag("strl")
	tag("strh")
	u32(56)
	tag("vids")
	tag("MJPG")
	u32(0)
	u16(0)
	u16(0)
	u32(0)
	u32(1)
	u32(fps)
	u32(0)
	stream_frames = file.get_position()
	u32(0)
	u32(width*height*3)
	u32(0xffffffff)
	u32(0)
	u16(0)
	u16(0)
	u16(width)
	u16(height)
	tag("strf")
	u32(40)
	u32(40)
	u32(width)
	u32(height)
	u16(1)
	u16(24)
	tag("MJPG")
	u32(width*height*3)
	for i in range(4):
		u32(0)
	tag("LIST")
	movi_size = file.get_position()
	u32(0)
	movi_start = file.get_position()
	tag("movi")
	return true
func append_frame(image: Image) -> void:
	if file == null or image == null or image.is_empty():
		return
	image.resize(width,height,Image.INTERPOLATE_BILINEAR)
	image.convert(Image.FORMAT_RGB8)
	var jpg := image.save_jpg_to_buffer(0.72)
	if jpg.is_empty():
		return
	entries.append(Vector2i(file.get_position()-movi_start,jpg.size()))
	tag("00dc")
	u32(jpg.size())
	file.store_buffer(jpg)
	if jpg.size()%2 != 0:
		file.store_8(0)
func finish() -> int:
	if file == null:
		return 0
	patch(movi_size,file.get_position()-movi_start)
	tag("idx1")
	u32(entries.size()*16)
	for entry in entries:
		tag("00dc")
		u32(0x10)
		u32(entry.x)
		u32(entry.y)
	patch(riff_size,file.get_position()-8)
	patch(header_frames,entries.size())
	patch(stream_frames,entries.size())
	file.flush()
	file.close()
	file = null
	return entries.size()
