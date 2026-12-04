class_name CloudSync
extends Node

## Cross-device xServer save sync client using Godot HTTPRequest.
## Mirrors xConflict's CloudSyncClient protocol:
##   GET /api/health
##   GET /api/save?profile=<id>
##   PUT /api/save?profile=<id>

signal sync_status_changed(status_text: String, is_syncing: bool)
signal health_checked(ok: bool, message: String)
signal remote_state_applied(revision: int)

var is_syncing: bool = false
var status_text: String = "Not configured"
var last_synced_ms: int = 0

var _busy_http: HTTPRequest = null


func _ready() -> void:
	_refresh_idle_status()


func _refresh_idle_status() -> void:
	var url := SettingsStore.load_sync_url()
	if url.is_empty():
		status_text = "Not configured"
	else:
		status_text = "Ready (rev %d)" % GameState.sync_revision
	sync_status_changed.emit(status_text, is_syncing)


static func normalize_url(raw: String) -> String:
	var trimmed := raw.strip_edges().trim_suffix("/")
	if trimmed.is_empty():
		return ""
	var lower := trimmed.to_lower()
	if lower.begins_with("http://") or lower.begins_with("https://"):
		return trimmed
	var is_local := lower.begins_with("localhost") or lower.begins_with("127.") or lower.begins_with("192.168.") or lower.begins_with("10.") or lower.begins_with("[")
	return ("http://" if is_local else "https://") + trimmed


static func sanitize_profile(raw: String) -> String:
	var out := ""
	for i in range(raw.length()):
		var ch := raw[i]
		if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-":
			out += ch
		else:
			out += "_"
	out = out.strip_edges()
	if out.is_empty():
		return "default"
	return out.substr(0, 48)


func _build_headers(with_json: bool = false) -> PackedStringArray:
	var hdrs := PackedStringArray(["Accept: application/json"])
	if with_json:
		hdrs.append("Content-Type: application/json; charset=utf-8")
	var key := SettingsStore.load_sync_key()
	if not key.is_empty():
		hdrs.append("X-Sync-Key: " + key)
	return hdrs


func _create_req() -> HTTPRequest:
	var req := HTTPRequest.new()
	req.timeout = 8.0
	add_child(req)
	return req


func test_health() -> void:
	var base := normalize_url(SettingsStore.load_sync_url())
	if base.is_empty():
		status_text = "Enter server hostname or IP"
		sync_status_changed.emit(status_text, false)
		health_checked.emit(false, status_text)
		return

	var req := _create_req()
	var start_ms := Time.get_ticks_msec()
	status_text = "Testing connection..."
	is_syncing = true
	sync_status_changed.emit(status_text, true)

	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray):
		req.queue_free()
		is_syncing = false
		var elapsed := Time.get_ticks_msec() - start_ms
		if result != HTTPRequest.RESULT_SUCCESS:
			status_text = "Unreachable (err %d)" % result
			sync_status_changed.emit(status_text, false)
			health_checked.emit(false, status_text)
			return
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		if code >= 200 and code < 300 and typeof(parsed) == TYPE_DICTIONARY and bool(parsed.get("ok", false)):
			status_text = "Connected (%dms)" % elapsed
			sync_status_changed.emit(status_text, false)
			health_checked.emit(true, status_text)
		else:
			status_text = "HTTP %d" % code
			sync_status_changed.emit(status_text, false)
			health_checked.emit(false, status_text)
	)
	var err := req.request(base + "/api/health", _build_headers(false), HTTPClient.METHOD_GET)
	if err != OK:
		req.queue_free()
		is_syncing = false
		status_text = "Request error %d" % err
		sync_status_changed.emit(status_text, false)
		health_checked.emit(false, status_text)


func sync_now(prefer_pull: bool = false, force_push: bool = false) -> void:
	if is_syncing:
		return
	var base := normalize_url(SettingsStore.load_sync_url())
	if base.is_empty():
		status_text = "Not configured"
		sync_status_changed.emit(status_text, false)
		return

	var prof := sanitize_profile(SettingsStore.load_sync_profile())
	is_syncing = true
	status_text = "Checking xServer..."
	sync_status_changed.emit(status_text, true)

	if force_push:
		_push_state(base, prof, true)
		return

	var req := _create_req()
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray):
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
			is_syncing = false
			status_text = "Offline (local saved)"
			sync_status_changed.emit(status_text, false)
			return

		var parsed = JSON.parse_string(body.get_string_from_utf8())
		if typeof(parsed) != TYPE_DICTIONARY:
			is_syncing = false
			status_text = "Invalid server reply"
			sync_status_changed.emit(status_text, false)
			return

		var exists := bool(parsed.get("exists", false))
		var remote_rev := int(parsed.get("revision", 0))
		var remote_ts := int(parsed.get("savedAtMs", 0))
		var remote_state = parsed.get("state", null)

		if exists and typeof(remote_state) == TYPE_DICTIONARY:
			var local_rev := GameState.sync_revision
			var local_has_progress := GameState.has_meaningful_progress()
			# Pull if remote is ahead, or user asked to pull, or local is untouched starter
			if prefer_pull or remote_rev > local_rev or (not local_has_progress and int(parsed.get("progressScore", 0)) > 600):
				GameState.apply_remote_state(remote_state, remote_rev, remote_ts)
				is_syncing = false
				last_synced_ms = int(Time.get_unix_time_from_system() * 1000.0)
				status_text = "Pulled rev %d" % remote_rev
				sync_status_changed.emit(status_text, false)
				remote_state_applied.emit(remote_rev)
				return

		# Otherwise push local state if local has meaningful progress or server is empty
		if GameState.has_meaningful_progress() or not exists:
			_push_state(base, prof, false)
		else:
			is_syncing = false
			status_text = "In sync (rev %d)" % GameState.sync_revision
			sync_status_changed.emit(status_text, false)
	)
	var err := req.request("%s/api/save?profile=%s" % [base, prof.uri_encode()], _build_headers(false), HTTPClient.METHOD_GET)
	if err != OK:
		req.queue_free()
		is_syncing = false
		status_text = "Offline (local saved)"
		sync_status_changed.emit(status_text, false)


func _push_state(base: String, prof: String, force: bool) -> void:
	status_text = "Uploading save..."
	sync_status_changed.emit(status_text, true)

	var state_dict := GameState.serialize_state()
	var now_ms := int(Time.get_unix_time_from_system() * 1000.0)
	var payload := {
		"savedAtMs": now_ms,
		"deviceId": SettingsStore.load_or_create_device_id(),
		"baseRevision": GameState.sync_revision,
		"force": force,
		"state": state_dict,
	}

	var req := _create_req()
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray):
		req.queue_free()
		is_syncing = false
		if result != HTTPRequest.RESULT_SUCCESS:
			status_text = "Upload failed (err %d)" % result
			sync_status_changed.emit(status_text, false)
			return
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		if code >= 200 and code < 300 and typeof(parsed) == TYPE_DICTIONARY and bool(parsed.get("ok", false)):
			var new_rev := int(parsed.get("revision", GameState.sync_revision + 1))
			GameState.sync_revision = new_rev
			GameState.save_updated_at_ms = now_ms
			GameState.save_game(false)
			last_synced_ms = now_ms
			status_text = "Synced (rev %d)" % new_rev
			sync_status_changed.emit(status_text, false)
		elif code == 409 and typeof(parsed) == TYPE_DICTIONARY:
			var reason := str(parsed.get("reason", "conflict"))
			var srv = parsed.get("server", null)
			if reason in ["stale_revision", "starter_overwrite_blocked"] and typeof(srv) == TYPE_DICTIONARY and typeof(srv.get("state", null)) == TYPE_DICTIONARY:
				var srev := int(srv.get("revision", 0))
				var sts := int(srv.get("savedAtMs", 0))
				GameState.apply_remote_state(srv["state"], srev, sts)
				status_text = "Auto-pulled rev %d" % srev
				sync_status_changed.emit(status_text, false)
				remote_state_applied.emit(srev)
			else:
				status_text = "Conflict: %s" % reason
				sync_status_changed.emit(status_text, false)
		else:
			status_text = "Sync HTTP %d" % code
			sync_status_changed.emit(status_text, false)
	)
	var err := req.request(
		"%s/api/save?profile=%s" % [base, prof.uri_encode()],
		_build_headers(true),
		HTTPClient.METHOD_PUT,
		JSON.stringify(payload)
	)
	if err != OK:
		req.queue_free()
		is_syncing = false
		status_text = "Upload error %d" % err
		sync_status_changed.emit(status_text, false)
