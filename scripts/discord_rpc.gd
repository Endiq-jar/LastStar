extends Node
## Always-active Discord Rich Presence controller (`DiscordRpc`).
##
## Uses `LastStarNative`'s background IPC worker thread on Windows & Linux so
## Discord Rich Presence stays connected and refreshed even when the game is
## paused or minimized to the taskbar. On Android (where Discord has no local
## IPC socket), it tracks the same live presence state cleanly and optionally
## forwards updates if a user configures `DISCORD_RPC_RELAY_URL` /
## `user://discord_rpc.cfg`.

const NativeBridge := preload("res://scripts/performance/native_bridge.gd")
const AUTH_SECRET_PATH := "res://scripts/auth_secret.gd"
const DISCORD_CFG_PATH := "user://discord_rpc.cfg"
const OAUTH_CFG_PATH := "user://oauth_providers.cfg"
const DEFAULT_DISCORD_APP_ID := "1577141268096491691"
const REFRESH_INTERVAL_SEC := 5.0

var _app_id := ""
var _relay_url := ""
var _large_image := "laststar_logo"
var _start_unix := 0
var _started := false
var _minimized := false
var _sync_timer := 0.0
var _last_payload_json := ""
var _last_activity: Dictionary = {}
var _http: HTTPRequest


func _ready() -> void:
	name = "DiscordRpc"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start_unix = int(Time.get_unix_time_from_system())
	_http = HTTPRequest.new()
	_http.name = "DiscordRpcRelayHttp"
	_http.process_mode = Node.PROCESS_MODE_ALWAYS
	_http.timeout = 5.0
	if not OS.has_feature("web"):
		_http.use_threads = true
	add_child(_http)
	reload_config()
	if not _is_automated_env():
		_ensure_started()


func _exit_tree() -> void:
	shutdown()


func _process(delta: float) -> void:
	if _is_automated_env():
		return
	if _app_id == "" and _relay_url == "":
		return
	_sync_timer += delta
	if _sync_timer >= REFRESH_INTERVAL_SEC:
		_sync_timer = 0.0
		sync_presence(false)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			_minimized = true
			if is_inside_tree() and not _is_automated_env():
				sync_presence(true)
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			_minimized = false
			if is_inside_tree() and not _is_automated_env():
				sync_presence(true)


func reload_config() -> void:
	_app_id = resolve_app_id()
	_relay_url = resolve_relay_url()
	_large_image = resolve_large_image()


static func _cfg_or_env(env_a: String, env_b: String, cfg_key: String) -> String:
	var val := OS.get_environment(env_a).strip_edges()
	if val != "":
		return val
	val = OS.get_environment(env_b).strip_edges()
	if val != "":
		return val
	if FileAccess.file_exists(DISCORD_CFG_PATH):
		var dcfg := ConfigFile.new()
		if dcfg.load(DISCORD_CFG_PATH) == OK:
			val = str(dcfg.get_value("discord", cfg_key, "")).strip_edges()
			if val != "":
				return val
	return ""


static func resolve_app_id() -> String:
	var direct := _cfg_or_env("LASTSTAR_DISCORD_RPC_APP_ID", "DISCORD_RPC_APP_ID", "app_id")
	if direct != "":
		return direct
	var env_cid := OS.get_environment("LASTSTAR_DISCORD_CLIENT_ID").strip_edges()
	if env_cid != "":
		return env_cid
	env_cid = OS.get_environment("DISCORD_CLIENT_ID").strip_edges()
	if env_cid != "":
		return env_cid
	if FileAccess.file_exists(OAUTH_CFG_PATH):
		var ocfg := ConfigFile.new()
		if ocfg.load(OAUTH_CFG_PATH) == OK:
			var local_id := str(ocfg.get_value("discord", "client_id", "")).strip_edges()
			if local_id != "":
				return local_id
	if ResourceLoader.exists(AUTH_SECRET_PATH):
		var res: Resource = load(AUTH_SECRET_PATH)
		if res != null:
			if res.has_method("discord_rpc_app_id"):
				var rid := str(res.call("discord_rpc_app_id")).strip_edges()
				if rid != "":
					return rid
			if res.has_method("provider_config"):
				var pdata: Variant = res.call("provider_config", "discord")
				if pdata is Dictionary:
					var cid := str((pdata as Dictionary).get("client_id", "")).strip_edges()
					if cid != "":
						return cid
	return DEFAULT_DISCORD_APP_ID


static func resolve_relay_url() -> String:
	var direct := _cfg_or_env("LASTSTAR_DISCORD_RPC_RELAY_URL", "DISCORD_RPC_RELAY_URL", "relay_url")
	if direct != "":
		return direct
	if ResourceLoader.exists(AUTH_SECRET_PATH):
		var res: Resource = load(AUTH_SECRET_PATH)
		if res != null and res.has_method("discord_rpc_relay_url"):
			return str(res.call("discord_rpc_relay_url")).strip_edges()
	return ""


static func resolve_large_image() -> String:
	var img := _cfg_or_env("LASTSTAR_DISCORD_RPC_IMAGE", "DISCORD_RPC_LARGE_IMAGE", "large_image")
	return img if img != "" else "laststar_logo"


func _is_automated_env() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	var root := get_tree().root if is_inside_tree() else null
	if root != null:
		for probe_name in ["RenderProbe", "CompileCheck", "MeshCheck"]:
			if root.get_node_or_null(probe_name) != null:
				return true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			return true
	return false


func _ensure_started() -> void:
	if _app_id == "":
		return
	var payload := build_activity_payload()
	_last_activity = payload
	var json_str := JSON.stringify(payload)
	_last_payload_json = json_str
	_started = NativeBridge.discord_rpc_start(_app_id, json_str) or _started
	_send_relay(payload)


func build_activity_payload() -> Dictionary:
	var g := get_node_or_null("/root/Game")
	var details := "In Main Menu"
	var state_line := "Preparing the journey"
	var small_text := "LastStar"
	if g != null:
		var booted := bool(g.get("booted"))
		var paused := bool(g.get("is_paused"))
		var party_arr: Variant = g.get("PARTY")
		var party_idx := int(g.get("party_index"))
		var hero_name := "Sora"
		var hero_elem := "Anemo"
		if party_arr is Array and not (party_arr as Array).is_empty():
			var parr: Array = party_arr as Array
			var item: Variant = parr[clampi(party_idx, 0, parr.size() - 1)]
			if item is Dictionary:
				var hdict: Dictionary = item as Dictionary
				hero_name = str(hdict.get("name", "Sora"))
				hero_elem = str(hdict.get("element", "Anemo"))
		small_text = "%s (%s)" % [hero_name, hero_elem]
		var wp := str(g.get("last_waypoint_name"))
		if wp == "":
			wp = "Ashvale"
		var sigils := int(g.get("sigils_collected"))
		var total_sigils := int(g.get("TOTAL_SIGILS"))
		if total_sigils <= 0:
			total_sigils = 12
		if booted:
			if _minimized:
				details = "Minimized · %s" % wp
			elif paused:
				details = "Paused · %s" % wp
			else:
				details = "Exploring %s" % wp
			state_line = "%s · Sigils %d/%d" % [hero_name, sigils, total_sigils]
		else:
			if _minimized:
				details = "Minimized · Main Menu"
			else:
				details = "In Main Menu"
			var auth: Variant = g.get("_auth_manager")
			if auth != null and auth is Node and bool((auth as Node).call("is_signed_in")):
				state_line = "Signed in as %s" % str((auth as Node).call("current_display_name"))
			else:
				state_line = "Ready to explore Teyra"
	return {
		"details": details,
		"state": state_line,
		"timestamps": {"start": _start_unix},
		"assets": {
			"large_image": _large_image,
			"large_text": "LastStar",
			"small_text": small_text,
		},
		"instance": false,
	}


func sync_presence(force: bool = false) -> void:
	var payload := build_activity_payload()
	_last_activity = payload
	var json_str := JSON.stringify(payload)
	if not force and json_str == _last_payload_json:
		return
	_last_payload_json = json_str
	if _is_automated_env():
		return
	if _app_id != "":
		if not _started:
			_started = NativeBridge.discord_rpc_start(_app_id, json_str)
		else:
			NativeBridge.discord_rpc_update(json_str)
	_send_relay(payload)


func _send_relay(payload: Dictionary) -> void:
	if _relay_url == "" or _http == null or not is_instance_valid(_http) or _is_automated_env():
		return
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	var headers := PackedStringArray(["Content-Type: application/json"])
	_http.request(_relay_url, headers, HTTPClient.METHOD_POST, JSON.stringify({"app_id": _app_id, "activity": payload}))


func shutdown() -> void:
	if _started:
		_started = false
		NativeBridge.discord_rpc_stop()


func set_test_minimized(minimized: bool) -> void:
	_minimized = minimized
	sync_presence(true)


func is_minimized() -> bool:
	return _minimized


func is_active() -> bool:
	return _started or not _last_activity.is_empty()


func current_activity() -> Dictionary:
	return _last_activity.duplicate(true)


func native_status() -> String:
	return NativeBridge.discord_rpc_status()
