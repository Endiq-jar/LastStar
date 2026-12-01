extends CanvasLayer
## First-launch authentication modal (`AuthGate`, layer 115).
## Shows Google Sign-In / Sign-Up first, followed by Discord and GitHub,
## then Email + Password and Guest.

signal auth_completed()

const UI := preload("res://scripts/ui_style.gd")

const SECONDARY_PROVIDERS := [
	{"id": "discord", "node": "DiscordSignInButton", "label": "Continue with Discord"},
	{"id": "github", "node": "GitHubSignInButton", "label": "Continue with GitHub"},
]

var _auth: Node
var _allow_cancel := false
var _signup_mode := false
var _device_verify_url := ""

var _panel: PanelContainer
var _scroll: ScrollContainer
var _google_btn: Button
var _provider_buttons: Dictionary = {}
var _device_box: VBoxContainer
var _device_hint: Label
var _device_code_label: Label
var _device_verify_url := ""
var _mobile_box: VBoxContainer
var _mobile_code_input: LineEdit
var _sign_in_tab: Button
var _sign_up_tab: Button
var _name_input: LineEdit
var _email_input: LineEdit
var _password_input: LineEdit
var _submit_btn: Button
var _guest_btn: Button
var _cancel_btn: Button
var _status_label: Label
var _upgrade_check: CheckBox


func _ready() -> void:
	name = "AuthGate"
	self.layer = 115
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()
	_sync_panel_height()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED and _scroll != null:
		_sync_panel_height()


func setup(auth_manager: Node) -> void:
	if _auth == auth_manager:
		return
	_auth = auth_manager
	if _auth != null:
		_auth.connect("auth_succeeded", _on_auth_succeeded)
		_auth.connect("auth_failed", _on_auth_failed)
		_auth.connect("auth_status", _on_auth_status)
		_auth.connect("device_code_ready", _on_device_code_ready)
		_auth.connect("mobile_oauth_ready", _on_mobile_oauth_ready)


func open_gate(allow_cancel: bool = false) -> void:
	if _is_automated_env():
		return
	_allow_cancel = allow_cancel
	_cancel_btn.visible = allow_cancel
	_device_box.visible = false
	_mobile_box.visible = false
	_device_verify_url = ""
	if _mobile_code_input != null:
		_mobile_code_input.text = ""
	_sync_panel_height()
	var guest_active := _auth != null and bool(_auth.call("is_guest"))
	_upgrade_check.visible = guest_active
	_upgrade_check.button_pressed = guest_active
	_status_label.text = ""
	_status_label.visible = false
	_password_input.text = ""
	_set_signup_mode(false)
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_gate() -> void:
	if _auth != null:
		_auth.call("cancel_oauth_flow")
	_device_box.visible = false
	_mobile_box.visible = false
	if _mobile_code_input != null:
		_mobile_code_input.text = ""
	visible = false


func _sync_panel_height() -> void:
	if _scroll == null or not is_inside_tree():
		return
	var vp := get_viewport()
	if vp == null:
		return
	var view_size := vp.get_visible_rect().size
	var target_w := clampf(view_size.x - 48.0, 310.0, 440.0)
	var target_h := clampf(view_size.y - 56.0, 320.0, 620.0)
	_panel.custom_minimum_size = Vector2(target_w, 0.0)
	_scroll.custom_minimum_size = Vector2(target_w - 32.0, target_h)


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


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		if _allow_cancel:
			close_gate()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var dimmer := ColorRect.new()
	dimmer.name = "AuthDimmer"
	dimmer.color = Color(0.02, 0.02, 0.06, 0.84)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.name = "AuthCenter"
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "AuthPanel"
	_panel.custom_minimum_size = Vector2(440, 0)
	_panel.add_theme_stylebox_override("panel", UI.panel(24.0, 0.96))
	center.add_child(_panel)

	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(408, 540)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(_scroll)

	var vbox := VBoxContainer.new()
	vbox.name = "AuthFormVBox"
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 9)
	_scroll.add_child(vbox)

	var title := Label.new()
	title.text = "Sign in to LastStar"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", UI.ACCENT)
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Each account keeps its own saved journey, party, and collection."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", Color(0.84, 0.86, 0.95, 0.86))
	vbox.add_child(subtitle)

	_google_btn = Button.new()
	_google_btn.name = "GoogleSignInButton"
	_google_btn.text = "Continue with Google"
	_google_btn.custom_minimum_size = Vector2(0, 44)
	UI.button(_google_btn, true)
	_google_btn.pressed.connect(_on_provider_pressed.bind("google"))
	_provider_buttons["google"] = _google_btn
	vbox.add_child(_google_btn)

	var social_grid := GridContainer.new()
	social_grid.name = "SocialProvidersGrid"
	social_grid.columns = 2
	social_grid.add_theme_constant_override("h_separation", 8)
	social_grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(social_grid)

	for item in SECONDARY_PROVIDERS:
		var spec: Dictionary = item as Dictionary
		var pid := str(spec["id"])
		var btn := Button.new()
		btn.name = str(spec["node"])
		btn.text = str(spec["label"])
		btn.custom_minimum_size = Vector2(0, 38)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.button(btn, false, true)
		btn.pressed.connect(_on_provider_pressed.bind(pid))
		_provider_buttons[pid] = btn
		social_grid.add_child(btn)

	_device_box = VBoxContainer.new()
	_device_box.visible = false
	_device_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_device_box)

	_device_hint = Label.new()
	_device_hint.text = "Enter this code on the verification page (copied to clipboard):"
	_device_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_device_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_device_hint.add_theme_font_size_override("font_size", 12)
	_device_hint.add_theme_color_override("font_color", UI.TEXT)
	_device_box.add_child(_device_hint)

	_device_code_label = Label.new()
	_device_code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_device_code_label.add_theme_font_size_override("font_size", 22)
	_device_code_label.add_theme_color_override("font_color", UI.ACCENT)
	_device_box.add_child(_device_code_label)

	var dev_row := HBoxContainer.new()
	dev_row.add_theme_constant_override("separation", 8)
	_device_box.add_child(dev_row)
	var open_dev := Button.new()
	open_dev.text = "Open Sign-In Page"
	open_dev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	open_dev.custom_minimum_size = Vector2(0, 36)
	UI.button(open_dev, true)
	open_dev.pressed.connect(_open_device_url)
	dev_row.add_child(open_dev)
	var cancel_dev := Button.new()
	cancel_dev.text = "Cancel"
	cancel_dev.custom_minimum_size = Vector2(92, 36)
	UI.button(cancel_dev)
	cancel_dev.pressed.connect(_cancel_oauth)
	dev_row.add_child(cancel_dev)

	_mobile_box = VBoxContainer.new()
	_mobile_box.visible = false
	_mobile_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_mobile_box)

	var m_hint := Label.new()
	m_hint.text = "Authorizing on mobile. If redirected with a code or link, paste it below:"
	m_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m_hint.add_theme_font_size_override("font_size", 12)
	m_hint.add_theme_color_override("font_color", UI.TEXT)
	_mobile_box.add_child(m_hint)

	_mobile_code_input = LineEdit.new()
	_mobile_code_input.placeholder_text = "Paste code or callback URL here"
	_mobile_code_input.custom_minimum_size = Vector2(0, 36)
	_style_line_edit(_mobile_code_input)
	_mobile_code_input.text_submitted.connect(_on_mobile_submit)
	_mobile_box.add_child(_mobile_code_input)

	var m_row := HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 8)
	_mobile_box.add_child(m_row)
	var sub_btn := Button.new()
	sub_btn.text = "Complete Sign-In"
	sub_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_btn.custom_minimum_size = Vector2(0, 36)
	UI.button(sub_btn, true)
	sub_btn.pressed.connect(_on_mobile_submit.bind(""))
	m_row.add_child(sub_btn)
	var cancel_m := Button.new()
	cancel_m.text = "Cancel"
	cancel_m.custom_minimum_size = Vector2(92, 36)
	UI.button(cancel_m)
	cancel_m.pressed.connect(_cancel_oauth)
	m_row.add_child(cancel_m)

	var divider := Label.new()
	divider.text = "— or continue with email —"
	divider.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	divider.add_theme_font_size_override("font_size", 12)
	divider.add_theme_color_override("font_color", Color(0.75, 0.78, 0.90, 0.75))
	vbox.add_child(divider)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 8)
	vbox.add_child(mode_row)
	_sign_in_tab = Button.new()
	_sign_in_tab.text = "Sign In"
	_sign_in_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sign_in_tab.custom_minimum_size = Vector2(0, 36)
	_sign_in_tab.pressed.connect(_set_signup_mode.bind(false))
	mode_row.add_child(_sign_in_tab)
	_sign_up_tab = Button.new()
	_sign_up_tab.text = "Create Account"
	_sign_up_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sign_up_tab.custom_minimum_size = Vector2(0, 36)
	_sign_up_tab.pressed.connect(_set_signup_mode.bind(true))
	mode_row.add_child(_sign_up_tab)

	_name_input = LineEdit.new()
	_name_input.name = "DisplayNameInput"
	_name_input.placeholder_text = "Display name (optional)"
	_name_input.custom_minimum_size = Vector2(0, 38)
	_style_line_edit(_name_input)
	vbox.add_child(_name_input)

	_email_input = LineEdit.new()
	_email_input.name = "EmailInput"
	_email_input.placeholder_text = "Email address"
	_email_input.custom_minimum_size = Vector2(0, 38)
	_style_line_edit(_email_input)
	vbox.add_child(_email_input)

	_password_input = LineEdit.new()
	_password_input.name = "PasswordInput"
	_password_input.placeholder_text = "Password (6+ characters)"
	_password_input.secret = true
	_password_input.custom_minimum_size = Vector2(0, 38)
	_style_line_edit(_password_input)
	_password_input.text_submitted.connect(_on_password_submitted)
	vbox.add_child(_password_input)

	_upgrade_check = CheckBox.new()
	_upgrade_check.text = "Keep my current Guest save when creating an account"
	_upgrade_check.visible = false
	_upgrade_check.add_theme_font_size_override("font_size", 12)
	_upgrade_check.add_theme_color_override("font_color", UI.TEXT)
	vbox.add_child(_upgrade_check)

	_status_label = Label.new()
	_status_label.name = "AuthStatusLabel"
	_status_label.visible = false
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_status_label)

	_submit_btn = Button.new()
	_submit_btn.name = "EmailSubmitButton"
	_submit_btn.custom_minimum_size = Vector2(0, 42)
	UI.button(_submit_btn, true)
	_submit_btn.pressed.connect(_on_email_submit)
	vbox.add_child(_submit_btn)

	_guest_btn = Button.new()
	_guest_btn.name = "GuestButton"
	_guest_btn.text = "Continue as Guest"
	_guest_btn.custom_minimum_size = Vector2(0, 38)
	UI.button(_guest_btn, false)
	_guest_btn.pressed.connect(_on_guest_pressed)
	vbox.add_child(_guest_btn)

	_cancel_btn = Button.new()
	_cancel_btn.name = "CancelAuthButton"
	_cancel_btn.text = "Back"
	_cancel_btn.custom_minimum_size = Vector2(0, 36)
	_cancel_btn.visible = false
	UI.button(_cancel_btn, false)
	_cancel_btn.pressed.connect(close_gate)
	vbox.add_child(_cancel_btn)

	_set_signup_mode(false)


func _style_line_edit(field: LineEdit) -> void:
	field.add_theme_color_override("font_color", UI.TEXT)
	field.add_theme_color_override("font_placeholder_color", Color(0.70, 0.72, 0.85, 0.55))
	field.add_theme_font_size_override("font_size", 14)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.08, 0.09, 0.16, 0.92)
	box.border_color = Color(0.45, 0.42, 0.65, 0.45)
	box.set_border_width_all(1)
	box.set_corner_radius_all(10)
	box.set_content_margin_all(9)
	field.add_theme_stylebox_override("normal", box)
	field.add_theme_stylebox_override("focus", box)


func _set_signup_mode(signup: bool) -> void:
	_signup_mode = signup
	_name_input.visible = signup
	_submit_btn.text = "Create Account & Play" if signup else "Sign In"
	UI.button(_sign_in_tab, not signup)
	UI.button(_sign_up_tab, signup)
	if _status_label != null:
		_status_label.visible = false


func _show_message(msg: String, is_error: bool) -> void:
	_status_label.text = msg
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.58, 0.58) if is_error else UI.ACCENT)
	_status_label.visible = msg != ""


func _on_provider_pressed(provider: String) -> void:
	if _auth == null:
		return
	var label := str(_auth.call("display_label_for", provider))
	_show_message("Starting %s Sign-In..." % label, false)
	_auth.call("start_provider_sign_in", provider)


func _on_device_code_ready(provider: String, user_code: String, verification_url: String) -> void:
	_device_verify_url = verification_url
	_device_code_label.text = user_code
	var label := str(_auth.call("display_label_for", provider)) if _auth != null else provider.capitalize()
	_device_hint.text = "Enter this code on %s's verification page (copied to clipboard):" % label
	_device_box.visible = true
	_show_message("Waiting for %s approval..." % label, false)


func _open_device_url() -> void:
	if _device_verify_url != "":
		OS.shell_open(_device_verify_url)


func _on_mobile_oauth_ready(provider: String, _auth_url: String, _redirect_uri: String) -> void:
	var label := str(_auth.call("display_label_for", provider)) if _auth != null else provider.capitalize()
	_mobile_box.visible = true
	_device_box.visible = false
	if _mobile_code_input != null:
		_mobile_code_input.text = ""
	_show_message("Authorizing with %s on mobile..." % label, false)


func _on_mobile_submit(_text: String = "") -> void:
	if _auth == null or _mobile_code_input == null:
		return
	var code := _mobile_code_input.text.strip_edges()
	if code == "":
		_show_message("Please paste the callback URL or authorization code.", true)
		return
	_show_message("Verifying authorization code...", false)
	_auth.call("submit_oauth_code", code)


func _cancel_oauth() -> void:
	if _auth != null:
		_auth.call("cancel_oauth_flow")
	_device_box.visible = false
	_mobile_box.visible = false
	if _mobile_code_input != null:
		_mobile_code_input.text = ""
	_show_message("", false)


func _on_password_submitted(_text: String) -> void:
	_on_email_submit()


func _on_email_submit() -> void:
	if _auth == null:
		return
	var email := _email_input.text
	var password := _password_input.text
	if _signup_mode:
		_auth.call("sign_up_email", email, password, _name_input.text, _upgrade_check.visible and _upgrade_check.button_pressed)
	else:
		_auth.call("sign_in_email", email, password)


func _on_guest_pressed() -> void:
	if _auth == null:
		return
	_auth.call("sign_in_guest")


func _on_auth_succeeded(_session: Dictionary) -> void:
	_device_box.visible = false
	_mobile_box.visible = false
	if _mobile_code_input != null:
		_mobile_code_input.text = ""
	_show_message("", false)
	visible = false
	auth_completed.emit()


func _on_auth_failed(message: String) -> void:
	_device_box.visible = false
	_mobile_box.visible = false
	if _mobile_code_input != null:
		_mobile_code_input.text = ""
	_show_message(message, true)


func _on_auth_status(message: String) -> void:
	_show_message(message, false)


func provider_buttons() -> Dictionary:
	return _provider_buttons.duplicate()
