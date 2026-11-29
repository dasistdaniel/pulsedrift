class_name Share
## Ergebnis teilen: baut einen Text mit Link für WhatsApp & Co. und liest beim Start eine
## Herausforderung aus dem Link (…/pulsedrift/?vs=DAN-48230-12-h).

const URL := "https://dasistdaniel.github.io/pulsedrift/"
const DIFF_CODES := ["e", "n", "h"]


## Adresse des Spiels – im Browser die tatsächliche Seite (auch lokale Tests), sonst GitHub Pages.
static func base_url() -> String:
	if OS.has_feature("web"):
		var u = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
		if u is String and u.begins_with("http"):
			return u
	return URL


static func challenge_url(player_name: String, score: int, wave: int, diff: int) -> String:
	return "%s?vs=%s-%d-%d-%s" % [base_url(), player_name, score, wave, DIFF_CODES[diff]]


## 48230 → "48.230"
static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func make_text(player_name: String, score: int, wave: int, diff: int, beaten := "") -> String:
	var line := "🚀 PULSE DRIFT: %s Punkte bis Welle %d (%s)" % [fmt(score), wave, GameManager.DIFFICULTY_NAMES[diff].capitalize()]
	if beaten != "":
		line += " – %s geschlagen! 😎" % beaten
	else:
		line += "!"
	return "%s\nSchaffst du mehr? 👉 %s" % [line, challenge_url(player_name, score, wave, diff)]


static func copy(text: String) -> void:
	DisplayServer.clipboard_set(text)


## Herausforderung aus dem Link (Browser) oder aus "--vs=…" (Desktop-Test). Leer, wenn keine.
static func read_challenge() -> Dictionary:
	var code := ""
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('vs') || ''", true)
		if q is String:
			code = q
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--vs="):
			code = arg.get_slice("=", 1)
	return parse(code)


static func parse(code: String) -> Dictionary:
	var p := code.strip_edges().split("-")
	if p.size() != 4:
		return {}
	var n := p[0].to_upper()
	if n.length() < 1 or n.length() > Highscores.NAME_LEN:
		return {}
	for ch in n:
		if not Highscores.CHARS.contains(ch):
			return {}
	if not p[1].is_valid_int() or not p[2].is_valid_int():
		return {}
	var d := DIFF_CODES.find(p[3].to_lower())
	var score := p[1].to_int()
	var wave := p[2].to_int()
	if d < 0 or score <= 0 or score > 99999999 or wave <= 0 or wave > 999:
		return {}
	return {"name": n, "score": score, "wave": wave, "difficulty": d}
