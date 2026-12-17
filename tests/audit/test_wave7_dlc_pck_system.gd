extends SceneTree

# Official QA Gate 7 Master Suite -- V3.5.0 Modular DLC (.pck) Streaming System
# Runs cleanly in BOTH Headless and Live Vulkan modes.
# Strictly isolates all DLC disk writes to user://dlc_qa_wave7/ and user://dlc_qa_wave7_srv/
# (never modifies real user://dlc/) and wipes both cleanly on exit.

const QA_DLC_ROOT: String = "user://dlc_qa_wave7"
const QA_SRV_ROOT: String = "user://dlc_qa_wave7_srv"
const SAVE_PATH: String = "user://cttn77_campaign_save.json"
const SHOT_OUT_DIR: String = "C:/Users/Administrator/.gemini/antigravity/brain/ce7b87dc-9243-48d6-b896-951e3a6a42ac"

var _passed: int = 0
var _failed: int = 0

var _manifest_event_count: int = 0
var _last_manifest_ok: bool = false
var _last_error_by_pack: Dictionary = {}
var _verify_event_count: int = 0
var _last_verify_ratio: float = 0.0
var _installed_packs: Array[String] = []
var _deleted_packs: Dictionary = {}
var _rm_closed_count: int = 0


class MockDLCServer extends RefCounted:
	var tcp: TCPServer = TCPServer.new()
	var port: int = 0
	var sessions: Array[Dictionary] = []

	var manifest_json: String = "{}"
	var hd_bytes: PackedByteArray = PackedByteArray()
	var corrupt_bytes: PackedByteArray = PackedByteArray()
	var junk_bytes: PackedByteArray = PackedByteArray()
	var ch01_bytes: PackedByteArray = PackedByteArray()

	var redirect_hits: int = 0
	var hd_hits: int = 0
	var hd_drop_first_request: bool = true
	var hd_drop_offset: int = 0
	var last_hd_range_header: String = ""
	var hd_range_headers_received: Array[String] = []

	func start() -> Error:
		var err: Error = tcp.listen(0, "127.0.0.1")
		if err == OK:
			port = tcp.get_local_port()
		return err

	func stop() -> void:
		for sess in sessions:
			var peer: StreamPeerTCP = sess.get("peer", null) as StreamPeerTCP
			if peer != null:
				peer.disconnect_from_host()
		sessions.clear()
		if tcp.is_listening():
			tcp.stop()
		port = 0

	func poll() -> void:
		if not tcp.is_listening():
			return
		while tcp.is_connection_available():
			var peer: StreamPeerTCP = tcp.take_connection()
			if peer != null:
				peer.set_no_delay(true)
				sessions.append({
					"peer": peer,
					"state": "read_req",
					"req_buf": PackedByteArray(),
					"send_buf": PackedByteArray(),
					"send_pos": 0,
					"slice_size": 65536,
					"linger_frames": 0,
				})

		var keep: Array[Dictionary] = []
		for sess in sessions:
			var peer: StreamPeerTCP = sess["peer"] as StreamPeerTCP
			if peer == null:
				continue
			peer.poll()
			var st_tcp: int = peer.get_status()
			if st_tcp == StreamPeerTCP.STATUS_ERROR or st_tcp == StreamPeerTCP.STATUS_NONE:
				peer.disconnect_from_host()
				continue

			var phase: String = str(sess["state"])
			if phase == "read_req":
				var avail: int = peer.get_available_bytes()
				if avail > 0:
					var got: Array = peer.get_partial_data(avail)
					var g_err: int = int(got[0])
					if g_err != OK:
						peer.disconnect_from_host()
						continue
					var chunk: PackedByteArray = got[1] as PackedByteArray
					var req_buf: PackedByteArray = sess["req_buf"] as PackedByteArray
					req_buf.append_array(chunk)
					sess["req_buf"] = req_buf
					var req_text: String = req_buf.get_string_from_ascii()
					var hdr_end: int = req_text.find("\r\n\r\n")
					if hdr_end >= 0:
						_prepare_response(sess, req_text.substr(0, hdr_end))
						phase = str(sess["state"])
				elif st_tcp == StreamPeerTCP.STATUS_CONNECTING:
					keep.append(sess)
					continue

			if phase == "send_body":
				var send_buf: PackedByteArray = sess["send_buf"] as PackedByteArray
				var send_pos: int = int(sess["send_pos"])
				var slice_size: int = int(sess["slice_size"])
				if send_pos < send_buf.size():
					var end_pos: int = mini(send_pos + slice_size, send_buf.size())
					var to_send: PackedByteArray = send_buf.slice(send_pos, end_pos)
					var put_res: Array = peer.put_partial_data(to_send)
					var p_err: int = int(put_res[0])
					var sent: int = int(put_res[1])
					if p_err != OK:
						peer.disconnect_from_host()
						continue
					send_pos += sent
					sess["send_pos"] = send_pos
				if send_pos >= send_buf.size():
					sess["state"] = "linger"
					phase = "linger"

			if phase == "linger":
				var rem: int = int(sess["linger_frames"])
				if rem <= 0:
					peer.disconnect_from_host()
					continue
				sess["linger_frames"] = rem - 1

			keep.append(sess)
		sessions = keep

	func _prepare_response(sess: Dictionary, header_block: String) -> void:
		var lines: PackedStringArray = header_block.split("\r\n")
		if lines.is_empty():
			sess["state"] = "linger"
			sess["linger_frames"] = 0
			return
		var req_parts: PackedStringArray = lines[0].split(" ")
		var req_path: String = req_parts[1] if req_parts.size() >= 2 else "/"
		var headers: Dictionary = {}
		for i in range(1, lines.size()):
			var sep: int = lines[i].find(":")
			if sep > 0:
				var k: String = lines[i].substr(0, sep).strip_edges().to_lower()
				var v: String = lines[i].substr(sep + 1).strip_edges()
				headers[k] = v

		var out: PackedByteArray = PackedByteArray()
		var slice_size: int = 65536
		var linger: int = 6

		if req_path == "/manifest.json":
			var body: PackedByteArray = manifest_json.to_utf8_buffer()
			var hdr: String = (
				"HTTP/1.1 200 OK\r\n"
				+ "Content-Type: application/json\r\n"
				+ "Content-Length: %d\r\n" % body.size()
				+ "Connection: close\r\n\r\n"
			)
			out.append_array(hdr.to_ascii_buffer())
			out.append_array(body)
		elif req_path == "/dl/hd_redirect":
			redirect_hits += 1
			var hdr_302: String = (
				"HTTP/1.1 302 Found\r\n"
				+ "Location: /cdn/pack_hd_textures.pck\r\n"
				+ "Content-Length: 0\r\n"
				+ "Connection: close\r\n\r\n"
			)
			out.append_array(hdr_302.to_ascii_buffer())
			linger = 8
		elif req_path == "/cdn/pack_hd_textures.pck":
			hd_hits += 1
			var total: int = hd_bytes.size()
			if hd_hits == 1 and hd_drop_first_request:
				hd_drop_offset = int(floor(float(total) * 0.45))
				var partial: PackedByteArray = hd_bytes.slice(0, hd_drop_offset)
				var hdr_drop: String = (
					"HTTP/1.1 200 OK\r\n"
					+ "Content-Type: application/octet-stream\r\n"
					+ "Accept-Ranges: bytes\r\n"
					+ "Content-Length: %d\r\n" % total
					+ "Connection: close\r\n\r\n"
				)
				out.append_array(hdr_drop.to_ascii_buffer())
				out.append_array(partial)
				slice_size = 32768
				linger = 10
			else:
				var range_hdr: String = str(headers.get("range", "")).strip_edges()
				last_hd_range_header = range_hdr
				if not range_hdr.is_empty():
					hd_range_headers_received.append(range_hdr)
				var start_off: int = _parse_range_start(range_hdr)
				if start_off >= 0 and start_off < total and not range_hdr.is_empty():
					var tail: PackedByteArray = hd_bytes.slice(start_off, total)
					var hdr_206: String = (
						"HTTP/1.1 206 Partial Content\r\n"
						+ "Content-Type: application/octet-stream\r\n"
						+ "Accept-Ranges: bytes\r\n"
						+ "Content-Range: bytes %d-%d/%d\r\n" % [start_off, total - 1, total]
						+ "Content-Length: %d\r\n" % tail.size()
						+ "Connection: close\r\n\r\n"
					)
					out.append_array(hdr_206.to_ascii_buffer())
					out.append_array(tail)
				else:
					var hdr_full: String = (
						"HTTP/1.1 200 OK\r\n"
						+ "Content-Type: application/octet-stream\r\n"
						+ "Accept-Ranges: bytes\r\n"
						+ "Content-Length: %d\r\n" % total
						+ "Connection: close\r\n\r\n"
					)
					out.append_array(hdr_full.to_ascii_buffer())
					out.append_array(hd_bytes)
		elif req_path == "/cdn/pack_hd_corrupt.pck":
			var hdr_c: String = (
				"HTTP/1.1 200 OK\r\n"
				+ "Content-Type: application/octet-stream\r\n"
				+ "Content-Length: %d\r\n" % corrupt_bytes.size()
				+ "Connection: close\r\n\r\n"
			)
			out.append_array(hdr_c.to_ascii_buffer())
			out.append_array(corrupt_bytes)
		elif req_path == "/cdn/pack_junk.pck":
			var hdr_j: String = (
				"HTTP/1.1 200 OK\r\n"
				+ "Content-Type: application/octet-stream\r\n"
				+ "Content-Length: %d\r\n" % junk_bytes.size()
				+ "Connection: close\r\n\r\n"
			)
			out.append_array(hdr_j.to_ascii_buffer())
			out.append_array(junk_bytes)
		elif req_path == "/cdn/pack_ch01.pck":
			var hdr_ch: String = (
				"HTTP/1.1 200 OK\r\n"
				+ "Content-Type: application/octet-stream\r\n"
				+ "Content-Length: %d\r\n" % ch01_bytes.size()
				+ "Connection: close\r\n\r\n"
			)
			out.append_array(hdr_ch.to_ascii_buffer())
			out.append_array(ch01_bytes)
		else:
			var body_404: PackedByteArray = "Not Found".to_ascii_buffer()
			var hdr_404: String = (
				"HTTP/1.1 404 Not Found\r\n"
				+ "Content-Type: text/plain\r\n"
				+ "Content-Length: %d\r\n" % body_404.size()
				+ "Connection: close\r\n\r\n"
			)
			out.append_array(hdr_404.to_ascii_buffer())
			out.append_array(body_404)

		sess["send_buf"] = out
		sess["send_pos"] = 0
		sess["slice_size"] = slice_size
		sess["linger_frames"] = linger
		sess["state"] = "send_body"

	func _parse_range_start(range_hdr: String) -> int:
		var lower: String = range_hdr.strip_edges().to_lower()
		if not lower.begins_with("bytes="):
			return -1
		var spec: String = lower.substr(6)
		var dash_idx: int = spec.find("-")
		if dash_idx <= 0:
			return -1
		var start_str: String = spec.substr(0, dash_idx).strip_edges()
		if not start_str.is_valid_int():
			return -1
		return int(start_str)


func _init() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		printerr("[TIMEOUT] test_wave7_dlc_pck_system exceeded 90s watchdog!")
		quit(124)
	)
	call_deferred("_run")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] " + msg)
	else:
		_failed += 1
		printerr("  [FAIL] " + msg)


func _wait_frames(n: int = 4, srv: MockDLCServer = null) -> void:
	for _i in range(n):
		if srv != null:
			srv.poll()
		await process_frame


func _wait_until(predicate: Callable, timeout_sec: float, srv: MockDLCServer = null) -> bool:
	var start_ms: int = Time.get_ticks_msec()
	var limit_ms: int = int(timeout_sec * 1000.0)
	while Time.get_ticks_msec() - start_ms < limit_ms:
		if srv != null:
			srv.poll()
		if bool(predicate.call()):
			return true
		await process_frame
	if srv != null:
		srv.poll()
	return bool(predicate.call())


func _sha256_bytes(data: PackedByteArray) -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish().hex_encode().to_lower()


func _read_file_bytes(path: String) -> PackedByteArray:
	if not FileAccess.file_exists(path):
		return PackedByteArray()
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedByteArray()
	var buf: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	return buf


func _write_file_bytes(path: String, data: PackedByteArray) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(data)
	f.flush()
	f.close()
	return true


func _write_text_file(path: String, content: String) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(content)
	f.flush()
	f.close()
	return true


func _remove_dir_recursive(dir_path: String) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var entry: String = d.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var child: String = dir_path + "/" + entry
			if d.current_is_dir():
				_remove_dir_recursive(child)
			else:
				DirAccess.remove_absolute(child)
		entry = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(dir_path)


func _build_pck(out_pck_path: String, entries: Array) -> Error:
	var packer: PCKPacker = PCKPacker.new()
	var err: Error = packer.pck_start(out_pck_path)
	if err != OK:
		return err
	for item_v in entries:
		var pair: Array = item_v as Array
		var res_target: String = str(pair[0])
		var src_file: String = str(pair[1])
		err = packer.add_file(res_target, src_file)
		if err != OK:
			return err
	return packer.flush(false)


func _save_shot(vp: Viewport, fname: String) -> void:
	await RenderingServer.frame_post_draw
	var tex: ViewportTexture = vp.get_texture()
	if tex == null:
		printerr("  [SHOT FAIL] Null viewport texture for %s" % fname)
		return
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		printerr("  [SHOT FAIL] Empty image for %s" % fname)
		return
	DirAccess.make_dir_recursive_absolute(SHOT_OUT_DIR)
	var full_path: String = SHOT_OUT_DIR + "/" + fname
	var err: Error = img.save_png(full_path)
	if err == OK:
		print("  [SHOT] Saved %s (%dx%d)" % [fname, img.get_width(), img.get_height()])
	else:
		printerr("  [SHOT FAIL] Could not save %s (err=%d)" % [fname, int(err)])


func _on_dlc_manifest_updated(online_ok: bool) -> void:
	_manifest_event_count += 1
	_last_manifest_ok = online_ok


func _on_dlc_pack_error(pack_id: String, error_code: String, _message_vi: String) -> void:
	_last_error_by_pack[pack_id] = error_code


func _on_dlc_verify_progress(_pack_id: String, ratio: float) -> void:
	_verify_event_count += 1
	_last_verify_ratio = ratio


func _on_dlc_pack_installed(pack_id: String) -> void:
	_installed_packs.append(pack_id)


func _on_dlc_pack_deleted(pack_id: String, freed_bytes: int) -> void:
	_deleted_packs[pack_id] = freed_bytes


func _on_rm_closed() -> void:
	_rm_closed_count += 1


func _make_manifest_dict(port: int, engine_ver: String, hd_size: int, hd_sha: String, junk_size: int, junk_sha: String, ch01_size: int, ch01_sha: String, hd_ver: String = "1.0.0") -> Dictionary:
	var base: String = "http://127.0.0.1:%d" % port
	return {
		"manifest_version": 1,
		"updated_at": "2026-12-17T00:00:00Z",
		"engine_version": engine_ver,
		"min_app_version": "3.5.0",
		"release_tag": "dlc-v3.5.0-qa",
		"packs": [
			{
				"id": "pack_hd_textures",
				"title_vi": "Gói Đồ Họa Cao Cấp (PBR 2K & Bầu Trời HD)",
				"description_vi": "Gói kiểm định PBR HD asset-only.",
				"category": "graphics",
				"version": hd_ver,
				"engine_version": engine_ver,
				"size_bytes": hd_size,
				"sha256": hd_sha,
				"download_url": base + "/dl/hd_redirect",
				"replace_files": false,
				"required_for_chapters": [],
				"coming_soon": false,
			},
			{
				"id": "pack_hd_corrupt",
				"title_vi": "Gói Kiểm Định Lỗi SHA-256",
				"description_vi": "Gói cố ý đảo 1 byte để kiểm định từ chối SHA-256.",
				"category": "graphics",
				"version": "1.0.0",
				"engine_version": engine_ver,
				"size_bytes": hd_size,
				"sha256": hd_sha,
				"download_url": base + "/cdn/pack_hd_corrupt.pck",
				"replace_files": false,
				"required_for_chapters": [],
				"coming_soon": false,
			},
			{
				"id": "pack_junk_magic",
				"title_vi": "Gói Kiểm Định Sai Magic GDPC",
				"description_vi": "Gói rác không có header GDPC.",
				"category": "graphics",
				"version": "1.0.0",
				"engine_version": engine_ver,
				"size_bytes": junk_size,
				"sha256": junk_sha,
				"download_url": base + "/cdn/pack_junk.pck",
				"replace_files": false,
				"required_for_chapters": [],
				"coming_soon": false,
			},
			{
				"id": "pack_ch01_xa_mat",
				"title_vi": "Chương 1: Đêm Xa Mát 1977 (DEM)",
				"description_vi": "Gói override chương 1 kiểm định.",
				"category": "chapter",
				"version": "1.0.0",
				"engine_version": engine_ver,
				"size_bytes": ch01_size,
				"sha256": ch01_sha,
				"download_url": base + "/cdn/pack_ch01.pck",
				"replace_files": false,
				"required_for_chapters": [],
				"optional_for_chapters": ["ch01_xa_mat_1977"],
				"coming_soon": false,
			},
			{
				"id": "pack_missing_404",
				"title_vi": "Gói Kiểm Định 404",
				"description_vi": "Đường dẫn không tồn tại.",
				"category": "audio",
				"version": "1.0.0",
				"engine_version": engine_ver,
				"size_bytes": 1024,
				"sha256": "a".repeat(64),
				"download_url": base + "/cdn/404.pck",
				"replace_files": false,
				"required_for_chapters": [],
				"coming_soon": false,
			},
		],
	}


func _run() -> void:
	var is_headless: bool = (DisplayServer.get_name() == "headless")
	print("=== QA GATE 7: V3.5.0 MODULAR DLC .PCK SYSTEM & STREAMING RESUME (headless=%s) ===" % str(is_headless))

	# Snapshot original CampaignState save file so we leave user data untouched
	var had_orig_save: bool = FileAccess.file_exists(SAVE_PATH)
	var orig_save_bytes: PackedByteArray = _read_file_bytes(SAVE_PATH) if had_orig_save else PackedByteArray()

	var dlc: Node = root.get_node_or_null("DLCManager")
	var eb: Node = root.get_node_or_null("EventBus")
	var cs: Node = root.get_node_or_null("CampaignState")
	var catalog: Node = root.get_node_or_null("DataCatalog")
	var audio: Node = root.get_node_or_null("AudioManager")

	# Immediately isolate DLCManager before any network traffic or disk mutations
	_remove_dir_recursive(QA_DLC_ROOT)
	_remove_dir_recursive(QA_SRV_ROOT)
	DirAccess.make_dir_recursive_absolute(QA_DLC_ROOT)
	DirAccess.make_dir_recursive_absolute(QA_SRV_ROOT)

	var srv: MockDLCServer = null
	var main_node: Node = null
	var sub_vp: SubViewport = null
	var rm_ui: Control = null
	var orig_hd_flag: bool = true
	var orig_hq_flag: bool = true

	if dlc != null:
		dlc.call("set_auto_refresh_enabled", false)
		dlc.call("set_free_space_override", -1)
		dlc.call("set_engine_version_override", "")
		dlc.call("set_manifest_url_override", "")
		dlc.call("set_dlc_root_override", QA_DLC_ROOT)

		if dlc.has_signal("dlc_manifest_updated"):
			dlc.connect("dlc_manifest_updated", _on_dlc_manifest_updated)
		if dlc.has_signal("dlc_pack_error"):
			dlc.connect("dlc_pack_error", _on_dlc_pack_error)
		if dlc.has_signal("dlc_verify_progress"):
			dlc.connect("dlc_verify_progress", _on_dlc_verify_progress)
		if dlc.has_signal("dlc_pack_installed"):
			dlc.connect("dlc_pack_installed", _on_dlc_pack_installed)
		if dlc.has_signal("dlc_pack_deleted"):
			dlc.connect("dlc_pack_deleted", _on_dlc_pack_deleted)

	if cs != null:
		orig_hd_flag = bool(cs.get("enable_hd_textures"))
		orig_hq_flag = bool(cs.get("enable_hq_audio"))

	if catalog != null and catalog.has_method("reload_all"):
		catalog.call("reload_all")

	# --------------------------------------------------------------------------
	# 1. CONTRACTS & AUTOLOADS
	# --------------------------------------------------------------------------
	print("[1/5] Contracts, Autoloads & Save v3 Persistence...")
	_assert(dlc != null, "DLCManager autoload active")
	_assert(eb != null, "EventBus autoload active")
	_assert(cs != null, "CampaignState autoload active")
	_assert(catalog != null, "DataCatalog autoload active")
	_assert(audio != null, "AudioManager autoload active")

	_assert(GameConstants.DLC_MAX_PACK_BYTES == 1932735283, "DLC_MAX_PACK_BYTES == 1932735283 (1.8 GiB)")
	_assert(GameConstants.DLC_STORAGE_HEADROOM_BYTES == 268435456, "DLC_STORAGE_HEADROOM_BYTES == 268435456 (256 MiB)")
	_assert(GameConstants.DLC_STREAM_CHUNK_BYTES == 65536, "DLC_STREAM_CHUNK_BYTES == 65536 (64 KiB)")
	_assert(GameConstants.DLC_HASH_CHUNK_BYTES == 1048576, "DLC_HASH_CHUNK_BYTES == 1048576 (1 MiB)")

	if cs != null:
		_assert(int(cs.get("SAVE_VERSION")) >= 4, "CampaignState.SAVE_VERSION >= 4 (got %d)" % int(cs.get("SAVE_VERSION")))
		cs.set("enable_hd_textures", false)
		cs.set("enable_hq_audio", false)
		var saved_ok: bool = bool(cs.call("save_progress"))
		cs.set("enable_hd_textures", true)
		cs.set("enable_hq_audio", true)
		var loaded_ok: bool = bool(cs.call("load_progress"))
		_assert(
			saved_ok and loaded_ok and not bool(cs.get("enable_hd_textures")) and not bool(cs.get("enable_hq_audio")),
			"CampaignState persists enable_hd_textures=false & enable_hq_audio=false"
		)
		cs.set("enable_hd_textures", true)
		cs.set("enable_hq_audio", true)
		cs.call("save_progress")
		cs.set("enable_hd_textures", false)
		cs.set("enable_hq_audio", false)
		cs.call("load_progress")
		_assert(
			bool(cs.get("enable_hd_textures")) and bool(cs.get("enable_hq_audio")),
			"CampaignState persists enable_hd_textures=true & enable_hq_audio=true"
		)
		cs.set("enable_hd_textures", orig_hd_flag)
		cs.set("enable_hq_audio", orig_hq_flag)

	if dlc == null or eb == null or cs == null or catalog == null:
		await _finish_and_quit(dlc, eb, cs, audio, rm_ui, main_node, sub_vp, srv, had_orig_save, orig_save_bytes, orig_hd_flag, orig_hq_flag)
		return

	# --------------------------------------------------------------------------
	# 2. REAL PCKPACKER ASSET-ONLY FIXTURES
	# --------------------------------------------------------------------------
	print("[2/5] Building real Godot 4.7.2 PCKPacker asset-only fixtures...")
	var src_hd_marker: String = QA_SRV_ROOT + "/src_qa_hd_marker.json"
	var hd_marker_payload: String = JSON.stringify({
		"marker": "QA_HD_OK",
		"asset_only": true,
		"pad": "A".repeat(262144),
	})
	_assert(_write_text_file(src_hd_marker, hd_marker_payload), "Wrote ~256 KB HD marker source JSON")

	var hd_pck_path: String = QA_SRV_ROOT + "/pack_hd_textures.pck"
	var hd_pack_err: Error = _build_pck(hd_pck_path, [
		["res://assets/packs/pack_hd_textures/pbr/qa_hd_marker.json", src_hd_marker],
	])
	var hd_bytes: PackedByteArray = _read_file_bytes(hd_pck_path)
	var hd_sha: String = _sha256_bytes(hd_bytes)
	var hd_magic_ok: bool = hd_bytes.size() >= 4 and hd_bytes.slice(0, 4).get_string_from_ascii() == "GDPC"
	_assert(hd_pack_err == OK and hd_magic_ok and hd_bytes.size() > 260000, "Built valid GDPC pack_hd_textures.pck (%d bytes)" % hd_bytes.size())

	var src_ch01_override: String = QA_SRV_ROOT + "/src_chapter_override.json"
	var ch01_override_payload: String = JSON.stringify({"subtitle": "QA_DLC_DEM_OVERRIDE"})
	_assert(_write_text_file(src_ch01_override, ch01_override_payload), "Wrote chapter_override.json source")

	var ch01_pck_path: String = QA_SRV_ROOT + "/pack_ch01_xa_mat.pck"
	var ch01_pack_err: Error = _build_pck(ch01_pck_path, [
		["res://assets/packs/pack_ch01_xa_mat/chapter_override.json", src_ch01_override],
	])
	var ch01_bytes: PackedByteArray = _read_file_bytes(ch01_pck_path)
	var ch01_sha: String = _sha256_bytes(ch01_bytes)
	_assert(ch01_pack_err == OK and ch01_bytes.size() > 64, "Built valid pack_ch01_xa_mat.pck (%d bytes)" % ch01_bytes.size())

	var corrupt_bytes: PackedByteArray = hd_bytes.duplicate()
	if corrupt_bytes.size() > 32:
		var flip_idx: int = corrupt_bytes.size() - 17
		corrupt_bytes[flip_idx] = corrupt_bytes[flip_idx] ^ 0xFF
	_assert(_write_file_bytes(QA_SRV_ROOT + "/pack_hd_corrupt.pck", corrupt_bytes), "Built 1-byte-flipped corrupt .pck fixture")
	_assert(_sha256_bytes(corrupt_bytes) != hd_sha, "Corrupt .pck SHA-256 differs from valid fixture")

	var junk_bytes: PackedByteArray = ("JUNK" + "X".repeat(1020)).to_ascii_buffer()
	var junk_sha: String = _sha256_bytes(junk_bytes)
	_assert(_write_file_bytes(QA_SRV_ROOT + "/pack_junk_magic.pck", junk_bytes), "Built non-GDPC junk fixture (%d bytes)" % junk_bytes.size())

	# --------------------------------------------------------------------------
	# 3. LOCAL TCPSERVER MOCK HTTP SERVER (127.0.0.1:0)
	# --------------------------------------------------------------------------
	print("[3/5] Starting local MockDLCServer on 127.0.0.1:0...")
	var engine_ver: String = str(dlc.call("get_current_engine_version"))
	srv = MockDLCServer.new()
	srv.hd_bytes = hd_bytes
	srv.corrupt_bytes = corrupt_bytes
	srv.junk_bytes = junk_bytes
	srv.ch01_bytes = ch01_bytes
	var srv_err: Error = srv.start()
	_assert(srv_err == OK and srv.port > 0, "MockDLCServer bound to 127.0.0.1:%d" % srv.port)
	if srv_err != OK:
		await _finish_and_quit(dlc, eb, cs, audio, rm_ui, main_node, sub_vp, srv, had_orig_save, orig_save_bytes, orig_hd_flag, orig_hq_flag)
		return

	var manifest_v1: Dictionary = _make_manifest_dict(
		srv.port, engine_ver, hd_bytes.size(), hd_sha, junk_bytes.size(), junk_sha, ch01_bytes.size(), ch01_sha, "1.0.0"
	)
	srv.manifest_json = JSON.stringify(manifest_v1)

	# --------------------------------------------------------------------------
	# 4. END-TO-END DLCMANAGER BEHAVIORAL ASSERTIONS
	# --------------------------------------------------------------------------
	print("[4/5] Running end-to-end DLCManager streaming, resume & security assertions...")

	# 4a. Instant Offline Boot
	var boot_t0: int = Time.get_ticks_msec()
	dlc.call("set_dlc_root_override", QA_DLC_ROOT)
	var boot_ms: int = Time.get_ticks_msec() - boot_t0
	var seed_packs_v: Variant = dlc.call("get_all_packs")
	var seed_count: int = (seed_packs_v as Array).size() if seed_packs_v is Array else 0
	_assert(boot_ms < 250 and seed_count > 0, "Synchronous offline seed load instant (%d ms, %d seed packs)" % [boot_ms, seed_count])

	var prev_m_cnt: int = _manifest_event_count
	var off_t0: int = Time.get_ticks_msec()
	dlc.call("refresh_manifest", "http://127.0.0.1:1/nope.json")
	var off_done: bool = await _wait_until(func() -> bool: return _manifest_event_count > prev_m_cnt, 8.0, srv)
	var off_ms: int = Time.get_ticks_msec() - off_t0
	var after_off_packs: Variant = dlc.call("get_all_packs")
	var after_off_cnt: int = (after_off_packs as Array).size() if after_off_packs is Array else 0
	_assert(off_done and not _last_manifest_ok and bool(dlc.get("is_offline_mode")), "Unreachable manifest enters offline mode cleanly (%d ms)" % off_ms)
	_assert(after_off_cnt > 0, "Seed/cached packs remain accessible while offline (%d packs)" % after_off_cnt)

	# 4b. Manifest Fetch & Cache
	prev_m_cnt = _manifest_event_count
	dlc.call("set_manifest_url_override", "http://127.0.0.1:%d/manifest.json" % srv.port)
	dlc.call("refresh_manifest")
	var on_done: bool = await _wait_until(func() -> bool: return _manifest_event_count > prev_m_cnt, 6.0, srv)
	_assert(on_done and _last_manifest_ok and not bool(dlc.get("is_offline_mode")), "Fetched manifest from mock server (is_offline_mode == false)")
	_assert(FileAccess.file_exists(QA_DLC_ROOT + "/dlc_manifest_cache.json"), "Saved dlc_manifest_cache.json to isolated root")

	# 4c. 302 Redirect + Mid-Transfer Drop at 45%
	_last_error_by_pack.erase("pack_hd_textures")
	var req_ok: bool = bool(dlc.call("request_download", "pack_hd_textures"))
	_assert(req_ok, "request_download('pack_hd_textures') accepted")
	var drop_done: bool = await _wait_until(func() -> bool:
		var st: int = int(dlc.call("get_pack_status", "pack_hd_textures"))
		return st == GameConstants.DLCPackStatus.PAUSED or st == GameConstants.DLCPackStatus.FAILED or st == GameConstants.DLCPackStatus.INSTALLED
	, 10.0, srv)
	var st_after_drop: int = int(dlc.call("get_pack_status", "pack_hd_textures"))
	var err_after_drop: String = str(_last_error_by_pack.get("pack_hd_textures", ""))
	var has_part: bool = bool(dlc.call("has_part_file", "pack_hd_textures"))
	var part_sz: int = int(dlc.call("get_part_file_size", "pack_hd_textures"))
	var part_ratio: float = float(part_sz) / maxf(1.0, float(hd_bytes.size()))
	_assert(srv.redirect_hits >= 1, "Followed 302 redirect (/dl/hd_redirect -> /cdn/pack_hd_textures.pck)")
	_assert(drop_done and st_after_drop == GameConstants.DLCPackStatus.PAUSED, "Mid-transfer drop transitioned pack to PAUSED (got %d)" % st_after_drop)
	_assert(err_after_drop == "ERR_CONNECTION_DROPPED", "Mid-transfer drop emitted ERR_CONNECTION_DROPPED (got '%s')" % err_after_drop)
	_assert(has_part and part_sz > 0 and part_sz < hd_bytes.size(), "Preserved .part file on disk (%d / %d bytes, %.1f%%)" % [part_sz, hd_bytes.size(), part_ratio * 100.0])
	_assert(not FileAccess.file_exists(QA_DLC_ROOT + "/pack_hd_textures.pck"), "No final .pck created prior to completion")

	# 4d. Free-Space Guard (ERR_NO_SPACE)
	_last_error_by_pack.erase("pack_hd_textures")
	dlc.call("set_free_space_override", 1024 * 1024)
	dlc.call("resume_download", "pack_hd_textures")
	await _wait_frames(2, srv)
	var st_nospace: int = int(dlc.call("get_pack_status", "pack_hd_textures"))
	var err_nospace: String = str(_last_error_by_pack.get("pack_hd_textures", ""))
	_assert(st_nospace == GameConstants.DLCPackStatus.FAILED and err_nospace == "ERR_NO_SPACE", "Free-space guard failed with ERR_NO_SPACE (status=%d, err='%s')" % [st_nospace, err_nospace])
	_assert(bool(dlc.call("has_part_file", "pack_hd_textures")) and int(dlc.call("get_part_file_size", "pack_hd_textures")) == part_sz, "ERR_NO_SPACE preserved existing valid .part file")
	dlc.call("set_free_space_override", -1)

	# 4e. True HTTP 206 Range Resume + Chunked SHA-256 + Atomic Rename + Mount
	_last_error_by_pack.erase("pack_hd_textures")
	_verify_event_count = 0
	_last_verify_ratio = 0.0
	srv.last_hd_range_header = ""
	dlc.call("resume_download", "pack_hd_textures")
	var resume_done: bool = await _wait_until(func() -> bool:
		var st: int = int(dlc.call("get_pack_status", "pack_hd_textures"))
		return st == GameConstants.DLCPackStatus.INSTALLED or st == GameConstants.DLCPackStatus.FAILED or st == GameConstants.DLCPackStatus.PAUSED
	, 12.0, srv)
	var st_resumed: int = int(dlc.call("get_pack_status", "pack_hd_textures"))
	var expected_range: String = "bytes=%d-" % part_sz
	_assert(resume_done and st_resumed == GameConstants.DLCPackStatus.INSTALLED, "Resumed download installed cleanly (status=%d, err='%s')" % [st_resumed, str(_last_error_by_pack.get("pack_hd_textures", ""))])
	_assert(srv.last_hd_range_header == expected_range, "Mock server received exact Range header '%s' (got '%s')" % [expected_range, srv.last_hd_range_header])
	_assert(_verify_event_count > 0, "dlc_verify_progress emitted during chunked SHA-256 (%d events, last=%.2f)" % [_verify_event_count, _last_verify_ratio])
	_assert(not bool(dlc.call("has_part_file", "pack_hd_textures")), ".part file removed after atomic rename")
	_assert(FileAccess.file_exists(QA_DLC_ROOT + "/pack_hd_textures.pck"), "Final pack_hd_textures.pck exists on disk")
	_assert(bool(dlc.call("is_pack_mounted", "pack_hd_textures")), "pack_hd_textures is mounted")
	_assert(FileAccess.file_exists("res://assets/packs/pack_hd_textures/pbr/qa_hd_marker.json"), "Mounted .pck exposes res://assets/packs/pack_hd_textures/pbr/qa_hd_marker.json")

	cs.set("enable_hd_textures", true)
	var base_marker_path: String = "res://assets/textures/pbr/qa_hd_marker.json"
	var hd_marker_path: String = "res://assets/packs/pack_hd_textures/pbr/qa_hd_marker.json"
	_assert(str(dlc.call("resolve_asset_path", base_marker_path)) == hd_marker_path, "resolve_asset_path routes to HD pack when enable_hd_textures=true")
	cs.set("enable_hd_textures", false)
	_assert(str(dlc.call("resolve_asset_path", base_marker_path)) == base_marker_path, "resolve_asset_path reverts to base when enable_hd_textures=false")
	cs.set("enable_hd_textures", true)

	# 4f. SHA-256 Mismatch Auto-Wipe, Non-GDPC Magic Rejection & 404 Handling
	_last_error_by_pack.erase("pack_hd_corrupt")
	dlc.call("request_download", "pack_hd_corrupt")
	await _wait_until(func() -> bool:
		var st: int = int(dlc.call("get_pack_status", "pack_hd_corrupt"))
		return st == GameConstants.DLCPackStatus.FAILED or st == GameConstants.DLCPackStatus.INSTALLED
	, 10.0, srv)
	_assert(
		int(dlc.call("get_pack_status", "pack_hd_corrupt")) == GameConstants.DLCPackStatus.FAILED
		and str(_last_error_by_pack.get("pack_hd_corrupt", "")) == "ERR_HASH_MISMATCH",
		"Corrupt 1-byte-flipped .pck rejected with ERR_HASH_MISMATCH (got '%s')" % str(_last_error_by_pack.get("pack_hd_corrupt", ""))
	)
	_assert(
		not bool(dlc.call("has_part_file", "pack_hd_corrupt"))
		and not FileAccess.file_exists(QA_DLC_ROOT + "/pack_hd_corrupt.pck"),
		"Corrupt .part auto-deleted and no .pck created"
	)

	_last_error_by_pack.erase("pack_junk_magic")
	dlc.call("request_download", "pack_junk_magic")
	await _wait_until(func() -> bool:
		var st: int = int(dlc.call("get_pack_status", "pack_junk_magic"))
		return st == GameConstants.DLCPackStatus.FAILED or st == GameConstants.DLCPackStatus.INSTALLED
	, 10.0, srv)
	_assert(
		int(dlc.call("get_pack_status", "pack_junk_magic")) == GameConstants.DLCPackStatus.FAILED
		and str(_last_error_by_pack.get("pack_junk_magic", "")) == "ERR_INVALID_PCK"
		and not bool(dlc.call("has_part_file", "pack_junk_magic")),
		"Non-GDPC junk file rejected with ERR_INVALID_PCK and auto-wiped (got '%s')" % str(_last_error_by_pack.get("pack_junk_magic", ""))
	)

	_last_error_by_pack.erase("pack_missing_404")
	dlc.call("request_download", "pack_missing_404")
	await _wait_until(func() -> bool:
		var st: int = int(dlc.call("get_pack_status", "pack_missing_404"))
		return st == GameConstants.DLCPackStatus.FAILED or st == GameConstants.DLCPackStatus.INSTALLED
	, 10.0, srv)
	_assert(
		int(dlc.call("get_pack_status", "pack_missing_404")) == GameConstants.DLCPackStatus.FAILED
		and str(_last_error_by_pack.get("pack_missing_404", "")) == "ERR_HTTP_404",
		"404 endpoint fails cleanly with ERR_HTTP_404 (got '%s')" % str(_last_error_by_pack.get("pack_missing_404", ""))
	)

	# 4g. Chapter Override + Engine Version Incompatibility Guard
	dlc.call("request_download", "pack_ch01_xa_mat")
	await _wait_until(func() -> bool:
		var st: int = int(dlc.call("get_pack_status", "pack_ch01_xa_mat"))
		return st == GameConstants.DLCPackStatus.INSTALLED or st == GameConstants.DLCPackStatus.FAILED
	, 10.0, srv)
	_assert(int(dlc.call("get_pack_status", "pack_ch01_xa_mat")) == GameConstants.DLCPackStatus.INSTALLED, "pack_ch01_xa_mat installed and mounted")
	var merged_ch01_v: Variant = catalog.call("get_chapter_with_dlc_override", "ch01_xa_mat_1977")
	var merged_ch01: Dictionary = merged_ch01_v as Dictionary if merged_ch01_v is Dictionary else {}
	_assert(str(merged_ch01.get("subtitle", "")) == "QA_DLC_DEM_OVERRIDE", "DataCatalog.get_chapter_with_dlc_override applied chapter_override.json")

	dlc.call("set_engine_version_override", "9.9.9")
	dlc.call("set_dlc_root_override", QA_DLC_ROOT)
	_assert(
		int(dlc.call("get_pack_status", "pack_ch01_xa_mat")) == GameConstants.DLCPackStatus.INCOMPATIBLE_ENGINE
		and not bool(dlc.call("is_pack_mounted", "pack_ch01_xa_mat")),
		"Engine version mismatch marks pack_ch01_xa_mat INCOMPATIBLE_ENGINE (8) and does NOT mount"
	)
	dlc.call("set_engine_version_override", "")

	# 4h. Update Available Detection
	var manifest_v2: Dictionary = _make_manifest_dict(
		srv.port, engine_ver, hd_bytes.size(), "f".repeat(64), junk_bytes.size(), junk_sha, ch01_bytes.size(), ch01_sha, "2.0.0"
	)
	dlc.call("register_mock_manifest_for_test", manifest_v2)
	_assert(
		int(dlc.call("get_pack_status", "pack_hd_textures")) == GameConstants.DLCPackStatus.UPDATE_AVAILABLE,
		"Bumped manifest version/sha256 marks pack_hd_textures UPDATE_AVAILABLE (7)"
	)

	# 4i. Delete Pack & Immediate Storage Release
	var del_v: Variant = dlc.call("delete_pack", "pack_hd_textures")
	var del_res: Dictionary = del_v as Dictionary if del_v is Dictionary else {}
	_assert(bool(del_res.get("ok", false)), "delete_pack('pack_hd_textures') returned ok == true")
	_assert(int(del_res.get("freed_bytes", 0)) == hd_bytes.size(), "delete_pack freed exact %d bytes (got %d)" % [hd_bytes.size(), int(del_res.get("freed_bytes", 0))])
	_assert(not FileAccess.file_exists(QA_DLC_ROOT + "/pack_hd_textures.pck"), "pack_hd_textures.pck removed from disk")
	_assert(int(dlc.call("get_pack_status", "pack_hd_textures")) == GameConstants.DLCPackStatus.NOT_INSTALLED, "Deleted pack status reverted to NOT_INSTALLED")
	_assert(str(dlc.call("resolve_asset_path", base_marker_path)) == base_marker_path, "resolve_asset_path immediately reverts to base after delete")

	# Also remove pack_ch01_xa_mat before UI tests
	dlc.call("delete_pack", "pack_ch01_xa_mat")

	# --------------------------------------------------------------------------
	# 5. MAIN.GD INTERCEPT, IOS DOUBLE-TOUCH IMMUNITY & LIVE VULKAN CAPTURES
	# --------------------------------------------------------------------------
	print("[5/5] Testing Main.gd missing-chapter intercept, iOS double-touch immunity & UI captures...")
	var vp: Viewport = root
	if not is_headless:
		DisplayServer.window_set_size(Vector2i(1280, 720))
		sub_vp = SubViewport.new()
		sub_vp.name = "QAWave7SubViewport"
		sub_vp.size = Vector2i(1280, 720)
		sub_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		sub_vp.own_world_3d = true
		sub_vp.handle_input_locally = true
		root.add_child(sub_vp)
		vp = sub_vp

	var main_ps: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	main_node = main_ps.instantiate() if main_ps != null else null
	_assert(main_node != null, "Instantiated res://scenes/Main.tscn")
	if main_node != null:
		vp.add_child(main_node)
		await _wait_frames(6, srv)

		var main_menu: Control = main_node.call("get_main_menu") as Control
		rm_ui = main_node.call("get_resource_manager_ui") as Control
		_assert(main_menu != null and rm_ui != null, "Main exposes MainMenuScene and ResourceManagerUI (layer 55)")

		var rm_layer: CanvasLayer = rm_ui.get_parent() as CanvasLayer if rm_ui != null else null
		_assert(rm_layer != null and rm_layer.layer == 55 and rm_layer.process_mode == Node.PROCESS_MODE_ALWAYS, "ResourceManagerUI mounted on CanvasLayer(layer=55, PROCESS_MODE_ALWAYS)")
		_assert(rm_layer != null and not rm_layer.visible and not rm_ui.visible, "ResourceManagerUI initially hidden")

		# Missing-chapter-pack intercept
		var intercept_manifest: Dictionary = {
			"manifest_version": 1,
			"updated_at": "2026-12-17T00:00:00Z",
			"engine_version": engine_ver,
			"min_app_version": "3.5.0",
			"release_tag": "dlc-v3.5.0-qa",
			"packs": [
				{
					"id": "pack_ch02_test",
					"title_vi": "Chương 2: Lò Gò 1977 (Bản Đồ Thực Địa DEM)",
					"description_vi": "Gói địa hình rừng Lò Gò kiểm định chặn tải chương.",
					"category": "chapter",
					"version": "1.0.0",
					"engine_version": engine_ver,
					"size_bytes": 241172480,
					"sha256": "b".repeat(64),
					"download_url": "http://127.0.0.1:%d/cdn/404.pck" % srv.port,
					"replace_files": false,
					"required_for_chapters": ["ch02_lo_go_1977"],
					"coming_soon": false,
				},
			],
		}
		dlc.call("register_mock_manifest_for_test", intercept_manifest)
		await _wait_frames(2, srv)

		main_menu.emit_signal("deploy_chapter_requested", "ch02_lo_go_1977")
		await _wait_frames(3, srv)
		_assert(rm_ui != null and bool(rm_ui.call("is_prompt_visible")), "deploy_chapter_requested('ch02_lo_go_1977') opens missing-chapter prompt")
		_assert(rm_layer != null and rm_layer.visible and rm_ui.is_visible_in_tree(), "ResourceManagerLayer visible in tree for prompt")
		_assert(main_node.call("get_active_battle") == null, "BattleLevel was NOT launched when chapter pack is missing")

		rm_ui.call("close_manager")
		await _wait_frames(2, srv)
		_assert(not bool(rm_ui.call("is_prompt_visible")) and not rm_layer.visible, "Closing prompt hides ResourceManagerLayer")

		# Settings temporary hide/restore around EventBus.request_open_resource_manager
		var settings_ui: Control = main_node.call("get_settings_ui") as Control
		if settings_ui != null and settings_ui.has_method("open_settings_only"):
			settings_ui.call("open_settings_only")
			await _wait_frames(2, srv)
			eb.emit_signal("request_open_resource_manager", "", false)
			await _wait_frames(2, srv)
			_assert(not settings_ui.visible and rm_ui.visible, "Opening ResourceManagerUI hides open MenuSettingsUI")
			rm_ui.call("close_manager")
			await _wait_frames(2, srv)
			_assert(settings_ui.visible and not rm_ui.visible, "Closing ResourceManagerUI restores MenuSettingsUI")
			if settings_ui.has_method("close_panel"):
				settings_ui.call("close_panel")
			await _wait_frames(2, srv)

		# iOS DEVICE_ID_EMULATION double-touch immunity on Back button
		OS.delay_msec(180)
		eb.emit_signal("request_open_resource_manager", "", false)
		await _wait_frames(5, srv)
		_rm_closed_count = 0
		if not rm_ui.is_connected("manager_closed", _on_rm_closed):
			rm_ui.connect("manager_closed", _on_rm_closed)

		var back_rect: Rect2 = rm_ui.call("get_back_button_rect") as Rect2
		var back_local: Vector2 = back_rect.get_center()
		var back_screen: Vector2 = rm_ui.get_global_transform_with_canvas() * back_local
		_assert(back_rect.size.x > 10.0 and back_rect.size.y > 10.0, "Back button rect resolved (%.0fx%.0f)" % [back_rect.size.x, back_rect.size.y])

		# Verify emulated-only mouse events (DEVICE_ID_EMULATION) are ignored before real touch
		var mb_only_down: InputEventMouseButton = InputEventMouseButton.new()
		mb_only_down.device = InputEvent.DEVICE_ID_EMULATION
		mb_only_down.button_index = MOUSE_BUTTON_LEFT
		mb_only_down.pressed = true
		mb_only_down.position = back_local
		rm_ui.call("_input", mb_only_down)
		rm_ui.call("_gui_input", mb_only_down)

		var mb_only_up: InputEventMouseButton = InputEventMouseButton.new()
		mb_only_up.device = InputEvent.DEVICE_ID_EMULATION
		mb_only_up.button_index = MOUSE_BUTTON_LEFT
		mb_only_up.pressed = false
		mb_only_up.position = back_local
		rm_ui.call("_input", mb_only_up)
		rm_ui.call("_gui_input", mb_only_up)
		_assert(_rm_closed_count == 0 and rm_ui.visible, "Emulated-only DEVICE_ID_EMULATION mouse click ignored on ResourceManagerUI")

		# Inject paired ScreenTouch + emulated MouseButton (DEVICE_ID_EMULATION) per project Wave 4/6 convention
		var st_down: InputEventScreenTouch = InputEventScreenTouch.new()
		st_down.index = 0
		st_down.pressed = true
		st_down.position = back_screen
		rm_ui.call("_input", st_down)

		var mb_down: InputEventMouseButton = InputEventMouseButton.new()
		mb_down.device = InputEvent.DEVICE_ID_EMULATION
		mb_down.button_index = MOUSE_BUTTON_LEFT
		mb_down.pressed = true
		mb_down.position = back_local
		rm_ui.call("_input", mb_down)
		rm_ui.call("_gui_input", mb_down)

		var st_up: InputEventScreenTouch = InputEventScreenTouch.new()
		st_up.index = 0
		st_up.pressed = false
		st_up.position = back_screen
		rm_ui.call("_input", st_up)

		var mb_up: InputEventMouseButton = InputEventMouseButton.new()
		mb_up.device = InputEvent.DEVICE_ID_EMULATION
		mb_up.button_index = MOUSE_BUTTON_LEFT
		mb_up.pressed = false
		mb_up.position = back_local
		rm_ui.call("_input", mb_up)
		rm_ui.call("_gui_input", mb_up)

		await _wait_frames(3, srv)
		_assert(_rm_closed_count == 1, "iOS DEVICE_ID_EMULATION double-touch on Back emitted manager_closed EXACTLY ONCE (got %d)" % _rm_closed_count)
		if rm_ui.is_connected("manager_closed", _on_rm_closed):
			rm_ui.disconnect("manager_closed", _on_rm_closed)

		# Live Vulkan Visual Captures (skipped in headless)
		if not is_headless and sub_vp != null:
			print("[SHOTS] Capturing 4 Live Vulkan v3.5.0 QA screenshots...")
			var showcase_manifest: Dictionary = {
				"manifest_version": 1,
				"updated_at": "2026-12-17T00:00:00Z",
				"engine_version": engine_ver,
				"min_app_version": "3.5.0",
				"release_tag": "dlc-v3.5.0",
				"packs": [
					{
						"id": "pack_hd_textures",
						"title_vi": "Gói Đồ Họa Cao Cấp (PBR 2K & Bầu Trời HD)",
						"description_vi": "Nâng cấp bề mặt địa hình, vũ khí, công sự lên chuẩn PBR 2K nén ASTC tối ưu cho Apple Metal.",
						"category": "graphics",
						"version": "1.0.0",
						"engine_version": engine_ver,
						"size_bytes": 184549376,
						"sha256": "1".repeat(64),
						"download_url": "http://127.0.0.1:%d/cdn/404.pck" % srv.port,
						"replace_files": true,
						"required_for_chapters": [],
						"coming_soon": false,
					},
					{
						"id": "pack_ch01_xa_mat",
						"title_vi": "Chương 1: Đêm Xa Mát 1977 (Bản Đồ Thực Địa DEM)",
						"description_vi": "Gói địa hình vệ tinh & công sự chi tiết khu vực cửa khẩu biên giới Xa Mát, Tân Biên.",
						"category": "chapter",
						"version": "1.0.0",
						"engine_version": engine_ver,
						"size_bytes": 262144000,
						"sha256": "2".repeat(64),
						"download_url": "http://127.0.0.1:%d/cdn/404.pck" % srv.port,
						"replace_files": false,
						"required_for_chapters": [],
						"coming_soon": false,
					},
					{
						"id": "pack_audio_hq",
						"title_vi": "Gói Âm Thanh Không Gian & Lồng Tiếng Bộ Đàm Việt",
						"description_vi": "Giọng hô lệnh Tiểu đội 3 qua vô tuyến PRC-25 và âm trường rừng mưa chất lượng cao.",
						"category": "audio",
						"version": "1.0.0",
						"engine_version": engine_ver,
						"size_bytes": 94371840,
						"sha256": "3".repeat(64),
						"download_url": "http://127.0.0.1:%d/cdn/404.pck" % srv.port,
						"replace_files": true,
						"required_for_chapters": [],
						"coming_soon": false,
					},
					{
						"id": "pack_ch03_ba_chuc",
						"title_vi": "Chương 3: Ba Chúc 1978 (Bản Đồ Thực Địa DEM)",
						"description_vi": "Gói địa hình núi Tượng & khu dân cư Ba Chúc yêu cầu cập nhật tương thích Engine %s." % engine_ver,
						"category": "chapter",
						"version": "1.0.0",
						"engine_version": "4.6.0",
						"size_bytes": 220200960,
						"sha256": "4".repeat(64),
						"download_url": "http://127.0.0.1:%d/cdn/404.pck" % srv.port,
						"replace_files": false,
						"required_for_chapters": [],
						"coming_soon": false,
					},
				],
			}
			dlc.call("register_mock_manifest_for_test", showcase_manifest)
			dlc.call("set_free_space_override", 19756849562)
			dlc.set("is_offline_mode", false)
			cs.set("enable_hd_textures", true)

			var inst_map: Dictionary = {
				"pack_hd_textures": {
					"version": "1.0.0",
					"engine_version": engine_ver,
					"sha256": "1".repeat(64),
					"size_bytes": 184549376,
					"replace_files": true,
					"category": "graphics",
				},
			}
			dlc.set("_installed_state", inst_map)
			dlc.set("_pack_status", {
				"pack_hd_textures": GameConstants.DLCPackStatus.INSTALLED,
				"pack_ch01_xa_mat": GameConstants.DLCPackStatus.DOWNLOADING,
				"pack_audio_hq": GameConstants.DLCPackStatus.NOT_INSTALLED,
				"pack_ch03_ba_chuc": GameConstants.DLCPackStatus.INCOMPATIBLE_ENGINE,
			})
			eb.emit_signal("dlc_manifest_updated", true)
			if main_menu.has_method("refresh_dlc_badge"):
				main_menu.call("refresh_dlc_badge")
			await _wait_frames(8, srv)

			# Shot 01: Main Menu with QUAN LY TAI NGUYEN button + amber update badge dot
			await _save_shot(vp, "qa_v35_01_main_menu_dlc_btn_1280x720.png")

			# Shot 02: ResourceManagerUI 1280x720 with all 4 showcase states
			eb.emit_signal("request_open_resource_manager", "", false)
			await _wait_frames(2, srv)
			eb.emit_signal("dlc_download_progress", "pack_ch01_xa_mat", 110100480, 262144000, 13002342.4)
			rm_ui.call("refresh_ui")
			await _wait_frames(8, srv)
			await _save_shot(vp, "qa_v35_02_resource_manager_states_1280x720.png")

			# Shot 03: ResourceManagerUI iPhone 19.5:9 (1170x540)
			DisplayServer.window_set_size(Vector2i(1170, 540))
			sub_vp.size = Vector2i(1170, 540)
			await _wait_frames(8, srv)
			await _save_shot(vp, "qa_v35_03_resource_manager_iphone_19_5_9.png")

			# Shot 04: Missing-chapter-pack modal popup over Main Menu (1280x720)
			DisplayServer.window_set_size(Vector2i(1280, 720))
			sub_vp.size = Vector2i(1280, 720)
			rm_ui.call("close_manager")
			dlc.set("_installed_state", {})
			dlc.call("register_mock_manifest_for_test", intercept_manifest)
			await _wait_frames(4, srv)
			main_menu.emit_signal("deploy_chapter_requested", "ch02_lo_go_1977")
			await _wait_frames(8, srv)
			await _save_shot(vp, "qa_v35_04_missing_chapter_prompt_1280x720.png")
			rm_ui.call("close_manager")
			await _wait_frames(2, srv)

	await _finish_and_quit(dlc, eb, cs, audio, rm_ui, main_node, sub_vp, srv, had_orig_save, orig_save_bytes, orig_hd_flag, orig_hq_flag)


func _finish_and_quit(
	dlc: Node,
	_eb: Node,
	cs: Node,
	audio: Node,
	rm_ui: Control,
	main_node: Node,
	sub_vp: SubViewport,
	srv: MockDLCServer,
	had_orig_save: bool,
	orig_save_bytes: PackedByteArray,
	orig_hd_flag: bool,
	orig_hq_flag: bool
) -> void:
	if srv != null:
		srv.stop()

	if is_instance_valid(rm_ui) and rm_ui.is_connected("manager_closed", _on_rm_closed):
		rm_ui.disconnect("manager_closed", _on_rm_closed)

	if is_instance_valid(main_node):
		var mp: Node = main_node.get_parent()
		if mp != null:
			mp.remove_child(main_node)
		main_node.queue_free()

	if is_instance_valid(sub_vp):
		var sp: Node = sub_vp.get_parent()
		if sp != null:
			sp.remove_child(sub_vp)
		sub_vp.queue_free()

	if is_instance_valid(audio) and audio.has_method("stop_all_gameplay_audio"):
		audio.call("stop_all_gameplay_audio")

	if is_instance_valid(dlc):
		if dlc.is_connected("dlc_manifest_updated", _on_dlc_manifest_updated):
			dlc.disconnect("dlc_manifest_updated", _on_dlc_manifest_updated)
		if dlc.is_connected("dlc_pack_error", _on_dlc_pack_error):
			dlc.disconnect("dlc_pack_error", _on_dlc_pack_error)
		if dlc.is_connected("dlc_verify_progress", _on_dlc_verify_progress):
			dlc.disconnect("dlc_verify_progress", _on_dlc_verify_progress)
		if dlc.is_connected("dlc_pack_installed", _on_dlc_pack_installed):
			dlc.disconnect("dlc_pack_installed", _on_dlc_pack_installed)
		if dlc.is_connected("dlc_pack_deleted", _on_dlc_pack_deleted):
			dlc.disconnect("dlc_pack_deleted", _on_dlc_pack_deleted)
		if dlc.has_method("_cancel_in_flight_without_deleting"):
			dlc.call("_cancel_in_flight_without_deleting")
		dlc.call("set_free_space_override", -1)
		dlc.call("set_manifest_url_override", "")
		dlc.set("_installed_state", {})
		dlc.set("_active_packs", {})
		dlc.set("_pack_status", {})
		dlc.set("_engine_version_override", "")

	if is_instance_valid(cs):
		cs.set("enable_hd_textures", orig_hd_flag)
		cs.set("enable_hq_audio", orig_hq_flag)
	if had_orig_save:
		_write_file_bytes(SAVE_PATH, orig_save_bytes)
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)

	await _wait_frames(3)
	_remove_dir_recursive(QA_DLC_ROOT)
	_remove_dir_recursive(QA_SRV_ROOT)
	await _wait_frames(2)

	print("=== QA GATE 7 SUMMARY: PASSED=%d  FAILED=%d ===" % [_passed, _failed])
	if _failed == 0:
		print("[PASS] QA GATE 7 (V3.5.0 MODULAR DLC .PCK SYSTEM) PASSED!")
	else:
		printerr("[FAIL] QA GATE 7 FAILED WITH %d ERROR(S)!" % _failed)
	quit(0 if _failed == 0 else 1)
