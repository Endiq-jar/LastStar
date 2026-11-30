extends Node
## Account & first-launch authentication manager (`AuthManager`).
##
## Supports:
##   1. Google Sign-In / Sign-Up (OAuth 2.0 PKCE loopback on desktop + OAuth 2.0
##      Device Authorization Flow on Android/mobile or when loopback is unavailable).
##   2. Local Email + Password accounts with per-user salted iterated SHA-256.
##   3. Guest mode (with optional one-tap upgrade to Email/Google preserving saves).
##
## Every account stores its progression in an isolated `user://saves/<uid>/collection.cfg`
## file so multiple players on the same device never overwrite each other.

signal auth_succeeded(session: Dictionary)
signal auth_failed(message: String)
signal auth_status(message: String)
signal signed_out()
signal google_device_code_ready(user_code: String, verification_url: String)

const AUTH_SECRET_PATH := "res://scripts/auth_secret.gd"
const ACCOUNTS_INDEX_PATH := "user://accounts_index.cfg"
const SESSION_PATH := "user://auth_session.cfg"
const GOOGLE_LOCAL_CFG_PATH := "user://google_oauth.cfg"
const SAVES_ROOT := "user://saves"
const LEGACY_COLLECTION_PATH := "user://collection.cfg"
const LEGACY_MIGRATED_MARKER := "user://saves/.legacy_migrated"

const GOOGLE_AUTH_URL := "https://accounts.google.com/o/oauth2/v2/auth"
const GOOGLE_TOKEN_URL := "https://oauth2.googleapis.com/token"
const GOOGLE_DEVICE_URL := "https://oauth2.googleapis.com/device/code"
const GOOGLE_USERINFO_URL := "https://www.googleapis.com/oauth2/v3/userinfo"
const PASSWORD_HASH_ROUNDS := 4000

var _session: Dictionary = {}
var _http: HTTPRequest
var _http_stage := ""
var _tcp_server: TCPServer
var _tcp_port := 0
var _oauth_state := ""
var _oauth_verifier := ""
var _oauth_redirect_uri := ""
var _oauth_deadline_ms := 0
var _device_code := ""
var _device_interval := 5.0
var _device_poll_timer := 0.0
var _device_deadline_ms := 0
var _flow_active := false
var _crypto := Crypto.new()


func _ready() -> void:
	name = "AuthManager"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new()
	_http.name = "AuthHttp"
	_http.process_mode = Node.PROCESS_MODE_ALWAYS
	_http.timeout = 15.0
	if not OS.has_feature("web"):
		_http.use_threads = true
	add_child(_http)
	_http.request_completed.connect(_on_http_completed)
	load_session()


func _exit_tree() -> void:
	cancel_google_flow()


func _process(delta: float) -> void:
	if not _flow_active:
		return
	var now_ms := Time.get_ticks_msec()
	if _tcp_server != null and _tcp_server.is_listening():
		if _oauth_deadline_ms > 0 and now_ms > _oauth_deadline_ms:
			cancel_google_flow()
			auth_failed.emit("Google sign-in timed out. Please try again.")
			return
		if _tcp_server.is_connection_available():
			var peer := _tcp_server.take_connection()
			if peer != null:
				_handle_oauth_callback(peer)
	elif _http_stage == "device_waiting":
		if _device_deadline_ms > 0 and now_ms > _device_deadline_ms:
			cancel_google_flow()
			auth_failed.emit("Google verification code expired. Please try again.")
			return
		_device_poll_timer -= delta
		if _device_poll_timer <= 0.0:
			_device_poll_timer = _device_interval
			_poll_google_device_token()


func is_signed_in() -> bool:
	return not _session.is_empty() and str(_session.get("uid", "")) != ""


func current_session() -> Dictionary:
	return _session.duplicate(true)


func current_uid() -> String:
	return str(_session.get("uid", ""))


func current_provider() -> String:
	return str(_session.get("provider", ""))


func current_display_name() -> String:
	return str(_session.get("display_name", "Traveller"))


func current_email() -> String:
	return str(_session.get("email", ""))


func is_guest() -> bool:
	return current_provider() == "guest"


func provider_label() -> String:
	match current_provider():
		"google":
			return "Google"
		"email":
			return "Email"
		"guest":
			return "Guest"
	return "Signed out"


func collection_file_path() -> String:
	var uid := current_uid()
	if uid == "":
		return LEGACY_COLLECTION_PATH
	var dir_path := "%s/%s" % [SAVES_ROOT, uid]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	return "%s/collection.cfg" % dir_path


static func google_client_id() -> String:
	var env_id := OS.get_environment("LASTSTAR_GOOGLE_CLIENT_ID").strip_edges()
	if env_id != "":
		return env_id
	env_id = OS.get_environment("GOOGLE_CLIENT_ID").strip_edges()
	if env_id != "":
		return env_id
	if FileAccess.file_exists(GOOGLE_LOCAL_CFG_PATH):
		var cfg := ConfigFile.new()
		if cfg.load(GOOGLE_LOCAL_CFG_PATH) == OK:
			var local_id := str(cfg.get_value("google", "client_id", "")).strip_edges()
			if local_id != "":
				return local_id
	if ResourceLoader.exists(AUTH_SECRET_PATH):
		var res: Resource = load(AUTH_SECRET_PATH)
		if res != null and res.has_method("client_id"):
			return str(res.call("client_id")).strip_edges()
	return ""


static func google_client_secret() -> String:
	var env_sec := OS.get_environment("LASTSTAR_GOOGLE_CLIENT_SECRET").strip_edges()
	if env_sec != "":
		return env_sec
	env_sec = OS.get_environment("GOOGLE_CLIENT_SECRET").strip_edges()
	if env_sec != "":
		return env_sec
	if FileAccess.file_exists(GOOGLE_LOCAL_CFG_PATH):
		var cfg := ConfigFile.new()
		if cfg.load(GOOGLE_LOCAL_CFG_PATH) == OK:
			var local_sec := str(cfg.get_value("google", "client_secret", "")).strip_edges()
			if local_sec != "":
				return local_sec
	if ResourceLoader.exists(AUTH_SECRET_PATH):
		var res: Resource = load(AUTH_SECRET_PATH)
		if res != null and res.has_method("client_secret"):
			return str(res.call("client_secret")).strip_edges()
	return ""


static func has_google_oauth_config() -> bool:
	return google_client_id() != ""


func load_session() -> bool:
	_session.clear()
	var cfg := ConfigFile.new()
	if cfg.load(SESSION_PATH) != OK:
		return false
	var uid := str(cfg.get_value("session", "uid", "")).strip_edges()
	var provider := str(cfg.get_value("session", "provider", "")).strip_edges()
	if uid == "" or provider == "":
		return false
	_session = {
		"uid": uid,
		"provider": provider,
		"email": str(cfg.get_value("session", "email", "")),
		"display_name": str(cfg.get_value("session", "display_name", "Traveller")),
		"created_at": int(cfg.get_value("session", "created_at", 0)),
		"last_login_at": int(cfg.get_value("session", "last_login_at", 0)),
	}
	return true


func _save_session(session: Dictionary, migrate_from_uid: String = "") -> void:
	_session = session.duplicate(true)
	var uid := current_uid()
	_ensure_account_save_slot(uid, migrate_from_uid)
	var cfg := ConfigFile.new()
	for k in _session.keys():
		cfg.set_value("session", str(k), _session[k])
	cfg.save(SESSION_PATH)


func _ensure_account_save_slot(uid: String, migrate_from_uid: String = "") -> void:
	if uid == "":
		return
	var dir_path := "%s/%s" % [SAVES_ROOT, uid]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var dst := "%s/collection.cfg" % dir_path
	if FileAccess.file_exists(dst):
		return
	if migrate_from_uid != "" and migrate_from_uid != uid:
		var src_guest := "%s/%s/collection.cfg" % [SAVES_ROOT, migrate_from_uid]
		if FileAccess.file_exists(src_guest):
			DirAccess.copy_absolute(ProjectSettings.globalize_path(src_guest), ProjectSettings.globalize_path(dst))
			return
	if not FileAccess.file_exists(LEGACY_MIGRATED_MARKER) and FileAccess.file_exists(LEGACY_COLLECTION_PATH):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(LEGACY_COLLECTION_PATH), ProjectSettings.globalize_path(dst))
		var mark := FileAccess.open(LEGACY_MIGRATED_MARKER, FileAccess.WRITE)
		if mark != null:
			mark.store_string(uid)
			mark.close()


func sign_out() -> void:
	cancel_google_flow()
	_session.clear()
	if FileAccess.file_exists(SESSION_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_PATH))
	signed_out.emit()


func sign_in_guest() -> Dictionary:
	cancel_google_flow()
	var idx := ConfigFile.new()
	idx.load(ACCOUNTS_INDEX_PATH)
	var guest_uid := str(idx.get_value("meta", "last_guest_uid", "")).strip_edges()
	if guest_uid == "":
		guest_uid = "guest_%s" % _random_hex(6)
		idx.set_value("meta", "last_guest_uid", guest_uid)
		idx.save(ACCOUNTS_INDEX_PATH)
	var now := int(Time.get_unix_time_from_system())
	var session := {
		"uid": guest_uid,
		"provider": "guest",
		"email": "",
		"display_name": "Guest Wanderer",
		"created_at": now,
		"last_login_at": now,
	}
	_save_session(session)
	auth_succeeded.emit(current_session())
	return current_session()


static func validate_email(raw_email: String) -> String:
	var email := raw_email.strip_edges().to_lower()
	if email.length() < 5 or email.contains(" ") or not email.contains("@"):
		return ""
	var parts := email.split("@")
	if parts.size() != 2 or parts[0].is_empty() or not parts[1].contains("."):
		return ""
	if parts[1].begins_with(".") or parts[1].ends_with("."):
		return ""
	return email


func sign_up_email(raw_email: String, password: String, raw_name: String = "", carry_guest: bool = false) -> bool:
	cancel_google_flow()
	var email := validate_email(raw_email)
	if email == "":
		auth_failed.emit("Please enter a valid email address.")
		return false
	if password.length() < 6:
		auth_failed.emit("Password must be at least 6 characters.")
		return false
	var idx := ConfigFile.new()
	idx.load(ACCOUNTS_INDEX_PATH)
	var email_hash := _sha256_hex(email).substr(0, 16)
	var sec := "email:%s" % email_hash
	if idx.has_section(sec):
		auth_failed.emit("An account with this email already exists. Switch to Sign In.")
		return false
	var salt := _random_hex(16)
	var pw_hash := _hash_password(salt, password)
	var now := int(Time.get_unix_time_from_system())
	var uid := "e_%s" % email_hash
	var display_name := raw_name.strip_edges()
	if display_name == "":
		display_name = email.split("@")[0].capitalize()
	idx.set_value(sec, "uid", uid)
	idx.set_value(sec, "email", email)
	idx.set_value(sec, "display_name", display_name)
	idx.set_value(sec, "salt", salt)
	idx.set_value(sec, "pw_hash", pw_hash)
	idx.set_value(sec, "created_at", now)
	idx.save(ACCOUNTS_INDEX_PATH)
	var prev_guest := current_uid() if (carry_guest and is_guest()) else ""
	var session := {
		"uid": uid,
		"provider": "email",
		"email": email,
		"display_name": display_name,
		"created_at": now,
		"last_login_at": now,
	}
	_save_session(session, prev_guest)
	auth_succeeded.emit(current_session())
	return true


func sign_in_email(raw_email: String, password: String) -> bool:
	cancel_google_flow()
	var email := validate_email(raw_email)
	if email == "":
		auth_failed.emit("Please enter a valid email address.")
		return false
	if password.is_empty():
		auth_failed.emit("Please enter your password.")
		return false
	var idx := ConfigFile.new()
	if idx.load(ACCOUNTS_INDEX_PATH) != OK:
		auth_failed.emit("No account found for that email. Switch to Create Account.")
		return false
	var email_hash := _sha256_hex(email).substr(0, 16)
	var sec := "email:%s" % email_hash
	if not idx.has_section(sec):
		auth_failed.emit("Incorrect email or password.")
		return false
	var salt := str(idx.get_value(sec, "salt", ""))
	var expected := str(idx.get_value(sec, "pw_hash", ""))
	if salt == "" or expected == "" or _hash_password(salt, password) != expected:
		auth_failed.emit("Incorrect email or password.")
		return false
	var uid := str(idx.get_value(sec, "uid", "e_" + email_hash))
	var display_name := str(idx.get_value(sec, "display_name", email.split("@")[0]))
	var created_at := int(idx.get_value(sec, "created_at", 0))
	var session := {
		"uid": uid,
		"provider": "email",
		"email": email,
		"display_name": display_name,
		"created_at": created_at,
		"last_login_at": int(Time.get_unix_time_from_system()),
	}
	_save_session(session)
	auth_succeeded.emit(current_session())
	return true


func start_google_sign_in() -> bool:
	cancel_google_flow()
	var client_id := google_client_id()
	if client_id == "":
		auth_failed.emit("Google Sign-In is not configured in this build yet (missing GOOGLE_CLIENT_ID). Use Email & Password or Guest.")
		return false
	if OS.has_feature("android") or OS.has_feature("ios"):
		return _start_google_device_flow(client_id)
	return _start_google_loopback_flow(client_id)


func cancel_google_flow() -> void:
	_flow_active = false
	_http_stage = ""
	_oauth_state = ""
	_oauth_verifier = ""
	_oauth_redirect_uri = ""
	_device_code = ""
	if _tcp_server != null:
		if _tcp_server.is_listening():
			_tcp_server.stop()
		_tcp_server = null
	if _http != null and is_instance_valid(_http):
		_http.cancel_request()


func _start_google_loopback_flow(client_id: String) -> bool:
	_tcp_server = TCPServer.new()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var bound_port := 0
	for _attempt in range(16):
		var candidate := rng.randi_range(49152, 65500)
		if _tcp_server.listen(candidate, "127.0.0.1") == OK:
			bound_port = candidate
			break
	if bound_port == 0:
		_tcp_server = null
		return _start_google_device_flow(client_id)
	_tcp_port = bound_port
	_oauth_redirect_uri = "http://127.0.0.1:%d/callback" % _tcp_port
	_oauth_state = _random_urlsafe(24)
	_oauth_verifier = _random_urlsafe(48)
	var challenge := _base64url(_sha256_bytes(_oauth_verifier.to_utf8_buffer()))
	var url := "%s?client_id=%s&redirect_uri=%s&response_type=code&scope=%s&code_challenge=%s&code_challenge_method=S256&state=%s&prompt=select_account" % [
		GOOGLE_AUTH_URL,
		client_id.uri_encode(),
		_oauth_redirect_uri.uri_encode(),
		"openid email profile".uri_encode(),
		challenge.uri_encode(),
		_oauth_state.uri_encode(),
	]
	_flow_active = true
	_http_stage = "loopback_wait"
	_oauth_deadline_ms = Time.get_ticks_msec() + 180000
	var open_err := OS.shell_open(url)
	if open_err != OK:
		cancel_google_flow()
		auth_failed.emit("Could not open your browser for Google Sign-In.")
		return false
	auth_status.emit("Finish signing in with Google in your browser...")
	return true


func _handle_oauth_callback(peer: StreamPeerTCP) -> void:
	var wait_until := Time.get_ticks_msec() + 1200
	while peer.get_available_bytes() == 0 and Time.get_ticks_msec() < wait_until:
		peer.poll()
		OS.delay_msec(10)
	var avail := peer.get_available_bytes()
	var req := peer.get_utf8_string(avail) if avail > 0 else ""
	var first_line := req.split("\r\n")[0] if not req.is_empty() else ""
	var target := ""
	var parts := first_line.split(" ")
	if parts.size() >= 2:
		target = parts[1]
	var params := _parse_query_params(target)
	var err_msg := str(params.get("error", ""))
	var code := str(params.get("code", ""))
	var state := str(params.get("state", ""))
	var ok_html := "<html><body style='font-family:sans-serif;background:#0d0e1a;color:#eef2ff;padding:40px;text-align:center'><h2>LastStar Sign-In Complete</h2><p>You can close this browser tab and return to the game.</p></body></html>"
	var err_html := "<html><body style='font-family:sans-serif;background:#1a0d12;color:#ffe4e6;padding:40px;text-align:center'><h2>Google Sign-In Cancelled</h2><p>Please return to LastStar and try again.</p></body></html>"
	var body := ok_html if (err_msg == "" and code != "" and state == _oauth_state) else err_html
	var resp := "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nConnection: close\r\nContent-Length: %d\r\n\r\n%s" % [body.to_utf8_buffer().size(), body]
	peer.put_data(resp.to_utf8_buffer())
	peer.disconnect_from_host()
	if _tcp_server != null:
		_tcp_server.stop()
		_tcp_server = null
	if err_msg != "":
		cancel_google_flow()
		auth_failed.emit("Google Sign-In cancelled (%s)." % err_msg)
		return
	if code == "" or state != _oauth_state:
		cancel_google_flow()
		auth_failed.emit("Invalid Google Sign-In response. Please try again.")
		return
	_exchange_google_code(code)


func _exchange_google_code(code: String) -> void:
	_http_stage = "token_exchange"
	var pairs := PackedStringArray([
		"code=%s" % code.uri_encode(),
		"client_id=%s" % google_client_id().uri_encode(),
		"redirect_uri=%s" % _oauth_redirect_uri.uri_encode(),
		"grant_type=authorization_code",
		"code_verifier=%s" % _oauth_verifier.uri_encode(),
	])
	var sec := google_client_secret()
	if sec != "":
		pairs.append("client_secret=%s" % sec.uri_encode())
	var headers := PackedStringArray(["Content-Type: application/x-www-form-urlencoded"])
	auth_status.emit("Verifying your Google account...")
	var err := _http.request(GOOGLE_TOKEN_URL, headers, HTTPClient.METHOD_POST, "&".join(pairs))
	if err != OK:
		cancel_google_flow()
		auth_failed.emit("Failed to contact Google authentication servers.")


func _start_google_device_flow(client_id: String) -> bool:
	_flow_active = true
	_http_stage = "device_start"
	var body := "client_id=%s&scope=%s" % [client_id.uri_encode(), "openid email profile".uri_encode()]
	var headers := PackedStringArray(["Content-Type: application/x-www-form-urlencoded"])
	auth_status.emit("Requesting Google sign-in code...")
	var err := _http.request(GOOGLE_DEVICE_URL, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		cancel_google_flow()
		auth_failed.emit("Could not start Google Sign-In. Check your internet connection.")
		return false
	return true


func _poll_google_device_token() -> void:
	if _device_code == "":
		return
	_http_stage = "device_poll"
	var pairs := PackedStringArray([
		"client_id=%s" % google_client_id().uri_encode(),
		"device_code=%s" % _device_code.uri_encode(),
		"grant_type=%s" % "urn:ietf:params:oauth:grant-type:device_code".uri_encode(),
	])
	var sec := google_client_secret()
	if sec != "":
		pairs.append("client_secret=%s" % sec.uri_encode())
	var headers := PackedStringArray(["Content-Type: application/x-www-form-urlencoded"])
	var err := _http.request(GOOGLE_TOKEN_URL, headers, HTTPClient.METHOD_POST, "&".join(pairs))
	if err != OK:
		_http_stage = "device_waiting"


func _fetch_google_userinfo(access_token: String) -> void:
	_http_stage = "userinfo"
	var headers := PackedStringArray(["Authorization: Bearer %s" % access_token])
	var err := _http.request(GOOGLE_USERINFO_URL, headers, HTTPClient.METHOD_GET)
	if err != OK:
		cancel_google_flow()
		auth_failed.emit("Failed to load Google profile info.")


func _on_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not _flow_active:
		return
	var text := body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	var data: Dictionary = parsed as Dictionary if parsed is Dictionary else {}
	match _http_stage:
		"device_start":
			if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
				cancel_google_flow()
				var err_desc := str(data.get("error_description", data.get("error", "Unable to start Google sign-in")))
				auth_failed.emit("Google Sign-In unavailable: %s" % err_desc)
				return
			_device_code = str(data.get("device_code", ""))
			var user_code := str(data.get("user_code", ""))
			var verify_url := str(data.get("verification_url", "https://www.google.com/device"))
			_device_interval = maxf(3.0, float(data.get("interval", 5.0)))
			_device_poll_timer = _device_interval
			_device_deadline_ms = Time.get_ticks_msec() + int(float(data.get("expires_in", 600.0)) * 1000.0)
			_http_stage = "device_waiting"
			DisplayServer.clipboard_set(user_code)
			google_device_code_ready.emit(user_code, verify_url)
		"device_poll":
			if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300 and data.has("access_token"):
				_fetch_google_userinfo(str(data.get("access_token", "")))
				return
			var err_code := str(data.get("error", ""))
			if err_code == "authorization_pending":
				_http_stage = "device_waiting"
			elif err_code == "slow_down":
				_device_interval += 2.0
				_http_stage = "device_waiting"
			else:
				cancel_google_flow()
				auth_failed.emit("Google Sign-In stopped (%s)." % str(data.get("error_description", err_code if err_code != "" else "network error")))
		"token_exchange":
			if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300 or not data.has("access_token"):
				cancel_google_flow()
				var detail := str(data.get("error_description", data.get("error", "token exchange failed")))
				auth_failed.emit("Google Sign-In failed: %s" % detail)
				return
			_fetch_google_userinfo(str(data.get("access_token", "")))
		"userinfo":
			if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
				cancel_google_flow()
				auth_failed.emit("Could not read your Google profile.")
				return
			var sub := str(data.get("sub", "")).strip_edges()
			if sub == "":
				cancel_google_flow()
				auth_failed.emit("Google profile did not include an account ID.")
				return
			var email := str(data.get("email", "")).strip_edges().to_lower()
			var display_name := str(data.get("name", "")).strip_edges()
			if display_name == "":
				display_name = email.split("@")[0] if email.contains("@") else "Google Traveller"
			_complete_google_login(sub, email, display_name)


func _complete_google_login(sub: String, email: String, display_name: String) -> void:
	var uid := "g_%s" % _sha256_hex(sub).substr(0, 16)
	var idx := ConfigFile.new()
	idx.load(ACCOUNTS_INDEX_PATH)
	var sec := "google:%s" % uid
	var now := int(Time.get_unix_time_from_system())
	var created_at := int(idx.get_value(sec, "created_at", now))
	idx.set_value(sec, "uid", uid)
	idx.set_value(sec, "email", email)
	idx.set_value(sec, "display_name", display_name)
	idx.set_value(sec, "created_at", created_at)
	idx.set_value(sec, "last_login_at", now)
	idx.save(ACCOUNTS_INDEX_PATH)
	var prev_guest := current_uid() if is_guest() else ""
	cancel_google_flow()
	var session := {
		"uid": uid,
		"provider": "google",
		"email": email,
		"display_name": display_name,
		"created_at": created_at,
		"last_login_at": now,
	}
	_save_session(session, prev_guest)
	auth_succeeded.emit(current_session())


func _parse_query_params(target: String) -> Dictionary:
	var out: Dictionary = {}
	var qmark := target.find("?")
	if qmark < 0:
		return out
	var query := target.substr(qmark + 1)
	for pair in query.split("&"):
		var eq := pair.find("=")
		if eq > 0:
			var k := pair.substr(0, eq).uri_decode()
			var v := pair.substr(eq + 1).uri_decode()
			out[k] = v
	return out


func _random_hex(byte_count: int) -> String:
	var bytes := _crypto.generate_random_bytes(byte_count)
	return bytes.hex_encode()


func _random_urlsafe(byte_count: int) -> String:
	return _base64url(_crypto.generate_random_bytes(byte_count))


func _base64url(bytes: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").rstrip("=")


func _sha256_bytes(bytes: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish()


func _sha256_hex(text: String) -> String:
	return _sha256_bytes(text.to_utf8_buffer()).hex_encode()


func _hash_password(salt: String, password: String) -> String:
	var digest := ("%s:%s" % [salt, password]).to_utf8_buffer()
	var ctx := HashingContext.new()
	for _i in range(PASSWORD_HASH_ROUNDS):
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(digest)
		digest = ctx.finish()
	return digest.hex_encode()
