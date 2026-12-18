extends Node

# JetSam-Safe Streaming Modular DLC (.pck) Manager (Autoload: DLCManager)
# Supports 100% instant offline boot, non-blocking HTTPClient 64 KB chunk streaming,
# HTTP 301/302/303/307/308 redirect following, true HTTP Range (206) resume without
# truncation, mid-transfer drop recovery, 256 MiB free-space guard, time-sliced
# 1 MiB SHA-256 verification, GDPC magic validation, atomic rename, engine-version
# compatibility gating, and explicit HD texture / HQ audio / chapter override routing.

# Mirrors GameConstants.DLCPackStatus exact numeric values for parallel-safe isolation.
enum PackStatus {
	NOT_INSTALLED = 0,
	QUEUED = 1,
	CHECKING_SPACE = 2,
	DOWNLOADING = 3,
	PAUSED = 4,
	VERIFYING_HASH = 5,
	INSTALLED = 6,
	UPDATE_AVAILABLE = 7,
	INCOMPATIBLE_ENGINE = 8,
	FAILED = 9,
}

enum _StreamPhase {
	IDLE = 0,
	CONNECTING = 1,
	REQUESTING = 2,
	READING_BODY = 3,
}

const DEFAULT_DLC_ROOT: String = "user://dlc"
const DEFAULT_MANIFEST_URL: String = "https://raw.githubusercontent.com/Nguyen-Thong-Dev/chientruongtaynam77/main/dlc_manifest.json"
const SEED_CATALOG_PATH: String = "res://data/dlc_catalog_seed.json"
const MANIFEST_CACHE_FILENAME: String = "dlc_manifest_cache.json"
const STATE_FILENAME: String = "dlc_state.json"

const MAX_PACK_SIZE_BYTES: int = 1932735283 # 1.8 GiB hard guard (< 2 GB GitHub Releases limit)
const MIN_FREE_SPACE_HEADROOM_BYTES: int = 268435456 # 256 MiB iOS safety headroom
const MANIFEST_TIMEOUT_SEC: float = 6.0
const STREAM_STALL_TIMEOUT_SEC: float = 20.0
const MAX_REDIRECTS: int = 8
const DOWNLOAD_CHUNK_BYTES: int = 65536 # 64 KB fixed chunk buffer
const MAX_CHUNKS_PER_FRAME: int = 16 # Up to 1 MiB/frame (50+ MB/s at 60 FPS, < 256 KB RAM)
const HASH_BLOCK_BYTES: int = 1048576 # 1 MiB SHA-256 slice
const MAX_HASH_BLOCKS_PER_FRAME: int = 8 # Up to 8 MiB/frame to avoid iOS Watchdog stalls
const PROGRESS_EMIT_INTERVAL_SEC: float = 0.2
const USER_AGENT: String = "ChienTruongTayNam77-Godot/4.0.0"

const PACK_ID_HD_TEXTURES: String = "pack_hd_textures"
const PACK_ID_AUDIO_HQ: String = "pack_audio_hq"
const PACK_ID_CH01_XA_MAT: String = "pack_ch01_xa_mat"

const _GDPC_B0: int = 71 # 'G'
const _GDPC_B1: int = 68 # 'D'
const _GDPC_B2: int = 80 # 'P'
const _GDPC_B3: int = 67 # 'C'

# Direct signals mirroring EventBus DLC signals so callers can connect to either.
signal dlc_manifest_updated(online_ok: bool)
signal dlc_pack_status_changed(pack_id: String, status: int)
signal dlc_download_progress(pack_id: String, bytes_done: int, bytes_total: int, speed_bps: float)
signal dlc_verify_progress(pack_id: String, ratio: float)
signal dlc_pack_installed(pack_id: String)
signal dlc_pack_deleted(pack_id: String, freed_bytes: int)
signal dlc_pack_error(pack_id: String, error_code: String, message_vi: String)

# Public read-only runtime telemetry
var current_engine_version: String = ""
var is_offline_mode: bool = false
var is_refreshing_manifest: bool = false
var manifest_version: int = 0
var manifest_updated_at: String = ""
var manifest_engine_version: String = ""
var min_app_version: String = ""
var release_tag: String = ""

# Configurable overrides for deterministic QA / test isolation
var _dlc_root: String = DEFAULT_DLC_ROOT
var _manifest_url_override: String = ""
var _free_space_override: int = -1
var _engine_version_override: String = ""
var _auto_refresh_enabled: bool = true

# Catalog & persistent installation registries
var _manifest_packs: Dictionary = {} # pack_id: String -> Dictionary
var _pack_order: Array[String] = [] # preserves manifest order
var _installed_state: Dictionary = {} # pack_id: String -> Dictionary
var _active_packs: Dictionary = {} # pack_id: String -> bool (installed + mounted + not deleted)
var _mounted_this_session: Dictionary = {} # pack_id: String -> bool (loaded into PackedData this process)
var _pack_status: Dictionary = {} # pack_id: String -> int (PackStatus)
var _pack_errors: Dictionary = {} # pack_id: String -> String (last Vietnamese error message)

# Manifest fetcher (non-threaded HTTPRequest for clean fast teardown)
var _manifest_http: HTTPRequest = null

# Download queue & active streaming state machine
var _download_queue: Array[String] = []
var _active_pack_id: String = ""
var _http_client: HTTPClient = null
var _part_file: FileAccess = null
var _stream_phase: int = _StreamPhase.IDLE
var _active_url: String = ""
var _active_path_and_query: String = "/"
var _expected_url: String = ""
var _expected_version: String = ""
var _expected_sha256: String = ""
var _expected_size: int = 0
var _resume_offset: int = 0
var _bytes_done: int = 0
var _bytes_total: int = 0
var _speed_bps: float = 0.0
var _speed_sample_bytes: int = 0
var _speed_sample_elapsed: float = 0.0
var _progress_emit_elapsed: float = 0.0
var _stall_elapsed: float = 0.0
var _redirect_count: int = 0
var _retried_from_zero: bool = false

# Time-sliced SHA-256 verification state
var _is_verifying: bool = false
var _hash_ctx: HashingContext = null
var _hash_file: FileAccess = null
var _hash_total_bytes: int = 0
var _hash_done_bytes: int = 0
var _verify_ratio: float = 0.0

# Screen keep-on tracking
var _keep_screen_on_active: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _dlc_root == DEFAULT_DLC_ROOT:
		_dlc_root = _get_gc_string("DLC_DEFAULT_ROOT_DIR", DEFAULT_DLC_ROOT).rstrip("/\\")
		if _dlc_root.is_empty():
			_dlc_root = DEFAULT_DLC_ROOT
	current_engine_version = get_current_engine_version()
	_ensure_dlc_root()
	_load_initial_catalog_and_state()
	set_process(true)

	var url: String = get_manifest_url()
	if _auto_refresh_enabled and not url.is_empty():
		refresh_manifest()


func _process(delta: float) -> void:
	if _active_pack_id.is_empty():
		return
	if _is_verifying:
		_process_verification()
		return
	if _stream_phase != _StreamPhase.IDLE:
		_process_stream(delta)


func _exit_tree() -> void:
	_close_hash_state()
	_close_part_file()
	_close_http_client()
	_active_pack_id = ""
	_download_queue.clear()
	_reset_transfer_counters()
	_set_keep_screen_on(false)

	if _manifest_http != null:
		if is_instance_valid(_manifest_http):
			if _manifest_http.request_completed.is_connected(_on_manifest_request_completed):
				_manifest_http.request_completed.disconnect(_on_manifest_request_completed)
			_manifest_http.cancel_request()
			if _manifest_http.get_parent() == self:
				remove_child(_manifest_http)
			if not _manifest_http.is_queued_for_deletion():
				_manifest_http.free()
		_manifest_http = null

	is_refreshing_manifest = false
	_manifest_packs.clear()
	_pack_order.clear()
	_installed_state.clear()
	_active_packs.clear()
	_mounted_this_session.clear()
	_pack_status.clear()
	_pack_errors.clear()


# --- Test Isolation & Configuration Overrides ---

func set_dlc_root_override(dir_path: String) -> void:
	_cancel_in_flight_without_deleting()
	var cleaned: String = dir_path.strip_edges().rstrip("/\\")
	_dlc_root = cleaned if not cleaned.is_empty() else DEFAULT_DLC_ROOT
	_ensure_dlc_root()
	_manifest_packs.clear()
	_pack_order.clear()
	_installed_state.clear()
	_active_packs.clear()
	_mounted_this_session.clear()
	_pack_status.clear()
	_pack_errors.clear()
	manifest_version = 0
	manifest_updated_at = ""
	manifest_engine_version = ""
	min_app_version = ""
	release_tag = ""
	_load_initial_catalog_and_state()


func set_manifest_url_override(url: String) -> void:
	_manifest_url_override = url.strip_edges()


func set_free_space_override(bytes_override: int) -> void:
	_free_space_override = bytes_override


func set_engine_version_override(ver: String) -> void:
	_engine_version_override = ver.strip_edges()
	current_engine_version = get_current_engine_version()
	if not _installed_state.is_empty() or not _manifest_packs.is_empty():
		_revalidate_installed_packs(true)
		_recompute_all_statuses(true)


func set_auto_refresh_enabled(enabled: bool) -> void:
	_auto_refresh_enabled = enabled


func get_manifest_url() -> String:
	if not _manifest_url_override.is_empty():
		return _manifest_url_override
	return _get_gc_string("DLC_MANIFEST_URL", DEFAULT_MANIFEST_URL)


func register_mock_manifest_for_test(manifest_dict: Dictionary) -> void:
	var ok: bool = _apply_manifest_dict(manifest_dict, true, "")
	if ok:
		is_offline_mode = false
	_emit_manifest_updated(ok)


func get_active_download_id() -> String:
	return _active_pack_id


func has_part_file(pack_id: String) -> bool:
	if pack_id.is_empty():
		return false
	return FileAccess.file_exists(_get_part_path(pack_id))


func get_part_file_size(pack_id: String) -> int:
	if pack_id.is_empty():
		return 0
	if pack_id == _active_pack_id and _part_file != null:
		return maxi(_bytes_done, int(_part_file.get_length()))
	return _get_file_size(_get_part_path(pack_id))


# --- Public Manifest & Catalog API ---

func refresh_manifest(custom_url: String = "") -> void:
	var target_url: String = custom_url.strip_edges()
	if target_url.is_empty():
		target_url = get_manifest_url()
	if target_url.is_empty() or not is_inside_tree():
		is_refreshing_manifest = false
		is_offline_mode = true
		_emit_manifest_updated(false)
		return

	if _manifest_http == null or not is_instance_valid(_manifest_http):
		_manifest_http = HTTPRequest.new()
		_manifest_http.name = "ManifestHTTPRequest"
		_manifest_http.use_threads = false
		_manifest_http.timeout = _get_gc_float("DLC_MANIFEST_TIMEOUT_SEC", MANIFEST_TIMEOUT_SEC)
		_manifest_http.max_redirects = _get_gc_int("DLC_MAX_REDIRECTS", MAX_REDIRECTS)
		_manifest_http.accept_gzip = true
		_manifest_http.request_completed.connect(_on_manifest_request_completed)
		add_child(_manifest_http)
	else:
		_manifest_http.cancel_request()

	is_refreshing_manifest = true
	var headers: PackedStringArray = PackedStringArray([
		"User-Agent: " + USER_AGENT,
		"Accept: application/json",
	])
	var err: Error = _manifest_http.request(target_url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		is_refreshing_manifest = false
		is_offline_mode = true
		_emit_manifest_updated(false)


func get_all_packs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen: Dictionary = {}
	for pack_id in _pack_order:
		seen[pack_id] = true
		result.append(get_pack_info(pack_id))
	var extra_ids: Array[String] = []
	for key_v in _installed_state.keys():
		var pid: String = str(key_v)
		if not seen.has(pid):
			extra_ids.append(pid)
	extra_ids.sort()
	for pid in extra_ids:
		result.append(get_pack_info(pid))
	return result


func get_pack_info(pack_id: String) -> Dictionary:
	var out: Dictionary = {}
	if _manifest_packs.has(pack_id):
		out = (_manifest_packs[pack_id] as Dictionary).duplicate(true)
	elif _installed_state.has(pack_id):
		var st_only: Dictionary = _installed_state[pack_id] as Dictionary
		out = {
			"id": pack_id,
			"title_vi": pack_id,
			"description_vi": "",
			"category": str(st_only.get("category", "")),
			"version": str(st_only.get("version", "")),
			"engine_version": str(st_only.get("engine_version", "")),
			"size_bytes": int(st_only.get("size_bytes", 0)),
			"sha256": str(st_only.get("sha256", "")),
			"download_url": "",
			"replace_files": bool(st_only.get("replace_files", false)),
			"required_for_chapters": _extract_string_array(st_only.get("required_for_chapters", [])),
			"optional_for_chapters": _extract_string_array(st_only.get("optional_for_chapters", [])),
			"coming_soon": false,
		}
	else:
		return {}

	out["status"] = get_pack_status(pack_id)
	out["installed"] = is_pack_installed(pack_id)
	out["mounted"] = is_pack_mounted(pack_id)
	if _installed_state.has(pack_id):
		var st: Dictionary = _installed_state[pack_id] as Dictionary
		out["installed_version"] = str(st.get("version", ""))
		out["installed_engine_version"] = str(st.get("engine_version", ""))
		out["installed_size_bytes"] = int(st.get("size_bytes", 0))
		out["installed_sha256"] = str(st.get("sha256", ""))
		out["installed_at"] = str(st.get("installed_at", ""))
	return out


func get_pack_status(pack_id: String) -> int:
	if _pack_status.has(pack_id):
		return int(_pack_status[pack_id])
	return PackStatus.NOT_INSTALLED


func get_pack_error(pack_id: String) -> String:
	return str(_pack_errors.get(pack_id, ""))


func is_pack_installed(pack_id: String) -> bool:
	if not _installed_state.has(pack_id):
		return false
	var st: Dictionary = _installed_state[pack_id] as Dictionary
	if str(st.get("engine_version", "")) != get_current_engine_version():
		return false
	return FileAccess.file_exists(_get_pck_path(pack_id)) and _active_packs.has(pack_id)


func is_pack_mounted(pack_id: String) -> bool:
	return _active_packs.has(pack_id)


func get_pack_progress(pack_id: String) -> Dictionary:
	if pack_id == _active_pack_id and not pack_id.is_empty():
		var ratio: float = 0.0
		if _bytes_total > 0:
			ratio = clampf(float(_bytes_done) / float(_bytes_total), 0.0, 1.0)
		return {
			"bytes_done": _bytes_done,
			"bytes_total": _bytes_total,
			"ratio": ratio,
			"speed_bps": _speed_bps,
			"verify_ratio": _verify_ratio,
		}

	var manifest_total: int = 0
	if _manifest_packs.has(pack_id):
		manifest_total = int((_manifest_packs[pack_id] as Dictionary).get("size_bytes", 0))

	if _has_matching_part_file(pack_id):
		var part_done: int = get_part_file_size(pack_id)
		var part_ratio: float = 0.0
		if manifest_total > 0:
			part_ratio = clampf(float(part_done) / float(manifest_total), 0.0, 1.0)
		return {
			"bytes_done": part_done,
			"bytes_total": manifest_total,
			"ratio": part_ratio,
			"speed_bps": 0.0,
			"verify_ratio": 0.0,
		}

	if get_pack_status(pack_id) == PackStatus.INSTALLED:
		var inst_size: int = manifest_total
		if _installed_state.has(pack_id):
			inst_size = int((_installed_state[pack_id] as Dictionary).get("size_bytes", manifest_total))
		return {
			"bytes_done": inst_size,
			"bytes_total": inst_size,
			"ratio": 1.0,
			"speed_bps": 0.0,
			"verify_ratio": 1.0,
		}

	return {
		"bytes_done": 0,
		"bytes_total": manifest_total,
		"ratio": 0.0,
		"speed_bps": 0.0,
		"verify_ratio": 0.0,
	}


# --- Public Download Lifecycle API ---

func request_download(pack_id: String) -> bool:
	if pack_id.is_empty() or not _manifest_packs.has(pack_id):
		return false
	if _active_pack_id == pack_id or _download_queue.has(pack_id):
		return false
	if get_pack_status(pack_id) == PackStatus.INSTALLED:
		return false

	var info: Dictionary = _manifest_packs[pack_id] as Dictionary
	if bool(info.get("coming_soon", false)):
		return false

	var dl_url: String = str(info.get("download_url", "")).strip_edges()
	var sha: String = str(info.get("sha256", "")).strip_edges()
	if dl_url.is_empty() or sha.is_empty():
		_set_pack_status(pack_id, PackStatus.FAILED)
		_emit_pack_error(pack_id, "ERR_MANIFEST_INVALID", "Thông tin gói tài nguyên thiếu đường dẫn hoặc mã SHA-256.")
		return false

	var parsed_url: Dictionary = parse_url(dl_url)
	if not bool(parsed_url.get("ok", false)):
		_set_pack_status(pack_id, PackStatus.FAILED)
		_emit_pack_error(pack_id, "ERR_MANIFEST_INVALID", "Đường dẫn tải gói tài nguyên không hợp lệ.")
		return false

	var max_bytes: int = _get_gc_int("DLC_MAX_PACK_BYTES", MAX_PACK_SIZE_BYTES)
	var size_bytes: int = int(info.get("size_bytes", 0))
	if size_bytes < 0 or size_bytes > max_bytes:
		_set_pack_status(pack_id, PackStatus.FAILED)
		_emit_pack_error(pack_id, "ERR_PACK_TOO_LARGE", "Dung lượng gói vượt quá giới hạn an toàn 1.8 GB.")
		return false

	var pack_engine: String = _resolve_pack_engine_version(info)
	if not pack_engine.is_empty() and pack_engine != get_current_engine_version():
		_set_pack_status(pack_id, PackStatus.INCOMPATIBLE_ENGINE)
		_emit_pack_error(
			pack_id,
			"ERR_INCOMPATIBLE_ENGINE",
			"Gói yêu cầu Godot %s (hiện tại %s). Vui lòng cập nhật ứng dụng." % [pack_engine, get_current_engine_version()]
		)
		return false

	_pack_errors.erase(pack_id)
	_download_queue.append(pack_id)
	_set_pack_status(pack_id, PackStatus.QUEUED)
	if _active_pack_id.is_empty():
		_start_next_in_queue()
	return true


func retry_download(pack_id: String) -> bool:
	return request_download(pack_id)


func pause_download(pack_id: String) -> void:
	if pack_id.is_empty():
		return
	if _active_pack_id == pack_id:
		_close_hash_state()
		_close_part_file()
		_close_http_client()
		_set_pack_status(pack_id, PackStatus.PAUSED)
		_finish_active_slot()
	elif _download_queue.has(pack_id):
		_download_queue.erase(pack_id)
		_set_pack_status(pack_id, PackStatus.PAUSED)


func resume_download(pack_id: String) -> void:
	if pack_id.is_empty():
		return
	if _active_pack_id == pack_id or _download_queue.has(pack_id):
		return
	request_download(pack_id)


func cancel_download(pack_id: String) -> void:
	if pack_id.is_empty():
		return
	_pack_errors.erase(pack_id)
	if _active_pack_id == pack_id:
		_close_hash_state()
		_close_part_file()
		_close_http_client()
		_remove_part_files(pack_id)
		_active_pack_id = ""
		_reset_transfer_counters()
		_recompute_pack_status(pack_id, true)
		_set_keep_screen_on(false)
		_start_next_in_queue()
	else:
		if _download_queue.has(pack_id):
			_download_queue.erase(pack_id)
		_remove_part_files(pack_id)
		_recompute_pack_status(pack_id, true)


func delete_pack(pack_id: String) -> Dictionary:
	if pack_id.is_empty():
		return {"ok": false, "freed_bytes": 0, "needs_restart": false}

	var had_anything: bool = _installed_state.has(pack_id) or _active_packs.has(pack_id)
	if _active_pack_id == pack_id:
		had_anything = true
		_close_hash_state()
		_close_part_file()
		_close_http_client()
		_active_pack_id = ""
		_reset_transfer_counters()
		_set_keep_screen_on(false)
	elif _download_queue.has(pack_id):
		had_anything = true
		_download_queue.erase(pack_id)

	var freed_bytes: int = 0
	var all_removed: bool = true
	var paths: Array[String] = [
		_get_pck_path(pack_id),
		_get_part_path(pack_id),
		_get_part_meta_path(pack_id),
	]
	for fpath in paths:
		if FileAccess.file_exists(fpath):
			had_anything = true
			var fsize: int = _get_file_size(fpath)
			var rm_err: Error = DirAccess.remove_absolute(fpath)
			if rm_err == OK:
				freed_bytes += fsize
			else:
				all_removed = false

	var needs_restart: bool = _mounted_this_session.has(pack_id) and had_anything and all_removed
	var state_changed: bool = _installed_state.has(pack_id)
	if all_removed:
		_installed_state.erase(pack_id)
		_active_packs.erase(pack_id)
		if state_changed:
			_save_state()

	_pack_errors.erase(pack_id)
	_recompute_pack_status(pack_id, true)
	if had_anything and all_removed:
		_emit_pack_deleted(pack_id, freed_bytes)
	if _active_pack_id.is_empty() and not _download_queue.is_empty():
		_start_next_in_queue()

	return {
		"ok": had_anything and all_removed,
		"freed_bytes": freed_bytes,
		"needs_restart": needs_restart,
	}


func mount_pack(pack_id: String) -> bool:
	if not _installed_state.has(pack_id):
		return false
	var st: Dictionary = _installed_state[pack_id] as Dictionary
	var pck_path: String = _get_pck_path(pack_id)
	if not FileAccess.file_exists(pck_path):
		return false

	var pack_engine: String = str(st.get("engine_version", ""))
	if pack_engine != get_current_engine_version():
		_active_packs.erase(pack_id)
		_set_pack_status(pack_id, PackStatus.INCOMPATIBLE_ENGINE)
		return false

	var replace_files: bool = bool(st.get("replace_files", false))
	var ok: bool = ProjectSettings.load_resource_pack(pck_path, replace_files)
	if ok:
		_active_packs[pack_id] = true
		_mounted_this_session[pack_id] = true
	else:
		_active_packs.erase(pack_id)
	return ok


# --- Chapter Readiness & Explicit Asset Routing ---

func get_required_missing_packs_for_chapter(chapter_id: String) -> Array[Dictionary]:
	var missing: Array[Dictionary] = []
	if chapter_id.is_empty():
		return missing
	for pack_id in _pack_order:
		var info: Dictionary = _manifest_packs[pack_id] as Dictionary
		var req: Array[String] = _extract_string_array(info.get("required_for_chapters", []))
		if req.has(chapter_id):
			if not is_pack_installed(pack_id) or not is_pack_mounted(pack_id):
				missing.append(get_pack_info(pack_id))
	return missing


func is_chapter_ready(chapter_id: String) -> bool:
	return get_required_missing_packs_for_chapter(chapter_id).is_empty()


func has_chapter_pack(chapter_id: String) -> bool:
	if chapter_id.is_empty():
		return false
	for pack_id in _get_ordered_active_pack_ids():
		if _pack_matches_chapter(pack_id, chapter_id):
			return true
	return false


func get_chapter_override_path(chapter_id: String) -> String:
	if chapter_id.is_empty():
		return ""
	for pack_id in _get_ordered_active_pack_ids():
		if _pack_matches_chapter(pack_id, chapter_id):
			var override_path: String = "res://assets/packs/%s/chapter_override.json" % pack_id
			if _res_exists(override_path):
				return override_path
	return ""


func get_chapter_pack_id(chapter_id: String) -> String:
	var clean_ch: String = chapter_id.strip_edges()
	if clean_ch.is_empty():
		return ""
	var seen: Dictionary = {}
	for pack_id in _pack_order:
		seen[pack_id] = true
		if _pack_matches_chapter(pack_id, clean_ch):
			return pack_id
	for key_v in _manifest_packs.keys():
		var pid: String = str(key_v)
		if not seen.has(pid):
			seen[pid] = true
			if _pack_matches_chapter(pid, clean_ch):
				return pid
	for key_v in _installed_state.keys():
		var pid2: String = str(key_v)
		if not seen.has(pid2):
			seen[pid2] = true
			if _pack_matches_chapter(pid2, clean_ch):
				return pid2
	if clean_ch == "ch01_xa_mat_1977":
		return PACK_ID_CH01_XA_MAT
	return ""


func is_chapter_pack_active(chapter_id: String) -> bool:
	var pack_id: String = get_chapter_pack_id(chapter_id)
	if pack_id.is_empty():
		return false
	return is_pack_mounted(pack_id)


func resolve_chapter_pack_asset(
	chapter_id: String,
	rel_path: String,
	fallback_path: String = "",
	allow_unmounted_dev_fallback: bool = true
) -> String:
	var clean_rel: String = rel_path.strip_edges()
	if clean_rel.is_empty():
		return fallback_path
	var pack_id: String = get_chapter_pack_id(chapter_id)
	if pack_id.is_empty():
		return fallback_path
	var pack_prefix: String = "res://assets/packs/%s/" % pack_id
	if clean_rel.begins_with(pack_prefix):
		clean_rel = clean_rel.trim_prefix(pack_prefix)
	clean_rel = clean_rel.lstrip("/")
	if clean_rel.is_empty():
		return fallback_path
	var pack_res: String = "%s%s" % [pack_prefix, clean_rel]
	if is_pack_mounted(pack_id):
		if _res_exists(pack_res):
			return pack_res
		return fallback_path
	if allow_unmounted_dev_fallback and not OS.has_feature("ios"):
		if _res_exists(pack_res):
			return pack_res
	return fallback_path


func get_chapter_stage_b_manifest_path(
	chapter_id: String,
	allow_unmounted_dev_fallback: bool = true
) -> String:
	var clean_ch: String = chapter_id.strip_edges()
	if clean_ch.is_empty():
		return ""
	var pack_id: String = get_chapter_pack_id(clean_ch)
	if pack_id.is_empty():
		return ""
	var candidates: Array[String] = []
	if pack_id == PACK_ID_CH01_XA_MAT or clean_ch == "ch01_xa_mat_1977":
		candidates.append("ch01_stage_b_manifest.json")
	else:
		var ch_parts: PackedStringArray = clean_ch.split("_")
		if not ch_parts.is_empty() and not ch_parts[0].is_empty():
			candidates.append("%s_stage_b_manifest.json" % ch_parts[0])
	candidates.append("stage_b_manifest.json")
	for rel_name in candidates:
		var resolved: String = resolve_chapter_pack_asset(
			clean_ch,
			rel_name,
			"",
			allow_unmounted_dev_fallback
		)
		if not resolved.is_empty():
			return resolved
	return ""


func is_hd_textures_active() -> bool:
	return is_pack_mounted(PACK_ID_HD_TEXTURES) and _is_campaign_flag_enabled("enable_hd_textures", true)


func get_hd_textures_manifest_path() -> String:
	if not is_hd_textures_active():
		return ""
	var manifest_path: String = _get_gc_string(
		"DLC_HD_TEXTURES_MANIFEST_PATH",
		"res://assets/packs/pack_hd_textures/hd_textures_manifest.json"
	)
	if _res_exists(manifest_path):
		return manifest_path
	return ""


func resolve_asset_path(base_res_path: String) -> String:
	if base_res_path.is_empty() or base_res_path.begins_with("res://assets/packs/"):
		return base_res_path
	if not is_hd_textures_active():
		return base_res_path

	if base_res_path.begins_with("res://assets/textures/"):
		var rel_tex: String = base_res_path.trim_prefix("res://assets/textures/")
		var hd_tex: String = "res://assets/packs/%s/%s" % [PACK_ID_HD_TEXTURES, rel_tex]
		if _res_exists(hd_tex):
			return hd_tex
		if rel_tex.to_lower().ends_with(".png"):
			var hd_jpg: String = "res://assets/packs/%s/%s.jpg" % [PACK_ID_HD_TEXTURES, rel_tex.substr(0, rel_tex.length() - 4)]
			if _res_exists(hd_jpg):
				return hd_jpg
	elif base_res_path.begins_with("res://assets/hdri/"):
		var rel_hdri: String = base_res_path.trim_prefix("res://assets/hdri/")
		var hd_hdri: String = "res://assets/packs/%s/hdri/%s" % [PACK_ID_HD_TEXTURES, rel_hdri]
		if _res_exists(hd_hdri):
			return hd_hdri

	return base_res_path


func is_hq_audio_active() -> bool:
	return is_pack_mounted(PACK_ID_AUDIO_HQ) and _is_campaign_flag_enabled("enable_hq_audio", true)


func resolve_audio_path(base_res_path: String) -> String:
	if base_res_path.is_empty() or base_res_path.begins_with("res://assets/packs/"):
		return base_res_path
	if not is_hq_audio_active():
		return base_res_path

	if base_res_path.begins_with("res://assets/audio/"):
		var rel_audio: String = base_res_path.trim_prefix("res://assets/audio/")
		var stem: String = rel_audio.get_basename()
		var candidates: Array[String] = [
			"res://assets/packs/%s/ambience/%s.ogg" % [PACK_ID_AUDIO_HQ, stem],
			"res://assets/packs/%s/sfx/%s" % [PACK_ID_AUDIO_HQ, rel_audio],
			"res://assets/packs/%s/%s.ogg" % [PACK_ID_AUDIO_HQ, stem],
			"res://assets/packs/%s/%s" % [PACK_ID_AUDIO_HQ, rel_audio],
		]
		for cand in candidates:
			if _res_exists(cand):
				return cand
	return base_res_path


func resolve_hq_audio_path(rel_path: String) -> String:
	if rel_path.is_empty() or not is_hq_audio_active():
		return ""
	var clean_rel: String = rel_path.strip_edges()
	var pack_prefix: String = "res://assets/packs/%s/" % PACK_ID_AUDIO_HQ
	if clean_rel.begins_with(pack_prefix):
		clean_rel = clean_rel.trim_prefix(pack_prefix)
	elif clean_rel.begins_with("res://assets/audio/"):
		clean_rel = clean_rel.trim_prefix("res://assets/audio/")
	clean_rel = clean_rel.lstrip("/")
	if clean_rel.is_empty():
		return ""
	var candidate: String = "res://assets/packs/%s/%s" % [PACK_ID_AUDIO_HQ, clean_rel]
	if _res_exists(candidate):
		return candidate
	var lower_rel: String = clean_rel.to_lower()
	if lower_rel.ends_with(".wav"):
		var ogg_candidate: String = "res://assets/packs/%s/%s.ogg" % [PACK_ID_AUDIO_HQ, clean_rel.substr(0, clean_rel.length() - 4)]
		if _res_exists(ogg_candidate):
			return ogg_candidate
	elif lower_rel.ends_with(".ogg"):
		var wav_candidate: String = "res://assets/packs/%s/%s.wav" % [PACK_ID_AUDIO_HQ, clean_rel.substr(0, clean_rel.length() - 4)]
		if _res_exists(wav_candidate):
			return wav_candidate
	return ""


func get_audio_hq_manifest_path() -> String:
	return resolve_hq_audio_path("audio_hq_manifest.json")


# --- Storage & Utility API ---

func get_total_installed_bytes() -> int:
	var total: int = 0
	for key_v in _installed_state.keys():
		var pid: String = str(key_v)
		var pck_path: String = _get_pck_path(pid)
		if FileAccess.file_exists(pck_path):
			total += _get_file_size(pck_path)
		else:
			var st: Dictionary = _installed_state[pid] as Dictionary
			total += maxi(0, int(st.get("size_bytes", 0)))
	return total


func get_free_storage_bytes() -> int:
	if _free_space_override >= 0:
		return _free_space_override
	_ensure_dlc_root()
	var d: DirAccess = DirAccess.open(_dlc_root)
	if d == null:
		d = DirAccess.open("user://")
	if d == null:
		return -1
	var space: int = int(d.get_space_left())
	return space if space >= 0 else -1


func has_pending_updates() -> bool:
	for key_v in _pack_status.keys():
		var st: int = int(_pack_status[key_v])
		if st == PackStatus.UPDATE_AVAILABLE or st == PackStatus.INCOMPATIBLE_ENGINE:
			return true
	return false


func get_current_engine_version() -> String:
	if not _engine_version_override.is_empty():
		return _engine_version_override
	var info: Dictionary = Engine.get_version_info()
	var major: int = int(info.get("major", 4))
	var minor: int = int(info.get("minor", 7))
	var patch: int = int(info.get("patch", 2))
	return "%d.%d.%d" % [major, minor, patch]


static func format_bytes(bytes: int) -> String:
	if bytes <= 0:
		return "0 B"
	if bytes < 1024:
		return "%d B" % bytes
	if bytes < 1048576:
		var kb: int = maxi(1, int(round(float(bytes) / 1024.0)))
		return "%d KB" % kb
	if bytes < 1073741824:
		return "%.1f MB" % (float(bytes) / 1048576.0)
	return "%.2f GB" % (float(bytes) / 1073741824.0)


static func parse_url(url: String) -> Dictionary:
	var trimmed: String = url.strip_edges()
	var scheme_idx: int = trimmed.find("://")
	if scheme_idx <= 0:
		return {"ok": false, "scheme": "", "host": "", "port": 0, "path_and_query": "", "error": "missing_scheme"}

	var scheme: String = trimmed.substr(0, scheme_idx).to_lower()
	if scheme != "http" and scheme != "https":
		return {"ok": false, "scheme": scheme, "host": "", "port": 0, "path_and_query": "", "error": "unsupported_scheme"}

	var rest: String = trimmed.substr(scheme_idx + 3)
	var frag_idx: int = rest.find("#")
	if frag_idx >= 0:
		rest = rest.substr(0, frag_idx)

	var slash_idx: int = rest.find("/")
	var query_idx: int = rest.find("?")
	var split_idx: int = -1
	if slash_idx >= 0 and query_idx >= 0:
		split_idx = mini(slash_idx, query_idx)
	elif slash_idx >= 0:
		split_idx = slash_idx
	elif query_idx >= 0:
		split_idx = query_idx

	var authority: String = rest
	var path_and_query: String = "/"
	if split_idx >= 0:
		authority = rest.substr(0, split_idx)
		path_and_query = rest.substr(split_idx)
		if path_and_query.begins_with("?"):
			path_and_query = "/" + path_and_query

	# Strip optional userinfo if ever encountered
	var at_idx: int = authority.rfind("@")
	if at_idx >= 0:
		authority = authority.substr(at_idx + 1)

	if authority.is_empty():
		return {"ok": false, "scheme": scheme, "host": "", "port": 0, "path_and_query": "", "error": "empty_host"}

	var default_port: int = 443 if scheme == "https" else 80
	var host: String = ""
	var port: int = default_port

	if authority.begins_with("["):
		var close_bracket: int = authority.find("]")
		if close_bracket <= 1:
			return {"ok": false, "scheme": scheme, "host": "", "port": 0, "path_and_query": "", "error": "invalid_ipv6"}
		host = authority.substr(1, close_bracket - 1)
		var after_bracket: String = authority.substr(close_bracket + 1)
		if not after_bracket.is_empty():
			if not after_bracket.begins_with(":"):
				return {"ok": false, "scheme": scheme, "host": "", "port": 0, "path_and_query": "", "error": "invalid_port"}
			var port_str: String = after_bracket.substr(1)
			if not port_str.is_valid_int():
				return {"ok": false, "scheme": scheme, "host": "", "port": 0, "path_and_query": "", "error": "invalid_port"}
			port = int(port_str)
	else:
		var colon_idx: int = authority.rfind(":")
		if colon_idx >= 0:
			host = authority.substr(0, colon_idx)
			var port_str2: String = authority.substr(colon_idx + 1)
			if port_str2.is_empty() or not port_str2.is_valid_int():
				return {"ok": false, "scheme": scheme, "host": "", "port": 0, "path_and_query": "", "error": "invalid_port"}
			port = int(port_str2)
		else:
			host = authority

	if host.is_empty() or port <= 0 or port > 65535:
		return {"ok": false, "scheme": scheme, "host": host, "port": port, "path_and_query": path_and_query, "error": "invalid_authority"}

	return {
		"ok": true,
		"scheme": scheme,
		"host": host,
		"port": port,
		"path_and_query": path_and_query,
		"error": "",
	}


# --- Internal Initialization & Manifest Parsing ---

func _load_initial_catalog_and_state() -> void:
	var loaded_manifest: bool = false
	var cache_path: String = _join_path(_dlc_root, MANIFEST_CACHE_FILENAME)
	if FileAccess.file_exists(cache_path):
		var cached_text: String = _read_text_file(cache_path)
		if not cached_text.is_empty():
			var parsed_cache: Variant = JSON.parse_string(cached_text)
			if parsed_cache is Dictionary:
				loaded_manifest = _apply_manifest_dict(parsed_cache as Dictionary, false, "", false)

	var seed_path: String = _get_gc_string("DLC_SEED_CATALOG_PATH", SEED_CATALOG_PATH)
	if not loaded_manifest and FileAccess.file_exists(seed_path):
		var seed_text: String = _read_text_file(seed_path)
		if not seed_text.is_empty():
			var parsed_seed: Variant = JSON.parse_string(seed_text)
			if parsed_seed is Dictionary:
				_apply_manifest_dict(parsed_seed as Dictionary, false, "", false)

	_load_state()
	_revalidate_installed_packs(false)
	_recompute_all_statuses(false)


func _on_manifest_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	is_refreshing_manifest = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		is_offline_mode = true
		_emit_manifest_updated(false)
		return

	var text: String = body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		is_offline_mode = true
		_emit_manifest_updated(false)
		return

	var ok: bool = _apply_manifest_dict(parsed as Dictionary, true, text, true)
	is_offline_mode = not ok
	_emit_manifest_updated(ok)


func _apply_manifest_dict(data: Dictionary, save_cache: bool, raw_json: String = "", emit_status_signals: bool = true) -> bool:
	var packs_v: Variant = data.get("packs", null)
	if not (packs_v is Array):
		return false
	var packs_arr: Array = packs_v as Array
	var max_bytes: int = _get_gc_int("DLC_MAX_PACK_BYTES", MAX_PACK_SIZE_BYTES)
	var m_engine: String = str(data.get("engine_version", "")).strip_edges()

	var new_packs: Dictionary = {}
	var new_order: Array[String] = []
	for item_v in packs_arr:
		if not (item_v is Dictionary):
			continue
		var entry: Dictionary = item_v as Dictionary
		var pid: String = str(entry.get("id", "")).strip_edges()
		if pid.is_empty() or pid.contains("/") or pid.contains("\\") or pid.contains(".."):
			continue
		if new_packs.has(pid):
			continue
		var title_vi: String = str(entry.get("title_vi", "")).strip_edges()
		if title_vi.is_empty():
			continue
		var size_bytes: int = int(entry.get("size_bytes", 0))
		if size_bytes < 0 or size_bytes > max_bytes:
			continue

		var normalized: Dictionary = entry.duplicate(true)
		normalized["id"] = pid
		normalized["title_vi"] = title_vi
		normalized["description_vi"] = str(entry.get("description_vi", ""))
		normalized["category"] = str(entry.get("category", "general"))
		normalized["version"] = str(entry.get("version", "1.0.0"))
		normalized["engine_version"] = str(entry.get("engine_version", m_engine)).strip_edges()
		normalized["size_bytes"] = size_bytes
		normalized["sha256"] = str(entry.get("sha256", "")).strip_edges().to_lower()
		normalized["download_url"] = str(entry.get("download_url", "")).strip_edges()
		normalized["replace_files"] = bool(entry.get("replace_files", false))
		normalized["coming_soon"] = bool(entry.get("coming_soon", false))
		normalized["required_for_chapters"] = _extract_string_array(entry.get("required_for_chapters", []))
		normalized["optional_for_chapters"] = _extract_string_array(entry.get("optional_for_chapters", []))
		new_packs[pid] = normalized
		new_order.append(pid)

	if packs_arr.size() > 0 and new_order.is_empty():
		return false

	manifest_version = int(data.get("manifest_version", 1))
	manifest_updated_at = str(data.get("updated_at", ""))
	manifest_engine_version = m_engine
	min_app_version = str(data.get("min_app_version", ""))
	release_tag = str(data.get("release_tag", ""))
	_manifest_packs = new_packs
	_pack_order = new_order

	if save_cache:
		_ensure_dlc_root()
		var cache_path: String = _join_path(_dlc_root, MANIFEST_CACHE_FILENAME)
		var out_text: String = raw_json if not raw_json.is_empty() else JSON.stringify(data, "\t")
		_write_text_atomic(cache_path, out_text)

	_recompute_all_statuses(emit_status_signals)
	return true


func _load_state() -> void:
	_installed_state.clear()
	var state_path: String = _join_path(_dlc_root, STATE_FILENAME)
	if not FileAccess.file_exists(state_path):
		return
	var text: String = _read_text_file(state_path)
	if text.is_empty():
		return
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return
	var inst_v: Variant = (parsed as Dictionary).get("installed", {})
	if not (inst_v is Dictionary):
		return
	var inst_dict: Dictionary = inst_v as Dictionary
	for key_v in inst_dict.keys():
		var pid: String = str(key_v).strip_edges()
		if pid.is_empty() or pid.contains("/") or pid.contains("\\") or pid.contains(".."):
			continue
		var entry_v: Variant = inst_dict[key_v]
		if entry_v is Dictionary:
			_installed_state[pid] = (entry_v as Dictionary).duplicate(true)


func _save_state() -> bool:
	_ensure_dlc_root()
	var payload: Dictionary = {
		"state_version": 1,
		"installed": _installed_state,
	}
	return _write_text_atomic(_join_path(_dlc_root, STATE_FILENAME), JSON.stringify(payload, "\t"))


func _revalidate_installed_packs(emit_signals: bool) -> void:
	var dirty: bool = false
	var keys: Array = _installed_state.keys().duplicate()
	var cur_engine: String = get_current_engine_version()
	for key_v in keys:
		var pid: String = str(key_v)
		var pck_path: String = _get_pck_path(pid)
		if not FileAccess.file_exists(pck_path):
			_installed_state.erase(pid)
			_active_packs.erase(pid)
			dirty = true
			continue
		var st: Dictionary = _installed_state[pid] as Dictionary
		var pack_engine: String = str(st.get("engine_version", ""))
		if pack_engine != cur_engine:
			_active_packs.erase(pid)
			_set_pack_status(pid, PackStatus.INCOMPATIBLE_ENGINE, emit_signals)
		elif not _active_packs.has(pid):
			var mounted: bool = mount_pack(pid)
			if not mounted:
				_set_pack_status(pid, PackStatus.FAILED, emit_signals)
	if dirty:
		_save_state()


func _recompute_all_statuses(emit_signals: bool) -> void:
	var ids: Dictionary = {}
	for pid in _pack_order:
		ids[pid] = true
	for key_v in _installed_state.keys():
		ids[str(key_v)] = true
	for key_v in _pack_status.keys():
		ids[str(key_v)] = true
	for key_v in ids.keys():
		_recompute_pack_status(str(key_v), emit_signals)


func _recompute_pack_status(pack_id: String, emit_signals: bool) -> void:
	if pack_id == _active_pack_id and not pack_id.is_empty():
		return
	if _download_queue.has(pack_id):
		_set_pack_status(pack_id, PackStatus.QUEUED, emit_signals)
		return

	var cur_engine: String = get_current_engine_version()
	if _installed_state.has(pack_id):
		var pck_path: String = _get_pck_path(pack_id)
		if not FileAccess.file_exists(pck_path):
			_installed_state.erase(pack_id)
			_active_packs.erase(pack_id)
			_save_state()
		else:
			var st: Dictionary = _installed_state[pack_id] as Dictionary
			var inst_engine: String = str(st.get("engine_version", ""))
			if inst_engine != cur_engine:
				_active_packs.erase(pack_id)
				_set_pack_status(pack_id, PackStatus.INCOMPATIBLE_ENGINE, emit_signals)
				return
			if not _active_packs.has(pack_id):
				_set_pack_status(pack_id, PackStatus.FAILED, emit_signals)
				return
			if _manifest_packs.has(pack_id):
				var info: Dictionary = _manifest_packs[pack_id] as Dictionary
				var is_coming_soon: bool = bool(info.get("coming_soon", false))
				var m_ver: String = str(info.get("version", ""))
				var m_sha: String = str(info.get("sha256", "")).to_lower()
				var m_eng: String = _resolve_pack_engine_version(info)
				var i_ver: String = str(st.get("version", ""))
				var i_sha: String = str(st.get("sha256", "")).to_lower()
				var engine_ok: bool = m_eng.is_empty() or m_eng == cur_engine
				if not is_coming_soon and engine_ok and not m_sha.is_empty():
					if (not m_ver.is_empty() and m_ver != i_ver) or m_sha != i_sha:
						_set_pack_status(pack_id, PackStatus.UPDATE_AVAILABLE, emit_signals)
						return
			_set_pack_status(pack_id, PackStatus.INSTALLED, emit_signals)
			return

	if _manifest_packs.has(pack_id):
		var m_info: Dictionary = _manifest_packs[pack_id] as Dictionary
		var pack_engine: String = _resolve_pack_engine_version(m_info)
		if not pack_engine.is_empty() and pack_engine != cur_engine:
			_set_pack_status(pack_id, PackStatus.INCOMPATIBLE_ENGINE, emit_signals)
		elif _has_matching_part_file(pack_id):
			_set_pack_status(pack_id, PackStatus.PAUSED, emit_signals)
		else:
			_set_pack_status(pack_id, PackStatus.NOT_INSTALLED, emit_signals)
	else:
		_pack_status.erase(pack_id)


# --- Internal Streaming Downloader (HTTPClient 64 KB Chunks) ---

func _start_next_in_queue() -> void:
	while _active_pack_id.is_empty() and not _download_queue.is_empty():
		var next_id: String = _download_queue.pop_front()
		if not _manifest_packs.has(next_id):
			continue
		_begin_download(next_id)


func _begin_download(pack_id: String) -> void:
	_active_pack_id = pack_id
	_reset_transfer_counters()
	_ensure_dlc_root()

	var info: Dictionary = _manifest_packs[pack_id] as Dictionary
	_expected_url = str(info.get("download_url", "")).strip_edges()
	_expected_version = str(info.get("version", "1.0.0"))
	_expected_sha256 = str(info.get("sha256", "")).strip_edges().to_lower()
	_expected_size = int(info.get("size_bytes", 0))

	if _expected_url.is_empty() or _expected_sha256.is_empty():
		_fail_active_download("ERR_MANIFEST_INVALID", "Thông tin gói tài nguyên thiếu đường dẫn hoặc mã SHA-256.", false)
		return

	_set_pack_status(pack_id, PackStatus.CHECKING_SPACE)

	# Inspect existing .part and matching metadata for safe Range resume
	var part_path: String = _get_part_path(pack_id)
	var meta_path: String = _get_part_meta_path(pack_id)
	_resume_offset = 0
	if FileAccess.file_exists(part_path) and FileAccess.file_exists(meta_path):
		var meta: Dictionary = _read_part_meta(pack_id)
		var meta_sha: String = str(meta.get("sha256", "")).to_lower()
		var meta_ver: String = str(meta.get("version", ""))
		var meta_id: String = str(meta.get("id", ""))
		if meta_id == pack_id and meta_sha == _expected_sha256 and meta_ver == _expected_version:
			var part_len: int = _get_file_size(part_path)
			if _expected_size > 0 and part_len > _expected_size:
				_remove_part_files(pack_id)
				_resume_offset = 0
			else:
				_resume_offset = maxi(0, part_len)
		else:
			_remove_part_files(pack_id)
			_resume_offset = 0
	elif FileAccess.file_exists(part_path) or FileAccess.file_exists(meta_path):
		_remove_part_files(pack_id)
		_resume_offset = 0

	# If full .part is already on disk, jump directly to SHA-256 verification
	if _expected_size > 0 and _resume_offset == _expected_size:
		_bytes_done = _resume_offset
		_bytes_total = _expected_size
		_start_verification(pack_id)
		return

	# Free space guard (preserving existing valid .part on failure)
	var free_bytes: int = get_free_storage_bytes()
	var remaining: int = maxi(0, _expected_size - _resume_offset)
	var headroom: int = _get_gc_int("DLC_STORAGE_HEADROOM_BYTES", MIN_FREE_SPACE_HEADROOM_BYTES)
	if _expected_size > 0 and free_bytes >= 0 and free_bytes < remaining + headroom:
		var shortage: int = (remaining + headroom) - free_bytes
		_fail_active_download(
			"ERR_NO_SPACE",
			"Không đủ bộ nhớ trống trên thiết bị. Cần thêm %s (bao gồm 256 MB dự phòng)." % format_bytes(shortage),
			false
		)
		return

	_write_part_meta(pack_id)
	_bytes_done = _resume_offset
	_bytes_total = _expected_size
	_set_pack_status(pack_id, PackStatus.DOWNLOADING)
	_set_keep_screen_on(true)
	_emit_download_progress(pack_id, _bytes_done, _bytes_total, 0.0)
	_connect_stream_url(_expected_url)


func _connect_stream_url(url: String) -> void:
	_close_http_client()
	_active_url = url
	var parsed: Dictionary = parse_url(url)
	if not bool(parsed.get("ok", false)):
		_fail_active_download("ERR_INVALID_URL", "Đường dẫn tải gói không hợp lệ.", false)
		return

	var scheme: String = str(parsed["scheme"])
	var host: String = str(parsed["host"])
	var port: int = int(parsed["port"])
	_active_path_and_query = str(parsed["path_and_query"])

	_http_client = HTTPClient.new()
	_http_client.blocking_mode_enabled = false
	_http_client.read_chunk_size = _get_gc_int("DLC_STREAM_CHUNK_BYTES", DOWNLOAD_CHUNK_BYTES)

	var tls_opts: TLSOptions = TLSOptions.client() if scheme == "https" else null
	var err: Error = _http_client.connect_to_host(host, port, tls_opts)
	if err != OK:
		_handle_network_drop(
			"ERR_CONNECT_FAILED",
			"Không thể kết nối máy chủ tải xuống (mã %d). Nhấn Tiếp tục để tải nốt." % int(err)
		)
		return

	_stream_phase = _StreamPhase.CONNECTING
	_stall_elapsed = 0.0


func _process_stream(delta: float) -> void:
	if _http_client == null:
		return

	_stall_elapsed += delta
	var stall_limit: float = _get_gc_float("DLC_STREAM_STALL_TIMEOUT_SEC", STREAM_STALL_TIMEOUT_SEC)
	var poll_err: Error = _http_client.poll()
	var status: int = _http_client.get_status()

	if status == HTTPClient.STATUS_RESOLVING or status == HTTPClient.STATUS_CONNECTING:
		if _stall_elapsed >= stall_limit:
			_handle_network_drop("ERR_NETWORK_TIMEOUT", "Mất kết nối mạng. Nhấn Tiếp tục để tải nốt.")
		return

	if status == HTTPClient.STATUS_CONNECTED:
		if _stream_phase == _StreamPhase.CONNECTING:
			_send_stream_get_request()
		elif _stream_phase == _StreamPhase.REQUESTING:
			if _http_client.has_response():
				_handle_response_headers()
				if _stream_phase == _StreamPhase.READING_BODY and _http_client != null and _http_client.get_status() != HTTPClient.STATUS_BODY:
					_on_stream_body_ended()
			elif _stall_elapsed >= stall_limit:
				_handle_network_drop("ERR_NETWORK_TIMEOUT", "Mất kết nối mạng. Nhấn Tiếp tục để tải nốt.")
		elif _stream_phase == _StreamPhase.READING_BODY:
			_on_stream_body_ended()
		return

	if status == HTTPClient.STATUS_REQUESTING:
		if _stall_elapsed >= stall_limit:
			_handle_network_drop("ERR_NETWORK_TIMEOUT", "Mất kết nối mạng. Nhấn Tiếp tục để tải nốt.")
		return

	if status == HTTPClient.STATUS_BODY:
		if _stream_phase == _StreamPhase.REQUESTING:
			_handle_response_headers()
			if _stream_phase != _StreamPhase.READING_BODY or _http_client == null:
				return

		var read_any: bool = false
		var body_finished: bool = false
		for _i in range(MAX_CHUNKS_PER_FRAME):
			if _http_client == null:
				return
			if _http_client.get_status() != HTTPClient.STATUS_BODY:
				body_finished = true
				break
			var chunk: PackedByteArray = _http_client.read_response_body_chunk()
			if chunk.is_empty():
				_http_client.poll()
				if _http_client.get_status() != HTTPClient.STATUS_BODY:
					body_finished = true
				break
			read_any = true
			_stall_elapsed = 0.0
			if _part_file != null:
				_part_file.store_buffer(chunk)
			var csize: int = chunk.size()
			_bytes_done += csize
			_speed_sample_bytes += csize

		_speed_sample_elapsed += delta
		_progress_emit_elapsed += delta
		if _progress_emit_elapsed >= PROGRESS_EMIT_INTERVAL_SEC:
			var instant_bps: float = float(_speed_sample_bytes) / maxf(0.001, _speed_sample_elapsed)
			if _speed_bps <= 0.0:
				_speed_bps = instant_bps
			else:
				_speed_bps = lerpf(_speed_bps, instant_bps, 0.35)
			_speed_sample_bytes = 0
			_speed_sample_elapsed = 0.0
			_progress_emit_elapsed = 0.0
			_emit_download_progress(_active_pack_id, _bytes_done, _bytes_total, _speed_bps)

		if body_finished:
			_on_stream_body_ended()
			return
		if not read_any and _stall_elapsed >= stall_limit:
			_handle_network_drop("ERR_NETWORK_TIMEOUT", "Mất kết nối mạng. Nhấn Tiếp tục để tải nốt.")
		return

	if status == HTTPClient.STATUS_DISCONNECTED:
		if _stream_phase == _StreamPhase.REQUESTING and _http_client.has_response():
			_handle_response_headers()
			if _stream_phase == _StreamPhase.READING_BODY:
				_on_stream_body_ended()
			return
		if _stream_phase == _StreamPhase.READING_BODY:
			_on_stream_body_ended()
			return
		_handle_network_drop("ERR_CONNECTION_DROPPED", "Kết nối bị gián đoạn giữa chừng. Nhấn Tiếp tục để tải tiếp.")
		return

	if status == HTTPClient.STATUS_TLS_HANDSHAKE_ERROR:
		_handle_network_drop("ERR_TLS_HANDSHAKE", "Lỗi xác thực bảo mật TLS/HTTPS. Nhấn Tiếp tục để thử lại.")
		return

	if status == HTTPClient.STATUS_CANT_RESOLVE or status == HTTPClient.STATUS_CANT_CONNECT or status == HTTPClient.STATUS_CONNECTION_ERROR or poll_err != OK:
		_handle_network_drop("ERR_CONNECTION_DROPPED", "Kết nối bị gián đoạn giữa chừng. Nhấn Tiếp tục để tải tiếp.")


func _send_stream_get_request() -> void:
	var headers: PackedStringArray = PackedStringArray([
		"User-Agent: " + USER_AGENT,
		"Accept: */*",
		"Accept-Encoding: identity",
		"Connection: close",
	])
	if _resume_offset > 0:
		headers.append("Range: bytes=%d-" % _resume_offset)

	var err: Error = _http_client.request(HTTPClient.METHOD_GET, _active_path_and_query, headers)
	if err != OK:
		_handle_network_drop(
			"ERR_REQUEST_FAILED",
			"Không thể gửi yêu cầu tải gói (mã %d). Nhấn Tiếp tục để thử lại." % int(err)
		)
		return
	_stream_phase = _StreamPhase.REQUESTING
	_stall_elapsed = 0.0


func _handle_response_headers() -> void:
	var code: int = _http_client.get_response_code()
	var headers: Dictionary = _get_response_headers_lower()
	var part_path: String = _get_part_path(_active_pack_id)

	# Redirects (GitHub Releases -> Azure/S3 CDN) preserving Range & _resume_offset
	if code == 301 or code == 302 or code == 303 or code == 307 or code == 308:
		var location: String = str(headers.get("location", "")).strip_edges()
		if location.is_empty():
			_fail_active_download("ERR_INVALID_REDIRECT", "Máy chủ chuyển hướng thiếu địa chỉ đích.", false)
			return
		_redirect_count += 1
		var max_redirects: int = _get_gc_int("DLC_MAX_REDIRECTS", MAX_REDIRECTS)
		if _redirect_count > max_redirects:
			_fail_active_download("ERR_TOO_MANY_REDIRECTS", "Quá nhiều bước chuyển hướng tải xuống.", false)
			return
		var next_url: String = _resolve_redirect_url(_active_url, location)
		_connect_stream_url(next_url)
		return

	if code == 206:
		var cr_header: String = str(headers.get("content-range", "")).strip_edges()
		var parsed_cr: Dictionary = _parse_content_range(cr_header)
		if bool(parsed_cr.get("valid", false)):
			var cr_start: int = int(parsed_cr["start"])
			var cr_total: int = int(parsed_cr["total"])
			if cr_start != _resume_offset:
				if not _retried_from_zero:
					_retry_stream_from_zero()
				else:
					_fail_active_download("ERR_RANGE_MISMATCH", "Vị trí nối tiếp từ máy chủ không khớp.", true)
				return
			if cr_total >= 0:
				_bytes_total = cr_total
		elif headers.has("content-length") and _bytes_total <= 0:
			var cl_206: int = int(str(headers["content-length"]))
			if cl_206 >= 0:
				_bytes_total = _resume_offset + cl_206

		if _resume_offset > 0:
			_part_file = FileAccess.open(part_path, FileAccess.READ_WRITE)
			if _part_file == null:
				_fail_active_download("ERR_FILE_IO", "Không thể mở tệp tạm để ghi nối tiếp.", false)
				return
			_part_file.seek(_resume_offset)
		else:
			_part_file = FileAccess.open(part_path, FileAccess.WRITE)
			if _part_file == null:
				_fail_active_download("ERR_FILE_IO", "Không thể tạo tệp tạm trên bộ nhớ.", false)
				return

		_bytes_done = _resume_offset
		_stream_phase = _StreamPhase.READING_BODY
		_stall_elapsed = 0.0
		return

	if code == 200:
		_resume_offset = 0
		_bytes_done = 0
		var body_len: int = int(_http_client.get_response_body_length())
		if body_len >= 0:
			_bytes_total = body_len
		elif headers.has("content-length"):
			var cl_200_str: String = str(headers["content-length"]).strip_edges()
			if cl_200_str.is_valid_int():
				_bytes_total = maxi(0, int(cl_200_str))
		else:
			_bytes_total = _expected_size

		_part_file = FileAccess.open(part_path, FileAccess.WRITE)
		if _part_file == null:
			_fail_active_download("ERR_FILE_IO", "Không thể tạo tệp tạm trên bộ nhớ.", false)
			return

		_stream_phase = _StreamPhase.READING_BODY
		_stall_elapsed = 0.0
		return

	if code == 416:
		_close_http_client()
		if _expected_size > 0 and _resume_offset == _expected_size:
			_bytes_done = _resume_offset
			_bytes_total = _expected_size
			_start_verification(_active_pack_id)
			return
		if not _retried_from_zero:
			_retry_stream_from_zero()
			return
		_fail_active_download("ERR_HTTP_416", "Máy chủ từ chối phạm vi tải tiếp (HTTP 416).", true)
		return

	_fail_active_download(
		"ERR_HTTP_%d" % code,
		"Lỗi máy chủ tải xuống (HTTP %d). Vui lòng thử lại sau." % code,
		false
	)


func _retry_stream_from_zero() -> void:
	_retried_from_zero = true
	_close_part_file()
	_close_http_client()
	_remove_part_files(_active_pack_id)
	_resume_offset = 0
	_bytes_done = 0
	_bytes_total = _expected_size
	_redirect_count = 0
	_write_part_meta(_active_pack_id)
	_connect_stream_url(_expected_url)


func _on_stream_body_ended() -> void:
	var pid: String = _active_pack_id
	_close_part_file()
	_close_http_client()
	_emit_download_progress(pid, _bytes_done, _bytes_total, _speed_bps)

	if _bytes_total > 0 and _bytes_done < _bytes_total:
		_set_pack_status(pid, PackStatus.PAUSED)
		_emit_pack_error(pid, "ERR_CONNECTION_DROPPED", "Kết nối bị gián đoạn giữa chừng. Nhấn Tiếp tục để tải tiếp.")
		_finish_active_slot()
		return

	_start_verification(pid)


func _handle_network_drop(error_code: String, message_vi: String) -> void:
	var pid: String = _active_pack_id
	_close_part_file()
	_close_http_client()
	if not pid.is_empty():
		_set_pack_status(pid, PackStatus.PAUSED)
		_emit_pack_error(pid, error_code, message_vi)
	_finish_active_slot()


func _fail_active_download(error_code: String, message_vi: String, delete_part: bool) -> void:
	var pid: String = _active_pack_id
	_close_hash_state()
	_close_part_file()
	_close_http_client()
	if delete_part and not pid.is_empty():
		_remove_part_files(pid)
	if not pid.is_empty():
		_set_pack_status(pid, PackStatus.FAILED)
		_emit_pack_error(pid, error_code, message_vi)
	_finish_active_slot()


func _finish_active_slot() -> void:
	_active_pack_id = ""
	_reset_transfer_counters()
	if _download_queue.is_empty():
		_set_keep_screen_on(false)
	else:
		_start_next_in_queue()


# --- Internal Time-Sliced SHA-256 Verification & Atomic Install ---

func _start_verification(pack_id: String) -> void:
	_close_http_client()
	_close_part_file()
	_set_pack_status(pack_id, PackStatus.VERIFYING_HASH)
	_set_keep_screen_on(true)

	var part_path: String = _get_part_path(pack_id)
	if not FileAccess.file_exists(part_path):
		_fail_active_download("ERR_FILE_MISSING", "Không tìm thấy tệp tạm để xác thực SHA-256.", true)
		return

	_hash_file = FileAccess.open(part_path, FileAccess.READ)
	if _hash_file == null:
		_fail_active_download("ERR_FILE_IO", "Không thể mở tệp tạm để kiểm tra toàn vẹn.", false)
		return

	_hash_total_bytes = int(_hash_file.get_length())
	_hash_done_bytes = 0
	_verify_ratio = 0.0
	_hash_ctx = HashingContext.new()
	var err: Error = _hash_ctx.start(HashingContext.HASH_SHA256)
	if err != OK:
		_close_hash_state()
		_fail_active_download("ERR_HASH_INIT", "Không thể khởi tạo bộ kiểm tra SHA-256.", false)
		return

	_is_verifying = true
	_emit_verify_progress(pack_id, 0.0)


func _process_verification() -> void:
	if not _is_verifying or _hash_file == null or _hash_ctx == null:
		return

	for _i in range(MAX_HASH_BLOCKS_PER_FRAME):
		if _hash_file.eof_reached():
			break
		var buf: PackedByteArray = _hash_file.get_buffer(HASH_BLOCK_BYTES)
		if buf.is_empty():
			break
		_hash_ctx.update(buf)
		_hash_done_bytes += buf.size()

	var ratio: float = 1.0
	if _hash_total_bytes > 0:
		ratio = clampf(float(_hash_done_bytes) / float(_hash_total_bytes), 0.0, 1.0)
	_verify_ratio = ratio
	_emit_verify_progress(_active_pack_id, ratio)

	if _hash_file.eof_reached() or _hash_done_bytes >= _hash_total_bytes:
		var digest: String = _hash_ctx.finish().hex_encode().to_lower()
		_close_hash_state()
		_finalize_verified_pack(_active_pack_id, digest)


func _finalize_verified_pack(pack_id: String, digest: String) -> void:
	var part_path: String = _get_part_path(pack_id)
	var final_path: String = _get_pck_path(pack_id)

	if digest != _expected_sha256.to_lower():
		_fail_active_download(
			"ERR_HASH_MISMATCH",
			"Tệp tải bị lỗi toàn vẹn SHA-256, đã tự động dọn dẹp. Vui lòng tải lại.",
			true
		)
		return

	# Verify Godot PCK magic header ("GDPC")
	var magic_ok: bool = false
	var mf: FileAccess = FileAccess.open(part_path, FileAccess.READ)
	if mf != null:
		if mf.get_length() >= 4:
			var hdr: PackedByteArray = mf.get_buffer(4)
			magic_ok = (
				hdr.size() == 4
				and hdr[0] == _GDPC_B0
				and hdr[1] == _GDPC_B1
				and hdr[2] == _GDPC_B2
				and hdr[3] == _GDPC_B3
			)
		mf.close()
	if not magic_ok:
		_fail_active_download(
			"ERR_INVALID_PCK",
			"Tệp tải không phải gói tài nguyên Godot PCK hợp lệ, đã tự động dọn dẹp.",
			true
		)
		return

	var final_size: int = _get_file_size(part_path)
	if FileAccess.file_exists(final_path):
		var rm_err: Error = DirAccess.remove_absolute(final_path)
		if rm_err != OK:
			_fail_active_download("ERR_FILE_REPLACE", "Không thể thay thế tệp gói cũ (mã %d)." % int(rm_err), false)
			return

	var rn_err: Error = DirAccess.rename_absolute(part_path, final_path)
	if rn_err != OK:
		_fail_active_download("ERR_FILE_RENAME", "Không thể lưu hoàn tất tệp gói (mã %d)." % int(rn_err), false)
		return

	var meta_path: String = _get_part_meta_path(pack_id)
	if FileAccess.file_exists(meta_path):
		DirAccess.remove_absolute(meta_path)

	var info: Dictionary = (_manifest_packs[pack_id] as Dictionary) if _manifest_packs.has(pack_id) else {}
	var pack_engine: String = _resolve_pack_engine_version(info)
	if pack_engine.is_empty():
		pack_engine = get_current_engine_version()

	_installed_state[pack_id] = {
		"version": str(info.get("version", _expected_version)),
		"engine_version": pack_engine,
		"sha256": digest,
		"size_bytes": final_size,
		"replace_files": bool(info.get("replace_files", false)),
		"category": str(info.get("category", "")),
		"required_for_chapters": _extract_string_array(info.get("required_for_chapters", [])),
		"optional_for_chapters": _extract_string_array(info.get("optional_for_chapters", [])),
		"installed_at": Time.get_datetime_string_from_system(true),
	}
	_save_state()

	if not mount_pack(pack_id):
		if FileAccess.file_exists(final_path):
			DirAccess.remove_absolute(final_path)
		_installed_state.erase(pack_id)
		_save_state()
		_fail_active_download("ERR_MOUNT_FAILED", "Không thể nạp gói tài nguyên .pck vào trò chơi.", false)
		return

	_pack_errors.erase(pack_id)
	_set_pack_status(pack_id, PackStatus.INSTALLED)
	_emit_pack_installed(pack_id)
	_finish_active_slot()


# --- Internal Cleanup Helpers ---

func _cancel_in_flight_without_deleting() -> void:
	_close_hash_state()
	_close_part_file()
	_close_http_client()
	_active_pack_id = ""
	_download_queue.clear()
	_reset_transfer_counters()
	_set_keep_screen_on(false)
	if _manifest_http != null and is_instance_valid(_manifest_http):
		_manifest_http.cancel_request()
	is_refreshing_manifest = false


func _close_http_client() -> void:
	if _http_client != null:
		_http_client.close()
		_http_client = null
	_stream_phase = _StreamPhase.IDLE


func _close_part_file() -> void:
	if _part_file != null:
		_part_file.flush()
		_part_file.close()
		_part_file = null


func _close_hash_state() -> void:
	_is_verifying = false
	if _hash_file != null:
		_hash_file.close()
		_hash_file = null
	_hash_ctx = null


func _reset_transfer_counters() -> void:
	_active_url = ""
	_active_path_and_query = "/"
	_expected_url = ""
	_expected_version = ""
	_expected_sha256 = ""
	_expected_size = 0
	_resume_offset = 0
	_bytes_done = 0
	_bytes_total = 0
	_speed_bps = 0.0
	_speed_sample_bytes = 0
	_speed_sample_elapsed = 0.0
	_progress_emit_elapsed = 0.0
	_stall_elapsed = 0.0
	_redirect_count = 0
	_retried_from_zero = false
	_hash_total_bytes = 0
	_hash_done_bytes = 0
	_verify_ratio = 0.0


func _remove_part_files(pack_id: String) -> void:
	var part_path: String = _get_part_path(pack_id)
	if FileAccess.file_exists(part_path):
		DirAccess.remove_absolute(part_path)
	var meta_path: String = _get_part_meta_path(pack_id)
	if FileAccess.file_exists(meta_path):
		DirAccess.remove_absolute(meta_path)


func _set_keep_screen_on(enabled: bool) -> void:
	if _keep_screen_on_active == enabled:
		return
	_keep_screen_on_active = enabled
	if DisplayServer.get_name() != "headless":
		DisplayServer.screen_set_keep_on(enabled)


# --- Internal HTTP Header, URL & File Helpers ---

func _get_response_headers_lower() -> Dictionary:
	var out: Dictionary = {}
	if _http_client == null:
		return out
	var raw_headers: PackedStringArray = _http_client.get_response_headers()
	for line in raw_headers:
		var sep: int = line.find(":")
		if sep <= 0:
			continue
		var k: String = line.substr(0, sep).strip_edges().to_lower()
		var v: String = line.substr(sep + 1).strip_edges()
		out[k] = v
	return out


func _resolve_redirect_url(base_url: String, location: String) -> String:
	var loc: String = location.strip_edges()
	var loc_lower: String = loc.to_lower()
	if loc_lower.begins_with("http://") or loc_lower.begins_with("https://"):
		return loc
	var parsed: Dictionary = parse_url(base_url)
	if not bool(parsed.get("ok", false)):
		return loc
	var scheme: String = str(parsed["scheme"])
	if loc.begins_with("//"):
		return scheme + ":" + loc

	var host: String = str(parsed["host"])
	var port: int = int(parsed["port"])
	var default_port: int = 443 if scheme == "https" else 80
	var host_fmt: String = ("[%s]" % host) if host.contains(":") else host
	var authority: String = host_fmt if port == default_port else ("%s:%d" % [host_fmt, port])

	if loc.begins_with("/"):
		return "%s://%s%s" % [scheme, authority, loc]

	var base_pq: String = str(parsed["path_and_query"])
	var q_idx: int = base_pq.find("?")
	var base_path: String = base_pq.substr(0, q_idx) if q_idx >= 0 else base_pq
	var last_slash: int = base_path.rfind("/")
	var dir_prefix: String = base_path.substr(0, last_slash + 1) if last_slash >= 0 else "/"
	return "%s://%s%s%s" % [scheme, authority, dir_prefix, loc]


func _parse_content_range(header_val: String) -> Dictionary:
	if header_val.is_empty():
		return {"valid": false, "start": -1, "end": -1, "total": -1}
	var lower: String = header_val.to_lower()
	if not lower.begins_with("bytes "):
		return {"valid": false, "start": -1, "end": -1, "total": -1}
	var spec: String = header_val.substr(6).strip_edges()
	var slash_idx: int = spec.find("/")
	if slash_idx <= 0:
		return {"valid": false, "start": -1, "end": -1, "total": -1}
	var range_part: String = spec.substr(0, slash_idx).strip_edges()
	var total_part: String = spec.substr(slash_idx + 1).strip_edges()
	var dash_idx: int = range_part.find("-")
	if dash_idx <= 0:
		return {"valid": false, "start": -1, "end": -1, "total": -1}
	var start_str: String = range_part.substr(0, dash_idx).strip_edges()
	var end_str: String = range_part.substr(dash_idx + 1).strip_edges()
	if not start_str.is_valid_int() or not end_str.is_valid_int():
		return {"valid": false, "start": -1, "end": -1, "total": -1}
	var total_val: int = -1
	if total_part != "*":
		if not total_part.is_valid_int():
			return {"valid": false, "start": -1, "end": -1, "total": -1}
		total_val = int(total_part)
	return {
		"valid": true,
		"start": int(start_str),
		"end": int(end_str),
		"total": total_val,
	}


func _write_part_meta(pack_id: String) -> void:
	var meta: Dictionary = {
		"id": pack_id,
		"version": _expected_version,
		"sha256": _expected_sha256,
		"size_bytes": _expected_size,
		"url": _expected_url,
	}
	_write_text_atomic(_get_part_meta_path(pack_id), JSON.stringify(meta, "\t"))


func _read_part_meta(pack_id: String) -> Dictionary:
	var text: String = _read_text_file(_get_part_meta_path(pack_id))
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _has_matching_part_file(pack_id: String) -> bool:
	var part_path: String = _get_part_path(pack_id)
	var meta_path: String = _get_part_meta_path(pack_id)
	if not FileAccess.file_exists(part_path) or not FileAccess.file_exists(meta_path):
		return false
	if not _manifest_packs.has(pack_id):
		return false
	var info: Dictionary = _manifest_packs[pack_id] as Dictionary
	var meta: Dictionary = _read_part_meta(pack_id)
	if meta.is_empty():
		return false
	return (
		str(meta.get("id", "")) == pack_id
		and str(meta.get("sha256", "")).to_lower() == str(info.get("sha256", "")).to_lower()
		and str(meta.get("version", "")) == str(info.get("version", ""))
	)


func _ensure_dlc_root() -> void:
	if _dlc_root.is_empty():
		_dlc_root = DEFAULT_DLC_ROOT
	DirAccess.make_dir_recursive_absolute(_dlc_root)


func _get_pck_path(pack_id: String) -> String:
	return _join_path(_dlc_root, pack_id + ".pck")


func _get_part_path(pack_id: String) -> String:
	return _join_path(_dlc_root, pack_id + ".pck.part")


func _get_part_meta_path(pack_id: String) -> String:
	return _join_path(_dlc_root, pack_id + ".part.meta.json")


func _join_path(base_dir: String, leaf: String) -> String:
	if base_dir.ends_with("/") or base_dir.ends_with("\\"):
		return base_dir + leaf
	return base_dir + "/" + leaf


func _get_file_size(fpath: String) -> int:
	if not FileAccess.file_exists(fpath):
		return 0
	var f: FileAccess = FileAccess.open(fpath, FileAccess.READ)
	if f == null:
		return 0
	var sz: int = int(f.get_length())
	f.close()
	return sz


func _read_text_file(fpath: String) -> String:
	if not FileAccess.file_exists(fpath):
		return ""
	var f: FileAccess = FileAccess.open(fpath, FileAccess.READ)
	if f == null:
		return ""
	var text: String = f.get_as_text()
	f.close()
	return text


func _write_text_atomic(fpath: String, content: String) -> bool:
	var tmp_path: String = fpath + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(content)
	f.flush()
	f.close()
	if FileAccess.file_exists(fpath):
		DirAccess.remove_absolute(fpath)
	var err: Error = DirAccess.rename_absolute(tmp_path, fpath)
	if err != OK:
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(tmp_path)
		return false
	return true


func _res_exists(res_path: String) -> bool:
	return FileAccess.file_exists(res_path) or ResourceLoader.exists(res_path)


func _resolve_pack_engine_version(info: Dictionary) -> String:
	var ver: String = str(info.get("engine_version", "")).strip_edges()
	if ver.is_empty():
		ver = manifest_engine_version
	return ver


func _extract_string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for item_v in raw as Array:
			var s: String = str(item_v).strip_edges()
			if not s.is_empty():
				out.append(s)
	return out


func _get_ordered_active_pack_ids() -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	for pid in _pack_order:
		if _active_packs.has(pid):
			seen[pid] = true
			out.append(pid)
	var extras: Array[String] = []
	for key_v in _active_packs.keys():
		var pid: String = str(key_v)
		if not seen.has(pid):
			extras.append(pid)
	extras.sort()
	for pid in extras:
		out.append(pid)
	return out


func _pack_matches_chapter(pack_id: String, chapter_id: String) -> bool:
	if _manifest_packs.has(pack_id):
		var info: Dictionary = _manifest_packs[pack_id] as Dictionary
		if str(info.get("chapter_id", "")) == chapter_id:
			return true
		if _extract_string_array(info.get("required_for_chapters", [])).has(chapter_id):
			return true
		if _extract_string_array(info.get("optional_for_chapters", [])).has(chapter_id):
			return true
		if _extract_string_array(info.get("chapters", [])).has(chapter_id):
			return true

	if _installed_state.has(pack_id):
		var st: Dictionary = _installed_state[pack_id] as Dictionary
		if _extract_string_array(st.get("required_for_chapters", [])).has(chapter_id):
			return true
		if _extract_string_array(st.get("optional_for_chapters", [])).has(chapter_id):
			return true

	if pack_id.begins_with("pack_ch"):
		var suffix: String = pack_id.trim_prefix("pack_")
		if chapter_id == suffix or chapter_id.begins_with(suffix + "_"):
			return true
	return false


# --- Safe Autoload, Constants & Signal Dispatch ---

func _get_autoload(node_name: String) -> Node:
	var tree: SceneTree = get_tree()
	if tree != null and tree.root != null:
		return tree.root.get_node_or_null(node_name)
	return null


func _is_campaign_flag_enabled(flag_name: String, default_val: bool) -> bool:
	var cs: Node = _get_autoload("CampaignState")
	if cs == null:
		return default_val
	var val: Variant = cs.get(flag_name)
	if val == null:
		return default_val
	return bool(val)


func _get_gc_constant_map() -> Dictionary:
	var gc_script: GDScript = GameConstants as GDScript
	if gc_script != null:
		return gc_script.get_script_constant_map()
	return {}


func _get_gc_string(const_name: String, fallback: String) -> String:
	var cmap: Dictionary = _get_gc_constant_map()
	if cmap.has(const_name):
		var s: String = str(cmap[const_name]).strip_edges()
		if not s.is_empty():
			return s
	return fallback


func _get_gc_int(const_name: String, fallback: int) -> int:
	var cmap: Dictionary = _get_gc_constant_map()
	if cmap.has(const_name):
		var v: int = int(cmap[const_name])
		if v > 0:
			return v
	return fallback


func _get_gc_float(const_name: String, fallback: float) -> float:
	var cmap: Dictionary = _get_gc_constant_map()
	if cmap.has(const_name):
		var v: float = float(cmap[const_name])
		if v > 0.0:
			return v
	return fallback


func _set_pack_status(pack_id: String, new_status: int, emit_signal_if_changed: bool = true) -> void:
	if pack_id.is_empty():
		return
	var prev_exists: bool = _pack_status.has(pack_id)
	var prev_status: int = int(_pack_status[pack_id]) if prev_exists else -1
	_pack_status[pack_id] = new_status
	if emit_signal_if_changed and prev_status != new_status:
		dlc_pack_status_changed.emit(pack_id, new_status)
		var eb: Node = _get_autoload("EventBus")
		if eb != null and eb.has_signal("dlc_pack_status_changed"):
			eb.emit_signal("dlc_pack_status_changed", pack_id, new_status)


func _emit_manifest_updated(online_ok: bool) -> void:
	dlc_manifest_updated.emit(online_ok)
	var eb: Node = _get_autoload("EventBus")
	if eb != null and eb.has_signal("dlc_manifest_updated"):
		eb.emit_signal("dlc_manifest_updated", online_ok)


func _emit_download_progress(pack_id: String, bytes_done: int, bytes_total: int, speed_bps: float) -> void:
	dlc_download_progress.emit(pack_id, bytes_done, bytes_total, speed_bps)
	var eb: Node = _get_autoload("EventBus")
	if eb != null and eb.has_signal("dlc_download_progress"):
		eb.emit_signal("dlc_download_progress", pack_id, bytes_done, bytes_total, speed_bps)


func _emit_verify_progress(pack_id: String, ratio: float) -> void:
	dlc_verify_progress.emit(pack_id, ratio)
	var eb: Node = _get_autoload("EventBus")
	if eb != null and eb.has_signal("dlc_verify_progress"):
		eb.emit_signal("dlc_verify_progress", pack_id, ratio)


func _emit_pack_installed(pack_id: String) -> void:
	dlc_pack_installed.emit(pack_id)
	var eb: Node = _get_autoload("EventBus")
	if eb != null and eb.has_signal("dlc_pack_installed"):
		eb.emit_signal("dlc_pack_installed", pack_id)


func _emit_pack_deleted(pack_id: String, freed_bytes: int) -> void:
	dlc_pack_deleted.emit(pack_id, freed_bytes)
	var eb: Node = _get_autoload("EventBus")
	if eb != null and eb.has_signal("dlc_pack_deleted"):
		eb.emit_signal("dlc_pack_deleted", pack_id, freed_bytes)


func _emit_pack_error(pack_id: String, error_code: String, message_vi: String) -> void:
	if not pack_id.is_empty():
		_pack_errors[pack_id] = message_vi
	dlc_pack_error.emit(pack_id, error_code, message_vi)
	var eb: Node = _get_autoload("EventBus")
	if eb != null and eb.has_signal("dlc_pack_error"):
		eb.emit_signal("dlc_pack_error", pack_id, error_code, message_vi)
