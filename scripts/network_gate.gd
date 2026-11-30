extends CanvasLayer
## Connectivity gate that checks for active internet/Wi-Fi whenever the game
## is played. When offline, pauses gameplay and shows a retry prompt.

signal network_blocked
signal network_resumed

const UI := preload("res://scripts/ui_style.gd")
const CONNECTIVITY_URLS: PackedStringArray = [
	"https://connectivitycheck.gstatic.com/generate_204",
	"https://captive.apple.com/hotspot-detect.html",
	"https://clients3.google.com/generate_204",
]
const POLL_INTERVAL_SEC := 4.0
const PROBE_TIMEOUT_SEC := 3.5

var _panel: PanelContainer
var _title_label: Label
var _message_label: Label
var _status_label: Label
var _retry_btn: Button
var _http: HTTPRequest
var _timer: Timer

var _checking := false
var _retry_mode := false
var _probe_url_idx := 0
var _check_seq := 0
var _active_seq := 0
## Test override: -1 = real check, 0 = simulate offline, 1 = simulate online.
var _test_override := -1


func _ready() -> void:
	name = "NetworkGate"
	self.layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()
	_setup_http()
	_setup_timer()
	check_network_now.call_deferred(false)


func _build_ui() -> void:
	var dimmer := ColorRect.new()
	dimmer.name = "NetworkDimmer"
	dimmer.color = Color(0.02, 0.02, 0.06, 0.72)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.name = "NetworkCenter"
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "NetworkDialogPanel"
	_panel.custom_minimum_size = Vector2(360, 0)
	_panel.add_theme_stylebox_override("panel", UI.panel(22.0, 0.96))
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.name = "TitleLabel"
	_title_label.text = "No network Found"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_color", UI.ACCENT)
	vbox.add_child(_title_label)

	_message_label = Label.new()
	_message_label.name = "MessageLabel"
	_message_label.text = "Please Enable Internet/wi-fi to continue"
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.add_theme_font_size_override("font_size", 16)
	_message_label.add_theme_color_override("font_color", UI.TEXT)
	vbox.add_child(_message_label)

	_status_label = Label.new()
	_status_label.name = "StatusLabel"
	_status_label.visible = false
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color(0.84, 0.78, 0.90, 0.90))
	vbox.add_child(_status_label)

	_retry_btn = Button.new()
	_retry_btn.name = "RetryButton"
	_retry_btn.text = "Retry"
	_retry_btn.custom_minimum_size = Vector2(148, 42)
	_retry_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UI.button(_retry_btn, true)
	_retry_btn.pressed.connect(_on_retry_pressed)
	vbox.add_child(_retry_btn)


func _setup_http() -> void:
	_http = HTTPRequest.new()
	_http.name = "NetworkCheckHttp"
	_http.process_mode = Node.PROCESS_MODE_ALWAYS
	_http.timeout = PROBE_TIMEOUT_SEC
	if not OS.has_feature("web"):
		_http.use_threads = true
	add_child(_http)
	_http.request_completed.connect(_on_probe_completed)


func _setup_timer() -> void:
	_timer = Timer.new()
	_timer.name = "NetworkPollTimer"
	_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_timer.wait_time = POLL_INTERVAL_SEC
	_timer.autostart = true
	add_child(_timer)
	_timer.timeout.connect(_on_poll_timeout)


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if not visible and not _is_automated_env():
			check_network_now(false)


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


func is_blocking() -> bool:
	return visible


func set_test_network_override(mode: int) -> void:
	_test_override = mode


static func is_valid_network_ip(raw_ip: String) -> bool:
	var ip := raw_ip.strip_edges().to_lower()
	if ip == "":
		return false
	var pct := ip.find("%")
	if pct >= 0:
		ip = ip.left(pct)
	if ip == "0.0.0.0" or ip == "::" or ip == "::1" or ip == "127.0.0.1":
		return false
	if ip.begins_with("127.") or ip.begins_with("169.254.") or ip.begins_with("::ffff:127."):
		return false
	if ip.begins_with("fe80:") or ip == "fe80":
		return false
	return true


static func has_local_network_interface() -> bool:
	var ifaces := IP.get_local_interfaces()
	if not ifaces.is_empty():
		for iface in ifaces:
			var if_name := str(iface.get("name", "")).to_lower()
			if if_name == "lo" or if_name.begins_with("lo:") or if_name.contains("loopback"):
				continue
			var addrs: Variant = iface.get("addresses", [])
			if addrs is Array:
				for addr in addrs:
					if is_valid_network_ip(str(addr)):
						return true
		return false
	for addr in IP.get_local_addresses():
		if is_valid_network_ip(str(addr)):
			return true
	return false


func _on_poll_timeout() -> void:
	if visible or _checking or _is_automated_env():
		return
	check_network_now(false)


func _on_retry_pressed() -> void:
	check_network_now(true)


func check_network_now(from_retry: bool = false) -> void:
	if _test_override == 0:
		_cancel_pending()
		_handle_offline(from_retry)
		return
	if _test_override == 1:
		_cancel_pending()
		_handle_online()
		return
	if _is_automated_env() and not from_retry:
		return
	if not has_local_network_interface():
		_cancel_pending()
		_handle_offline(from_retry)
		return
	if _checking and not from_retry:
		return
	_start_http_probe(from_retry)


func _cancel_pending() -> void:
	_active_seq = -1
	_checking = false
	if _http != null and is_instance_valid(_http):
		_http.cancel_request()


func _start_http_probe(from_retry: bool) -> void:
	if _http == null or not is_instance_valid(_http) or not is_inside_tree():
		return
	_cancel_pending()
	_check_seq += 1
	_active_seq = _check_seq
	_checking = true
	_retry_mode = from_retry
	_probe_url_idx = 0
	if from_retry and _retry_btn != null:
		_retry_btn.disabled = true
		_retry_btn.text = "Checking..."
		if _status_label != null:
			_status_label.text = "Checking Internet/wi-fi..."
			_status_label.visible = true
	_dispatch_probe_url()


func _dispatch_probe_url() -> void:
	if _probe_url_idx < 0 or _probe_url_idx >= CONNECTIVITY_URLS.size():
		_checking = false
		_handle_offline(_retry_mode)
		return
	var url: String = CONNECTIVITY_URLS[_probe_url_idx]
	var headers := PackedStringArray(["User-Agent: LastStar/1.0"])
	var err := _http.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_probe_url_idx += 1
		if _probe_url_idx < CONNECTIVITY_URLS.size():
			_dispatch_probe_url()
		else:
			_checking = false
			_handle_offline(_retry_mode)


func _on_probe_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if _active_seq <= 0 or _active_seq != _check_seq:
		return
	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 400:
		_checking = false
		_handle_online()
		return
	_probe_url_idx += 1
	if _probe_url_idx < CONNECTIVITY_URLS.size() and has_local_network_interface():
		_dispatch_probe_url()
		return
	_checking = false
	_handle_offline(_retry_mode)


func _handle_offline(from_retry: bool) -> void:
	if _retry_btn != null:
		_retry_btn.disabled = false
		_retry_btn.text = "Retry"
	if _status_label != null:
		if from_retry:
			_status_label.text = "Still offline - check your Internet/wi-fi"
			_status_label.visible = true
		else:
			_status_label.text = ""
			_status_label.visible = false
	var was_visible := visible
	visible = true
	if _retry_btn != null and _retry_btn.is_inside_tree():
		_retry_btn.grab_focus()
	if not was_visible:
		network_blocked.emit()


func _handle_online() -> void:
	if _retry_btn != null:
		_retry_btn.disabled = false
		_retry_btn.text = "Retry"
	if _status_label != null:
		_status_label.text = ""
		_status_label.visible = false
	var was_visible := visible
	visible = false
	if was_visible:
		network_resumed.emit()
