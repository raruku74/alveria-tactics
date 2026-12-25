extends SceneTree
## Runs bake.glsl on the graphics card (Vulkan).  Reads and writes plain buffers in one folder; build.py prepares and collects them.
## godot --path godot_project --rendering-method mobile --script res://scenes/biome_02_valgant_hd2d_claude/tools/bake.gd -- <dir>

const HERE: String = "res://scenes/biome_02_valgant_hd2d_claude/tools/"
var rd: RenderingDevice
var pipe: RID
var sets: RID
var shader: RID
var meta: Dictionary


func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0].trim_suffix("/") + "/"
	meta = JSON.parse_string(FileAccess.get_file_as_string(dir + "bake.json"))
	rd = RenderingServer.create_local_rendering_device()
	var src: RDShaderSource = RDShaderSource.new()
	src.source_compute = FileAccess.get_file_as_string(HERE + "bake.glsl").replace("#[compute]", "")
	var spirv: RDShaderSPIRV = rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "":
		printerr(spirv.compile_error_compute)
		quit(1)
		return
	shader = rd.shader_create_from_spirv(spirv)
	pipe = rd.compute_pipeline_create(shader)
	var list: Array[RDUniform] = []
	var out: RID
	var names: Array = ["box", "tri", "idx", "rad", "pts", "out", "lamp", "alb", "lev"]
	for i: int in range(names.size()):
		var data: PackedByteArray
		match names[i]:
			"rad":
				data.resize(int(meta["corners"]) * 16)
			"out":
				data.resize(int(meta["points"]) * 48)
			_:
				data = FileAccess.get_file_as_bytes(dir + names[i] + ".bin")
		var b: RID = rd.storage_buffer_create(data.size(), data)
		if names[i] == "out":
			out = b
		var q: RDUniform = RDUniform.new()
		q.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		q.binding = i
		q.add_id(b)
		list.append(q)
	sets = rd.uniform_set_create(list, shader, 0)
	var n: int = int(meta["points"])
	var c: int = int(meta["corners"])
	var t0: int = Time.get_ticks_msec()
	_run(0, n, 0, 1, int(meta["lamps"]), 1.0, 65536)
	print("[bake] direct ", Time.get_ticks_msec() - t0, " ms")
	_run(2, c, 0, 1, 0, 1.0, 1 << 20)
	for bounce: int in range(2):
		_run(1, c, int(meta["rays1"]), 1, 1, 1.0, 65536)
		_run(2, c, 0, 1, 0, 1.0, 1 << 20)
		print("[bake] bounce ", Time.get_ticks_msec() - t0, " ms")
	var helps: int = int(meta["helps"])
	for h: int in range(helps):
		_run(1, n, int(meta["rays2"]), h + 1, 1 if h == 0 else 0, 1.0 / float(helps), 65536)
	print("[bake] final ", Time.get_ticks_msec() - t0, " ms")
	var f: FileAccess = FileAccess.open(dir + "light.bin", FileAccess.WRITE)
	f.store_buffer(rd.buffer_get_data(out))
	f.close()
	quit(0)


## Windows stops a card that works on one job for two seconds, so the jobs are small and grow only as long as they stay near 120 ms.
func _run(mode: int, total: int, rays: int, seed_no: int, lamps: int, share: float, most: int) -> void:
	var at: int = 0
	var step: int = mini(most, 512 if mode != 2 else most)
	var worst: int = 0
	while at < total:
		var n: int = mini(step, total - at)
		var t: int = Time.get_ticks_usec()
		var push: PackedByteArray = PackedInt32Array([at, n, rays, seed_no, mode, int(meta["depth"]), lamps, int(meta["corners"])]).to_byte_array()
		push.append_array(PackedFloat32Array([meta["sun"][0], meta["sun"][1], meta["sun"][2], share]).to_byte_array())
		var l: int = rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(l, pipe)
		rd.compute_list_bind_uniform_set(l, sets, 0)
		rd.compute_list_set_push_constant(l, push, push.size())
		rd.compute_list_dispatch(l, ceili(float(n) / 64.0), 1, 1)
		rd.compute_list_end()
		rd.submit()
		rd.sync()
		at += n
		var took: float = float(Time.get_ticks_usec() - t) / 1000.0
		worst = maxi(worst, int(took))
		step = clampi(int(float(step) * clampf(120.0 / maxf(took, 1.0), 0.3, 1.6)) / 64 * 64, 64, most)
	print("[bake]   mode ", mode, " longest job ", worst, " ms, last step ", step)
