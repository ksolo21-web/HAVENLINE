extends SceneTree
func _initialize():
	var scenario := OS.get_environment("T10_SPARSE_SCOPE")
	var p := "/tmp/t10-fold/sparse-engine-probe/".path_join(scenario).path_join("one-script.pck")
	if not ProjectSettings.load_resource_pack(p, true):
		print("MOUNT_FAILED", p)
		quit(2)
		return
	var src := FileAccess.open("res://field_opening.gdc", FileAccess.READ)
	if src == null:
		print("OPEN_FAILED", FileAccess.get_open_error())
		quit(3)
		return
	var length := src.get_length()
	var data := src.get_buffer(length)
	var uncompressed := data.slice(12).decompress(data.decode_u32(8), FileAccess.COMPRESSION_ZSTD)
	var evidence := {"scenario": scenario, "indexed_size": length, "read_bytes": data.size(), "tokenizer_version": data.decode_u32(4), "advertised_token_bytes": data.decode_u32(8), "actual_token_bytes": uncompressed.size()}
	print("SPARSE_ENGINE_READ ", JSON.stringify(evidence))
	var expected := 0 if scenario == "stale" else data.decode_u32(8)
	quit(0 if uncompressed.size() == expected else 4)
