extends Node
## Natural NPC conversation handler backed by Gemini when an API key is
## available, with an offline human-style fallback and strict character filter.

signal reply_ready(npc_key: String, reply_text: String, used_fallback: bool)

const SECRET_SCRIPT_PATH := "res://scripts/npc_ai_secret.gd"
const LOCAL_KEY_PATH := "user://gemini_api_key.txt"
const MODELS: PackedStringArray = ["gemini-2.5-flash", "gemini-2.0-flash"]
const MAX_HISTORY_TURNS := 8
const MAX_REPLY_CHARS := 220

var _http: HTTPRequest
var _histories: Dictionary = {}
var _pending_key := ""
var _pending_context: Dictionary = {}
var _pending_prompt := ""
var _pending_model_idx := 0
var _pending_disable_thinking := true
var _request_seq := 0
var _active_seq := 0
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ensure_http() -> void:
	if _http != null and is_instance_valid(_http):
		return
	_http = HTTPRequest.new()
	_http.name = "NpcAIHttp"
	_http.process_mode = Node.PROCESS_MODE_ALWAYS
	_http.timeout = 14.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)


static func get_api_key() -> String:
	var env_key := OS.get_environment("GEMINI_API_KEY").strip_edges()
	if env_key != "":
		return env_key
	var google_key := OS.get_environment("GOOGLE_API_KEY").strip_edges()
	if google_key != "":
		return google_key
	if FileAccess.file_exists(LOCAL_KEY_PATH):
		var file := FileAccess.open(LOCAL_KEY_PATH, FileAccess.READ)
		if file != null:
			var local_key := file.get_as_text().strip_edges()
			if local_key != "":
				return local_key
	if ResourceLoader.exists(SECRET_SCRIPT_PATH):
		var secret_res: Resource = load(SECRET_SCRIPT_PATH)
		if secret_res != null and secret_res.has_method("key"):
			return str(secret_res.call("key")).strip_edges()
	return ""


static func key_source_label() -> String:
	if OS.get_environment("GEMINI_API_KEY").strip_edges() != "" or OS.get_environment("GOOGLE_API_KEY").strip_edges() != "":
		return "environment key active"
	if FileAccess.file_exists(LOCAL_KEY_PATH):
		var file := FileAccess.open(LOCAL_KEY_PATH, FileAccess.READ)
		if file != null and file.get_as_text().strip_edges() != "":
			return "local key active"
	if ResourceLoader.exists(SECRET_SCRIPT_PATH):
		var secret_res: Resource = load(SECRET_SCRIPT_PATH)
		if secret_res != null and secret_res.has_method("key") and str(secret_res.call("key")).strip_edges() != "":
			return "built-in key active"
	return "no key set - offline replies active"


static func save_local_api_key(key: String) -> bool:
	var cleaned := key.strip_edges()
	if cleaned == "":
		return false
	var file := FileAccess.open(LOCAL_KEY_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(cleaned)
	return true


static func clear_local_api_key() -> void:
	if FileAccess.file_exists(LOCAL_KEY_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LOCAL_KEY_PATH))


func history_for(npc_key: String) -> Array:
	return _histories.get(npc_key, [])


func is_busy() -> bool:
	return _busy


func cancel_pending() -> void:
	_active_seq = -1
	_busy = false
	if _http != null and is_instance_valid(_http):
		_http.cancel_request()


## Enforce strictly: lowercase a-z, 0-9, spaces, -, !, &.
static func sanitize_reply(raw: String) -> String:
	var text := raw.to_lower().strip_edges()
	if text == "":
		return "hm i didnt catch that - say that again!"
	for quote_ch in ["'", "’", "‘", "\"", "“", "”", "`"]:
		text = text.replace(quote_ch, "")
	for dash_ch in ["—", "–", "−"]:
		text = text.replace(dash_ch, " - ")
	text = text.replace("...", " - ")
	text = text.replace("\r", " ").replace("\n", " ")
	var sentence_gap := RegEx.new()
	sentence_gap.compile("([a-z0-9])\\s*[\\.\\?]\\s*([a-z0-9])")
	text = sentence_gap.sub(text, "$1 - $2", true)
	for sep in [",", ";", ":", "/", "(", ")", "[", "]", "{", "}", "*", "#", "_", "~", "+", "=", "|", "\\", "<", ">", ".", "?"]:
		text = text.replace(sep, " ")
	var allow := RegEx.new()
	allow.compile("[^a-z0-9\\-!& ]")
	text = allow.sub(text, "", true)
	var multi_dash := RegEx.new()
	multi_dash.compile("-{2,}")
	text = multi_dash.sub(text, "-", true)
	var multi_space := RegEx.new()
	multi_space.compile("\\s+")
	text = multi_space.sub(text, " ", true).strip_edges()
	while text.begins_with("-") or text.begins_with("&"):
		text = text.substr(1).strip_edges()
	while text.ends_with("-") or text.ends_with("&"):
		text = text.left(text.length() - 1).strip_edges()
	if text.length() > MAX_REPLY_CHARS:
		var cut := text.rfind(" ", MAX_REPLY_CHARS)
		if cut < 40:
			cut = MAX_REPLY_CHARS
		text = text.left(cut).strip_edges()
		while text.ends_with("-") or text.ends_with("&"):
			text = text.left(text.length() - 1).strip_edges()
	if text == "":
		return "hm i didnt catch that - say that again!"
	return text


func append_turn(npc_key: String, speaker: String, line_text: String) -> void:
	var list: Array = _histories.get(npc_key, [])
	list.append({"speaker": speaker, "text": line_text})
	while list.size() > MAX_HISTORY_TURNS * 2:
		list.pop_front()
	_histories[npc_key] = list


func ask_npc(npc_key: String, context: Dictionary, player_text: String) -> void:
	var user_msg := player_text.strip_edges()
	if user_msg == "":
		return
	append_turn(npc_key, "you", user_msg)
	var key := get_api_key()
	if key == "" or not is_inside_tree():
		var fallback := offline_human_reply(context, user_msg)
		append_turn(npc_key, str(context.get("name", "npc")).to_lower(), fallback)
		reply_ready.emit(npc_key, fallback, true)
		return
	_ensure_http()
	if _busy:
		_http.cancel_request()
	_request_seq += 1
	_active_seq = _request_seq
	_busy = true
	_pending_key = npc_key
	_pending_context = context.duplicate(true)
	_pending_prompt = user_msg
	_pending_model_idx = 0
	_pending_disable_thinking = true
	_send_gemini_request(key)


func _send_gemini_request(api_key: String) -> void:
	var model: String = MODELS[clampi(_pending_model_idx, 0, MODELS.size() - 1)]
	var url := "https://generativelanguage.googleapis.com/v1beta/models/%s:generateContent?key=%s" % [model, api_key.uri_encode()]
	var contents: Array = []
	var hist: Array = _histories.get(_pending_key, [])
	for item in hist:
		var role := "user" if str(item.get("speaker", "")) == "you" else "model"
		contents.append({
			"role": role,
			"parts": [{"text": str(item.get("text", ""))}]
		})
	if contents.is_empty():
		contents.append({"role": "user", "parts": [{"text": _pending_prompt}]})
	var gen_cfg: Dictionary = {
		"temperature": 0.85,
		"maxOutputTokens": 110,
	}
	if _pending_disable_thinking and model.begins_with("gemini-2.5"):
		gen_cfg["thinkingConfig"] = {"thinkingBudget": 0}
	var payload := {
		"system_instruction": {
			"parts": [{"text": _build_system_prompt(_pending_context)}]
		},
		"contents": contents,
		"generationConfig": gen_cfg,
	}
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := _http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		_finish_with_fallback()


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if _active_seq <= 0 or _active_seq != _request_seq:
		return
	var api_key := get_api_key()
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		var extracted := _extract_text(parsed)
		if extracted != "":
			var clean := sanitize_reply(extracted)
			_busy = false
			append_turn(_pending_key, str(_pending_context.get("name", "npc")).to_lower(), clean)
			reply_ready.emit(_pending_key, clean, false)
			return
	if response_code == 400 and _pending_disable_thinking and api_key != "":
		_pending_disable_thinking = false
		_send_gemini_request(api_key)
		return
	if (response_code == 404 or response_code == 429 or response_code >= 500) and _pending_model_idx + 1 < MODELS.size() and api_key != "":
		_pending_model_idx += 1
		_pending_disable_thinking = false
		_send_gemini_request(api_key)
		return
	if result != HTTPRequest.RESULT_SUCCESS and is_inside_tree():
		Game.check_network_now()
	_finish_with_fallback()


func _finish_with_fallback() -> void:
	_busy = false
	var fallback := offline_human_reply(_pending_context, _pending_prompt)
	append_turn(_pending_key, str(_pending_context.get("name", "npc")).to_lower(), fallback)
	reply_ready.emit(_pending_key, fallback, true)


static func _extract_text(parsed: Variant) -> String:
	if not (parsed is Dictionary):
		return ""
	var d := parsed as Dictionary
	var candidates: Variant = d.get("candidates", [])
	if not (candidates is Array) or (candidates as Array).is_empty():
		return ""
	var first: Variant = (candidates as Array)[0]
	if not (first is Dictionary):
		return ""
	var content: Variant = (first as Dictionary).get("content", {})
	if not (content is Dictionary):
		return ""
	var parts: Variant = (content as Dictionary).get("parts", [])
	if not (parts is Array):
		return ""
	var pieces: Array[String] = []
	for p in parts:
		if p is Dictionary and not bool((p as Dictionary).get("thought", false)):
			var t := str((p as Dictionary).get("text", "")).strip_edges()
			if t != "":
				pieces.append(t)
	return " ".join(pieces).strip_edges()


static func _build_system_prompt(ctx: Dictionary) -> String:
	var npc_name := str(ctx.get("name", "villager"))
	var role := str(ctx.get("role", "villager"))
	var place := str(ctx.get("place", "the valley"))
	var lore := str(ctx.get("lore", ""))
	var mood := str(ctx.get("world_state", ""))
	var lines: Array[String] = [
		"You are %s, a real human person living as a %s in %s." % [npc_name, role, place],
		"World context: %s %s" % [lore, mood],
		"Talk naturally like an ordinary neighbor chatting face to face.",
		"Use very simple everyday words and short phrases.",
		"Do NOT sound robotic, poetic, formal, or helpful like a chatbot.",
		"NEVER mention being an ai, model, assistant, system, game, or npc.",
		"Reply in 1 or 2 short sentences under 30 words total.",
		"STRICT OUTPUT RULE: use ONLY lowercase a-z, digits 0-9, spaces, and these three symbols - ! &",
		"Do not use periods, commas, apostrophes, question marks, colons, quotes, or uppercase letters.",
		"Examples of the exact style:",
		"hello - glad you came by! my feet hurt from standing out here all day",
		"yeah i saw 2 slimes by the fence earlier & chased them off with a stick!",
		"not bad! just fixing up this old lantern before dark - what are you up to",
	]
	return "\n".join(lines)


static func _has_word(haystack: String, words: PackedStringArray) -> bool:
	var padded := " " + RegEx.create_from_string("[^a-z0-9]+").sub(haystack.to_lower(), " ", true).strip_edges() + " "
	for w in words:
		if padded.contains(" " + w + " "):
			return true
	return false


static func offline_human_reply(ctx: Dictionary, player_msg: String) -> String:
	var low := player_msg.to_lower()
	var npc_name := str(ctx.get("name", "friend")).to_lower()
	var place := str(ctx.get("place", "town")).to_lower()
	var role := str(ctx.get("role", "neighbor")).to_lower()
	var sigils := int(ctx.get("sigils", 0))
	var slimes := int(ctx.get("slimes", 0))
	var reply := ""
	if _has_word(low, PackedStringArray(["hi", "hello", "hey", "yo", "sup"])):
		reply = "hey! good to see a friendly face in %s - how are things out on the road" % place
	elif _has_word(low, PackedStringArray(["name", "who"])):
		reply = "im %s! just a %s trying to keep things running around %s" % [npc_name, role, place]
	elif low.contains("how are") or _has_word(low, PackedStringArray(["doing", "okay", "alright", "mood"])):
		reply = "hanging in there! my back is sore & the wind picked up - glad you stopped to talk!"
	elif _has_word(low, PackedStringArray(["slime", "slimes", "monster", "monsters", "fight", "hollow", "hollows", "safe", "danger"])):
		if slimes >= 3:
			reply = "you already dropped %d of those slimes & that takes pressure off %s - still watch your step!" % [slimes, place]
		else:
			reply = "roads feel sketchy lately - saw a couple slimes near %s & told folks to stick together!" % place
	elif _has_word(low, PackedStringArray(["sigil", "sigils", "star", "stars", "light", "lamp", "lamps"])):
		reply = "heard you found %d star sigils so far! keep going - %s really needs that light back" % [sigils, place]
	elif _has_word(low, PackedStringArray(["quest", "quests", "help", "job", "task", "work", "need"])):
		reply = "always plenty to do around %s - check what the folks here asked for & grab supplies first!" % place
	elif _has_word(low, PackedStringArray(["thank", "thanks", "bye", "cya", "later", "goodbye"])):
		reply = "anytime! stay safe out there & drop by %s again when you pass through!" % place
	elif _has_word(low, PackedStringArray(["food", "eat", "tea", "drink", "hungry", "soup"])):
		reply = "man i could really use warm soup right now - been working since sunup & my cup went cold!"
	elif _has_word(low, PackedStringArray(["ai", "bot", "robot", "gemini", "model"])):
		reply = "haha what are you talking about - too much dust in the air out here if you ask me!"
	else:
		var snippets: Array[String] = [
			"yeah i hear you - things around %s have been busy lately & everyone feels it" % place,
			"fair enough! out here in %s we mostly just take each day as it comes" % place,
			"haha true! stop by %s anytime if you want a breather from the road!" % place,
		]
		var idx := absi(player_msg.hash()) % snippets.size()
		reply = snippets[idx]
	return sanitize_reply(reply)
