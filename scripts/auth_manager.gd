extends Node
## Account & first-launch authentication manager (`AuthManager`).
##
## Supports:
##   1. External OAuth 2.0 / OIDC sign-in & sign-up across:
##      Google, Discord, and GitHub.
##      - Desktop: Loopback OAuth 2.0 (`127.0.0.1` GET query, including fixed
##        callback ports such as Discord `http://127.0.0.1:49200/callback`) or
##        configured per-provider redirect URI.
##      - Mobile (Android/iOS): OAuth 2.0 Device Authorization Flow for Google
##        and GitHub (with desktop loopback fallback when configured).
##   2. Local Email + Password accounts with per-user salted iterated SHA-256.
##   3. Guest mode (with optional one-tap upgrade preserving Guest save data).
##
## Every account stores its progression in an isolated `user://saves/<uid>/collection.cfg`
## file so multiple accounts on the same device never overwrite each other.

signal auth_succeeded(session: Dictionary)
signal auth_failed(message: String)
signal auth_status(message: String)
signal signed_out()
signal device_code_ready(provider: String, user_code: String, verification_url: String)
signal google_device_code_ready(user_code: String, verification_url: String)
signal mobile_oauth_ready(provider: String, auth_url: String, redirect_uri: String)

const AUTH_SECRET_PATH := "res://scripts/auth_secret.gd"
const ACCOUNTS_INDEX_PATH := "user://accounts_index.cfg"
const SESSION_PATH := "user://auth_session.cfg"
const OAUTH_LOCAL_CFG_PATH := "user://oauth_providers.cfg"
const GOOGLE_LOCAL_CFG_PATH := "user://google_oauth.cfg"
const SAVES_ROOT := "user://saves"
const LEGACY_COLLECTION_PATH := "user://collection.cfg"
const LEGACY_MIGRATED_MARKER := "user://saves/.legacy_migrated"
const PASSWORD_HASH_ROUNDS := 4000
const DISCORD_DEFAULT_PORT := 49200
const DEFAULT_DISCORD_APP_ID := "1577141268096491691"
const GITHUB_USER_AGENT := "LastStar-Game"

const PROVIDERS: PackedStringArray = ["google", "discord", "github"]

const PROVIDER_META := {
	"google": {
		"label": "Google",
		"prefix": "g",
		"auth_url": "https://accounts.google.com/o/oauth2/v2/auth",
		"token_url": "https://oauth2.googleapis.com/token",
		"device_url": "https://oauth2.googleapis.com/device/code",
		"userinfo_url": "https://www.googleapis.com/oauth2/v3/userinfo",
		"scope": "openid email profile",
		"pkce": true,
		"extra_auth": "prompt=select_account",
		"default_verify_url": "https://www.google.com/device",
	},
	"discord": {
		"label": "Discord",
		"prefix": "dc",
		"auth_url": "https://discord.com/oauth2/authorize",
		"token_url": "https://discord.com/api/oauth2/token",
		"device_url": "",
		"userinfo_url": "https://discord.com/api/users/@me",
		"scope": "identify email",
		"pkce": true,
		"extra_auth": "prompt=consent",
		"default_verify_url": "",
	},
	"github": {
		"label": "GitHub",
		"prefix": "gh",
		"auth_url": "https://github.com/login/oauth/authorize",
		"token_url": "https://github.com/login/oauth/access_token",
		"device_url": "https://github.com/login/device/code",
		"userinfo_url": "https://api.github.com/user",
		"scope": "read:user user:email",
		"pkce": false,
		"extra_auth": "",
		"default_verify_url": "https://github.com/login/device",
	},
}

const GITHUB_EMAILS_URL := "https://api.github.com/user/emails"

var _session: Dictionary = {}
var _http: HTTPRequest
var _http_stage := ""
var _active_provider := ""
var _tcp_server: TCPServer
var _tcp_port := 0
var _oauth_state := ""
var _oauth_verifier := ""
var _oauth_redirect_uri := ""
var _oauth_deadline_ms := 0
var _oauth_id_claims: Dictionary = {}
var _pending_token := ""
var _pending_profile: Dictionary = {}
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
	cancel_oauth_flow()


func _process(delta: float) -> void:
	if not _flow_active:
		return
	var now_ms := Time.get_ticks_msec()
	var label := display_label_for(_active_provider)
	if _tcp_server != null and _tcp_server.is_listening():
		if _oauth_deadline_ms > 0 and now_ms > _oauth_deadline_ms:
			cancel_oauth_flow()
			auth_failed.emit("%s sign-in timed out. Please try again." % label)
			return
		if _tcp_server.is_connection_available():
			var peer := _tcp_server.take_connection()
			if peer != null:
				_handle_oauth_callback(peer)
	elif _http_stage == "device_waiting":
		if _device_deadline_ms > 0 and now_ms > _device_deadline_ms:
			cancel_oauth_flow()
			auth_failed.emit("%s verification code expired. Please try again." % label)
			return
		_device_poll_timer -= delta
		if _device_poll_timer <= 0.0:
			_device_poll_timer = _device_interval
			_poll_device_token()
	elif _tcp_server == null and _http_stage == "loopback_wait":
		if _oauth_deadline_ms > 0 and now_ms > _oauth_deadline_ms:
			cancel_oauth_flow()
			auth_failed.emit("%s sign-in timed out. Please try again." % label)
			return
		_poll_android_deep_link()


var _last_handled_intent := ""


func _poll_android_deep_link() -> void:
	if not OS.has_feature("android"):
		return
	if not Engine.has_singleton("AndroidRuntime"):
		return
	var runtime: Variant = Engine.get_singleton("AndroidRuntime")
	if runtime == null or not runtime.has_method("getActivity"):
		return
	var activity: Variant = runtime.call("getActivity")
	if activity == null or not activity.has_method("getIntent"):
		return
	var intent: Variant = activity.call("getIntent")
	if intent != null and intent.has_method("getDataString"):
		var data_str := str(intent.call("getDataString")).strip_edges()
		if data_str != "" and data_str != _last_handled_intent:
			_last_handled_intent = data_str
			handle_deep_link(data_str)


func handle_deep_link(url: String) -> bool:
	var trimmed := url.strip_edges()
	if trimmed == "":
		return false
	var qpos := trimmed.find("?")
	if qpos < 0:
		return false
	var query := trimmed.substr(qpos + 1)
	var pairs := query.split("&")
	var code := ""
	for p in pairs:
		var kv := p.split("=")
		if kv.size() == 2:
			var k := kv[0].uri_decode()
			var v := kv[1].uri_decode()
			if k == "code":
				code = v
	if code != "":
		var prov := _active_provider if _active_provider != "" else "discord"
		_exchange_oauth_code(prov, code)
		return true
	return false


func submit_oauth_code(code_or_url: String) -> bool:
	var trimmed := code_or_url.strip_edges()
	if trimmed == "":
		return false
	if trimmed.contains("?") or trimmed.contains("&") or trimmed.begins_with("http") or trimmed.begins_with("discord-"):
		if handle_deep_link(trimmed):
			return true
	var prov := _active_provider if _active_provider != "" else "discord"
	_exchange_oauth_code(prov, trimmed)
	return true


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


static func display_label_for(provider: String) -> String:
	if PROVIDER_META.has(provider):
		var meta: Dictionary = PROVIDER_META[provider]
		return str(meta.get("label", provider.capitalize()))
	match provider:
		"email":
			return "Email"
		"guest":
			return "Guest"
	return "Signed out"


func provider_label() -> String:
	return display_label_for(current_provider())


func collection_file_path() -> String:
	var uid := current_uid()
	if uid == "":
		return LEGACY_COLLECTION_PATH
	var dir_path := "%s/%s" % [SAVES_ROOT, uid]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	return "%s/collection.cfg" % dir_path


static func _provider_cfg_value(provider: String, field: String) -> String:
	var upper := provider.to_upper()
	var env_names := PackedStringArray([
		"LASTSTAR_%s_%s" % [upper, field.to_upper()],
		"%s_%s" % [upper, field.to_upper()],
	])
	if provider == "github":
		env_names.append("LASTSTAR_GH_OAUTH_%s" % field.to_upper())
		env_names.append("GH_OAUTH_%s" % field.to_upper())
	for ename in env_names:
		var env_val := OS.get_environment(ename).strip_edges()
		if env_val != "":
			return env_val
	if FileAccess.file_exists(OAUTH_LOCAL_CFG_PATH):
		var cfg := ConfigFile.new()
		if cfg.load(OAUTH_LOCAL_CFG_PATH) == OK:
			var local_val := str(cfg.get_value(provider, field, "")).strip_edges()
			if local_val != "":
				return local_val
	if provider == "google" and FileAccess.file_exists(GOOGLE_LOCAL_CFG_PATH):
		var gcfg := ConfigFile.new()
		if gcfg.load(GOOGLE_LOCAL_CFG_PATH) == OK:
			var gval := str(gcfg.get_value("google", field, "")).strip_edges()
			if gval != "":
				return gval
	if ResourceLoader.exists(AUTH_SECRET_PATH):
		var res: Resource = load(AUTH_SECRET_PATH)
		if res != null:
			if res.has_method("provider_config"):
				var pdata: Variant = res.call("provider_config", provider)
				if pdata is Dictionary:
					var pdict: Dictionary = pdata as Dictionary
					var sval := str(pdict.get(field, "")).strip_edges()
					if sval != "":
						return sval
			if provider == "google" and res.has_method(field):
				var gsec := str(res.call(field)).strip_edges()
				if gsec != "":
					return gsec
	if provider == "discord":
		if field == "client_id":
			return DEFAULT_DISCORD_APP_ID
		if field == "redirect_uri" and (OS.has_feature("android") or OS.has_feature("ios")):
			return "discord-%s:/authorize/callback" % DEFAULT_DISCORD_APP_ID
	return ""


static func get_discord_mobile_redirect_uri(app_id: String = "") -> String:
	var aid := app_id if app_id != "" else provider_client_id("discord")
	if aid == "":
		aid = DEFAULT_DISCORD_APP_ID
	return "discord-%s:/authorize/callback" % aid


static func provider_client_id(provider: String) -> String:
	return _provider_cfg_value(provider, "client_id")


static func provider_client_secret(provider: String) -> String:
	return _provider_cfg_value(provider, "client_secret")


static func provider_redirect_uri(provider: String) -> String:
	return _provider_cfg_value(provider, "redirect_uri")


static func has_provider_config(provider: String) -> bool:
	return PROVIDERS.has(provider) and provider_client_id(provider) != ""


static func configured_providers() -> PackedStringArray:
	var out := PackedStringArray()
	for p in PROVIDERS:
		if has_provider_config(p):
			out.append(p)
	return out


static func google_client_id() -> String:
	return provider_client_id("google")


static func google_client_secret() -> String:
	return provider_client_secret("google")


static func has_google_oauth_config() -> bool:
	return has_provider_config("google")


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
	cancel_oauth_flow()
	_session.clear()
	if FileAccess.file_exists(SESSION_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_PATH))
	signed_out.emit()


func sign_in_guest() -> Dictionary:
	cancel_oauth_flow()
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
	cancel_oauth_flow()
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
	cancel_oauth_flow()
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
	return start_provider_sign_in("google")


func start_provider_sign_in(provider: String) -> bool:
	cancel_oauth_flow()
	if not PROVIDERS.has(provider):
		auth_failed.emit("Unsupported login provider: %s" % provider)
		return false
	var label := display_label_for(provider)
	var client_id := provider_client_id(provider)
	if client_id == "":
		var key_hint := "GH_OAUTH_CLIENT_ID" if provider == "github" else ("%s_CLIENT_ID" % provider.to_upper())
		auth_failed.emit("%s Sign-In is not configured in this build yet (missing %s). Use another provider, Email & Password, or Guest." % [label, key_hint])
		return false
	_active_provider = provider
	var meta: Dictionary = PROVIDER_META[provider]
	var device_url := str(meta.get("device_url", ""))
	if (OS.has_feature("android") or OS.has_feature("ios")) and device_url != "":
		return _start_device_flow(provider, client_id)
	if provider == "github" and device_url != "" and provider_client_secret(provider) == "" and provider_redirect_uri(provider) == "":
		return _start_device_flow(provider, client_id)
	return _start_loopback_flow(provider, client_id)


func cancel_google_flow() -> void:
	cancel_oauth_flow()


func cancel_oauth_flow() -> void:
	_flow_active = false
	_http_stage = ""
	_active_provider = ""
	_oauth_state = ""
	_oauth_verifier = ""
	_oauth_redirect_uri = ""
	_oauth_id_claims.clear()
	_pending_token = ""
	_pending_profile.clear()
	_device_code = ""
	if _tcp_server != null:
		if _tcp_server.is_listening():
			_tcp_server.stop()
		_tcp_server = null
	if _http != null and is_instance_valid(_http):
		_http.cancel_request()


static func parse_loopback_port(uri: String) -> int:
	var low := uri.strip_edges().to_lower()
	var prefix := ""
	if low.begins_with("http://127.0.0.1:"):
		prefix = "http://127.0.0.1:"
	elif low.begins_with("http://localhost:"):
		prefix = "http://localhost:"
	else:
		return 0
	var rest := low.substr(prefix.length())
	var slash := rest.find("/")
	var port_str := rest.substr(0, slash) if slash >= 0 else rest
	var p := int(port_str)
	if p >= 1024 and p <= 65535 and str(p) == port_str:
		return p
	return 0


func _start_loopback_flow(provider: String, client_id: String) -> bool:
	var meta: Dictionary = PROVIDER_META[provider]
	var label := str(meta.get("label", provider.capitalize()))
	var custom_redirect := provider_redirect_uri(provider)
	if custom_redirect == "" and provider == "discord":
		if OS.has_feature("android") or OS.has_feature("ios"):
			custom_redirect = get_discord_mobile_redirect_uri(client_id)
		else:
			custom_redirect = "http://127.0.0.1:%d/callback" % DISCORD_DEFAULT_PORT
	var loopback_port := parse_loopback_port(custom_redirect) if custom_redirect != "" else 0
	if custom_redirect == "" or loopback_port > 0:
		_tcp_server = TCPServer.new()
		var bound_port := 0
		if loopback_port > 0:
			if _tcp_server.listen(loopback_port, "127.0.0.1") == OK:
				bound_port = loopback_port
		else:
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			for _attempt in range(16):
				var candidate := rng.randi_range(49152, 65500)
				if _tcp_server.listen(candidate, "127.0.0.1") == OK:
					bound_port = candidate
					break
		if bound_port == 0:
			_tcp_server = null
			if str(meta.get("device_url", "")) != "":
				return _start_device_flow(provider, client_id)
			var port_note := " (port %d)" % loopback_port if loopback_port > 0 else ""
			auth_failed.emit("Could not bind a local callback port%s for %s Sign-In." % [port_note, label])
			return false
		_tcp_port = bound_port
		_oauth_redirect_uri = custom_redirect if custom_redirect != "" else ("http://127.0.0.1:%d/callback" % _tcp_port)
	else:
		_oauth_redirect_uri = custom_redirect
	_oauth_state = _random_urlsafe(24)
	_oauth_verifier = _random_urlsafe(48)
	var parts := PackedStringArray([
		"client_id=%s" % client_id.uri_encode(),
		"redirect_uri=%s" % _oauth_redirect_uri.uri_encode(),
		"response_type=code",
		"scope=%s" % str(meta.get("scope", "")).uri_encode(),
		"state=%s" % _oauth_state.uri_encode(),
	])
	if bool(meta.get("pkce", true)):
		var challenge := _base64url(_sha256_bytes(_oauth_verifier.to_utf8_buffer()))
		parts.append("code_challenge=%s" % challenge.uri_encode())
		parts.append("code_challenge_method=S256")
	var extra_auth := str(meta.get("extra_auth", ""))
	if extra_auth != "":
		parts.append(extra_auth)
	var url := "%s?%s" % [str(meta["auth_url"]), "&".join(parts)]
	_flow_active = true
	_http_stage = "loopback_wait"
	_oauth_deadline_ms = Time.get_ticks_msec() + 180000
	var open_err := OS.shell_open(url)
	if open_err != OK:
		cancel_oauth_flow()
		auth_failed.emit("Could not open your browser for %s Sign-In." % label)
		return false
	if loopback_port == 0:
		mobile_oauth_ready.emit(provider, url, _oauth_redirect_uri)
		auth_status.emit("Authorizing with %s on mobile..." % label)
	else:
		auth_status.emit("Finish signing in with %s in your browser..." % label)
	return true


func _read_http_request(peer: StreamPeerTCP) -> String:
	var wait_until := Time.get_ticks_msec() + 1500
	var buf := ""
	var expected_len := -1
	var header_end := -1
	while Time.get_ticks_msec() < wait_until:
		peer.poll()
		var avail := peer.get_available_bytes()
		if avail > 0:
			buf += peer.get_utf8_string(avail)
			if header_end < 0:
				header_end = buf.find("\r\n\r\n")
				if header_end >= 0:
					expected_len = 0
					for line in buf.substr(0, header_end).split("\r\n"):
						var lower := line.to_lower()
						if lower.begins_with("content-length:"):
							expected_len = int(lower.substr(15).strip_edges())
			if header_end >= 0:
				var body_so_far := buf.length() - (header_end + 4)
				if body_so_far >= expected_len:
					break
		else:
			OS.delay_msec(10)
	return buf


static func parse_oauth_callback_request(req: String) -> Dictionary:
	var out: Dictionary = {"params": {}, "method": "GET"}
	if req.is_empty():
		return out
	var header_end := req.find("\r\n\r\n")
	var head := req.substr(0, header_end) if header_end >= 0 else req
	var body := req.substr(header_end + 4) if header_end >= 0 else ""
	var first_line := head.split("\r\n")[0]
	var parts := first_line.split(" ")
	var method := parts[0].to_upper() if parts.size() >= 1 else "GET"
	var target := parts[1] if parts.size() >= 2 else ""
	out["method"] = method
	var params: Dictionary = _parse_query_params(target)
	if method == "POST" and not body.is_empty():
		var body_params := _parse_form_urlencoded(body)
		for k in body_params.keys():
			params[k] = body_params[k]
	out["params"] = params
	return out


func _handle_oauth_callback(peer: StreamPeerTCP) -> void:
	var provider := _active_provider
	var label := display_label_for(provider)
	var req := _read_http_request(peer)
	var parsed_req := parse_oauth_callback_request(req)
	var params: Dictionary = parsed_req["params"]
	var err_msg := _str_field(params, "error")
	var code := _str_field(params, "code")
	var state := _str_field(params, "state")
	var ok_html := "<html><body style='font-family:sans-serif;background:#0d0e1a;color:#eef2ff;padding:40px;text-align:center'><h2>LastStar Sign-In Complete</h2><p>You can close this browser tab and return to the game.</p></body></html>"
	var err_html := "<html><body style='font-family:sans-serif;background:#1a0d12;color:#ffe4e6;padding:40px;text-align:center'><h2>%s Sign-In Cancelled</h2><p>Please return to LastStar and try again.</p></body></html>" % label
	var body := ok_html if (err_msg == "" and code != "" and state == _oauth_state) else err_html
	var resp := "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nConnection: close\r\nContent-Length: %d\r\n\r\n%s" % [body.to_utf8_buffer().size(), body]
	peer.put_data(resp.to_utf8_buffer())
	peer.disconnect_from_host()
	if _tcp_server != null:
		_tcp_server.stop()
		_tcp_server = null
	if err_msg != "":
		cancel_oauth_flow()
		auth_failed.emit("%s Sign-In cancelled (%s)." % [label, err_msg])
		return
	if code == "" or state != _oauth_state:
		cancel_oauth_flow()
		auth_failed.emit("Invalid %s Sign-In response. Please try again." % label)
		return
	_exchange_oauth_code(provider, code)


func _exchange_oauth_code(provider: String, code: String) -> void:
	var meta: Dictionary = PROVIDER_META[provider]
	var label := str(meta.get("label", provider.capitalize()))
	_http_stage = "token_exchange"
	var pairs := PackedStringArray([
		"code=%s" % code.uri_encode(),
		"client_id=%s" % provider_client_id(provider).uri_encode(),
		"redirect_uri=%s" % _oauth_redirect_uri.uri_encode(),
		"grant_type=authorization_code",
	])
	if bool(meta.get("pkce", true)):
		pairs.append("code_verifier=%s" % _oauth_verifier.uri_encode())
	var sec := provider_client_secret(provider)
	if sec != "":
		pairs.append("client_secret=%s" % sec.uri_encode())
	var headers := _provider_headers(provider, true)
	auth_status.emit("Verifying your %s account..." % label)
	var err := _http.request(str(meta["token_url"]), headers, HTTPClient.METHOD_POST, "&".join(pairs))
	if err != OK:
		cancel_oauth_flow()
		auth_failed.emit("Failed to contact %s authentication servers." % label)


func _provider_headers(provider: String, form_post: bool, bearer: String = "") -> PackedStringArray:
	var headers := PackedStringArray(["Accept: application/json"])
	if form_post:
		headers.append("Content-Type: application/x-www-form-urlencoded")
	if bearer != "":
		headers.append("Authorization: Bearer %s" % bearer)
	if provider == "github":
		headers.append("User-Agent: %s" % GITHUB_USER_AGENT)
	return headers


func _start_device_flow(provider: String, client_id: String) -> bool:
	var meta: Dictionary = PROVIDER_META[provider]
	var label := str(meta.get("label", provider.capitalize()))
	var device_url := str(meta.get("device_url", ""))
	if device_url == "":
		auth_failed.emit("%s mobile flow requires redirect configuration." % label)
		return false
	_flow_active = true
	_http_stage = "device_start"
	var body := "client_id=%s&scope=%s" % [client_id.uri_encode(), str(meta.get("scope", "")).uri_encode()]
	var headers := _provider_headers(provider, true)
	auth_status.emit("Requesting %s sign-in code..." % label)
	var err := _http.request(device_url, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		cancel_oauth_flow()
		auth_failed.emit("Could not start %s Sign-In. Check your internet connection." % label)
		return false
	return true


func _poll_device_token() -> void:
	if _device_code == "" or _active_provider == "":
		return
	var meta: Dictionary = PROVIDER_META[_active_provider]
	_http_stage = "device_poll"
	var pairs := PackedStringArray([
		"client_id=%s" % provider_client_id(_active_provider).uri_encode(),
		"device_code=%s" % _device_code.uri_encode(),
		"grant_type=%s" % "urn:ietf:params:oauth:grant-type:device_code".uri_encode(),
	])
	var sec := provider_client_secret(_active_provider)
	if sec != "" and _active_provider != "github":
		pairs.append("client_secret=%s" % sec.uri_encode())
	var headers := _provider_headers(_active_provider, true)
	var err := _http.request(str(meta["token_url"]), headers, HTTPClient.METHOD_POST, "&".join(pairs))
	if err != OK:
		_http_stage = "device_waiting"


func _begin_profile_resolution(provider: String, token_data: Dictionary) -> void:
	var id_tok := _str_field(token_data, "id_token")
	if id_tok != "":
		var claims := decode_jwt_claims(id_tok)
		for k in claims.keys():
			_oauth_id_claims[k] = claims[k]
	var access_token := _str_field(token_data, "access_token")
	_pending_token = access_token
	var meta: Dictionary = PROVIDER_META[provider]
	var userinfo_url := str(meta.get("userinfo_url", ""))
	if userinfo_url == "" and not _oauth_id_claims.is_empty():
		var fallback := parse_provider_profile(provider, _oauth_id_claims)
		if not fallback.is_empty():
			_complete_provider_login(provider, str(fallback["sub"]), str(fallback["email"]), str(fallback["display_name"]))
			return
	_http_stage = "userinfo"
	var headers := _provider_headers(provider, false, access_token)
	var err := _http.request(userinfo_url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		cancel_oauth_flow()
		auth_failed.emit("Failed to load %s profile info." % display_label_for(provider))


func _request_github_emails(access_token: String) -> void:
	_http_stage = "github_emails"
	var headers := _provider_headers("github", false, access_token)
	var err := _http.request(GITHUB_EMAILS_URL, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_complete_provider_login("github", str(_pending_profile["sub"]), "", str(_pending_profile["display_name"]))


func _on_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not _flow_active:
		return
	var provider := _active_provider
	var label := display_label_for(provider)
	var text := body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	var data: Dictionary = parsed as Dictionary if parsed is Dictionary else {}
	if data.is_empty() and text.contains("=") and not text.strip_edges().begins_with("{") and not text.strip_edges().begins_with("["):
		data = _parse_form_urlencoded(text)
	match _http_stage:
		"device_start":
			if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
				cancel_oauth_flow()
				var err_desc := _str_field(data, "error_description")
				if err_desc == "":
					err_desc = _str_field(data, "error")
				if err_desc == "":
					err_desc = "Unable to start %s sign-in" % label
				auth_failed.emit("%s Sign-In unavailable: %s" % [label, err_desc])
				return
			_device_code = _str_field(data, "device_code")
			var user_code := _str_field(data, "user_code")
			var meta: Dictionary = PROVIDER_META[provider]
			var verify_url := _str_field(data, "verification_uri")
			if verify_url == "":
				verify_url = _str_field(data, "verification_url")
			if verify_url == "":
				verify_url = str(meta.get("default_verify_url", ""))
			_device_interval = maxf(3.0, float(data.get("interval", 5.0)))
			_device_poll_timer = _device_interval
			_device_deadline_ms = Time.get_ticks_msec() + int(float(data.get("expires_in", 600.0)) * 1000.0)
			_http_stage = "device_waiting"
			DisplayServer.clipboard_set(user_code)
			device_code_ready.emit(provider, user_code, verify_url)
			if provider == "google":
				google_device_code_ready.emit(user_code, verify_url)
		"device_poll":
			if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300 and (data.has("access_token") or data.has("id_token")):
				_begin_profile_resolution(provider, data)
				return
			var err_code := _str_field(data, "error")
			if err_code == "authorization_pending":
				_http_stage = "device_waiting"
			elif err_code == "slow_down":
				var srv_interval := float(data.get("interval", 0.0))
				_device_interval = maxf(_device_interval + 2.0, srv_interval)
				_http_stage = "device_waiting"
			else:
				var stop_desc := _str_field(data, "error_description")
				if stop_desc == "":
					stop_desc = err_code if err_code != "" else "network error"
				cancel_oauth_flow()
				auth_failed.emit("%s Sign-In stopped (%s)." % [label, stop_desc])
		"token_exchange":
			if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300 or (not data.has("access_token") and not data.has("id_token")):
				var detail := _str_field(data, "error_description")
				if detail == "":
					detail = _str_field(data, "error")
				if detail == "":
					detail = "token exchange failed"
				cancel_oauth_flow()
				auth_failed.emit("%s Sign-In failed: %s" % [label, detail])
				return
			_begin_profile_resolution(provider, data)
		"userinfo":
			if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
				var fallback := parse_provider_profile(provider, _oauth_id_claims)
				if not fallback.is_empty():
					_complete_provider_login(provider, str(fallback["sub"]), str(fallback["email"]), str(fallback["display_name"]))
					return
				cancel_oauth_flow()
				auth_failed.emit("Could not read your %s profile." % label)
				return
			var prof := parse_provider_profile(provider, data)
			if prof.is_empty():
				cancel_oauth_flow()
				auth_failed.emit("%s profile did not include an account ID." % label)
				return
			if provider == "github" and str(prof["email"]) == "" and _pending_token != "":
				_pending_profile = prof
				_request_github_emails(_pending_token)
				return
			_complete_provider_login(provider, str(prof["sub"]), str(prof["email"]), str(prof["display_name"]))
		"github_emails":
			var best_email := pick_github_primary_email(parsed)
			_complete_provider_login("github", str(_pending_profile.get("sub", "")), best_email, str(_pending_profile.get("display_name", "GitHub Traveller")))


static func _str_field(data: Dictionary, key: String) -> String:
	if not data.has(key):
		return ""
	var v: Variant = data[key]
	if v == null:
		return ""
	if v is int or v is float:
		var iv := int(v)
		if is_equal_approx(float(v), float(iv)):
			return str(iv)
	return str(v).strip_edges()


static func parse_provider_profile(provider: String, data: Dictionary, extra_name: String = "") -> Dictionary:
	if data.is_empty():
		return {}
	var sub := _str_field(data, "sub")
	if sub == "":
		sub = _str_field(data, "id")
	if sub == "":
		return {}
	var email := _str_field(data, "email").to_lower()
	if email == "":
		email = _str_field(data, "preferred_username").to_lower()
	var dname := extra_name.strip_edges()
	for field in ["global_name", "name", "username", "login"]:
		if dname != "":
			break
		dname = _str_field(data, field)
	if dname == "":
		if email.contains("@"):
			dname = email.split("@")[0]
		else:
			dname = "%s Traveller" % display_label_for(provider)
	return {"sub": sub, "email": email, "display_name": dname}


static func pick_github_primary_email(parsed_json: Variant) -> String:
	if not (parsed_json is Array):
		return ""
	var arr: Array = parsed_json as Array
	var fallback := ""
	for item in arr:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		var em := _str_field(d, "email").to_lower()
		if em == "":
			continue
		if bool(d.get("primary", false)) and bool(d.get("verified", false)):
			return em
		if fallback == "" and bool(d.get("verified", false)):
			fallback = em
		elif fallback == "":
			fallback = em
	return fallback


static func decode_jwt_claims(jwt_token: String) -> Dictionary:
	var segs := jwt_token.split(".")
	if segs.size() < 2:
		return {}
	var b64 := segs[1].replace("-", "+").replace("_", "/")
	while b64.length() % 4 != 0:
		b64 += "="
	var raw := Marshalls.base64_to_raw(b64)
	if raw.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	return parsed as Dictionary if parsed is Dictionary else {}


static func account_uid_for(provider: String, external_sub: String) -> String:
	var meta: Dictionary = PROVIDER_META.get(provider, {})
	var prefix := str(meta.get("prefix", provider.substr(0, 2)))
	return "%s_%s" % [prefix, _sha256_hex_static(external_sub).substr(0, 16)]


func _complete_provider_login(provider: String, sub: String, email: String, display_name: String) -> void:
	var uid := account_uid_for(provider, sub)
	var idx := ConfigFile.new()
	idx.load(ACCOUNTS_INDEX_PATH)
	var sec := "%s:%s" % [provider, uid]
	var now := int(Time.get_unix_time_from_system())
	var created_at := int(idx.get_value(sec, "created_at", now))
	idx.set_value(sec, "uid", uid)
	idx.set_value(sec, "email", email)
	idx.set_value(sec, "display_name", display_name)
	idx.set_value(sec, "created_at", created_at)
	idx.set_value(sec, "last_login_at", now)
	idx.save(ACCOUNTS_INDEX_PATH)
	var prev_guest := current_uid() if is_guest() else ""
	cancel_oauth_flow()
	var session := {
		"uid": uid,
		"provider": provider,
		"email": email,
		"display_name": display_name,
		"created_at": created_at,
		"last_login_at": now,
	}
	_save_session(session, prev_guest)
	auth_succeeded.emit(current_session())


static func _parse_query_params(target: String) -> Dictionary:
	var qmark := target.find("?")
	if qmark < 0:
		return {}
	return _parse_form_urlencoded(target.substr(qmark + 1))


static func _parse_form_urlencoded(query: String) -> Dictionary:
	var out: Dictionary = {}
	for pair in query.split("&"):
		var eq := pair.find("=")
		if eq > 0:
			var k := pair.substr(0, eq).replace("+", " ").uri_decode()
			var v := pair.substr(eq + 1).replace("+", " ").uri_decode()
			out[k] = v
	return out


func _random_hex(byte_count: int) -> String:
	var bytes := _crypto.generate_random_bytes(byte_count)
	return bytes.hex_encode()


func _random_urlsafe(byte_count: int) -> String:
	return _base64url(_crypto.generate_random_bytes(byte_count))


func _base64url(bytes: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").rstrip("=")


static func _sha256_bytes(bytes: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish()


static func _sha256_hex_static(text: String) -> String:
	return _sha256_bytes(text.to_utf8_buffer()).hex_encode()


func _sha256_hex(text: String) -> String:
	return _sha256_hex_static(text)


func _hash_password(salt: String, password: String) -> String:
	var digest := ("%s:%s" % [salt, password]).to_utf8_buffer()
	var ctx := HashingContext.new()
	for _i in range(PASSWORD_HASH_ROUNDS):
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(digest)
		digest = ctx.finish()
	return digest.hex_encode()
