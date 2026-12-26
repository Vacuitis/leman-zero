class_name Voix
extends Node
# Commandes vocales. Deux moitiés :
#  - comprend() : transforme une phrase en ordres par mots-clés (testable sans téléphone) ;
#  - ecoute() : reconnaissance de la parole d'Android, appelée directement depuis ce script (aucun module à compiler).

signal entendu(texte: String)
signal etat(message: String)

const NOMBRES := {"un": 1, "une": 1, "deux": 2, "trois": 3, "quatre": 4, "cinq": 5, "six": 6, "1": 1, "2": 2, "3": 3, "4": 4, "5": 5, "6": 6}
const ERREURS := {1: "réseau trop lent", 2: "pas de réseau", 3: "micro indisponible", 4: "service en panne", 5: "erreur interne", 6: "je n'ai rien entendu", 7: "je n'ai pas compris", 8: "occupé, réessaie", 9: "micro non autorisé", 10: "trop de demandes", 11: "service coupé", 12: "français non géré par ce mode", 13: "français pas encore téléchargé sur le téléphone"}

static func simplifie(t: String) -> String:
	t = " " + t.to_lower() + " "
	var de := "àâäéèêëîïôöùûüç’'-"
	var vers := "aaaeeeeiioouuuc   "
	for i in de.length(): t = t.replace(de[i], vers[i])
	for p in [",", ".", "!", "?", ";", ":"]: t = t.replace(p, " , ")
	while t.contains("  "): t = t.replace("  ", " ")
	return t

static func _a(t: String, mots: Array) -> bool:
	for m in mots:
		if t.contains(m): return true
	return false

static func _nombre(t: String, defaut: int) -> int:
	for m in t.split(" ", false):
		if NOMBRES.has(m): return NOMBRES[m]
	return defaut

static func _dir(t: String) -> String:
	if _a(t, ["ennemi", "adverse", "adversaire"]): return "ennemi"
	if _a(t, [" nord ouest"]): return "no"
	if _a(t, [" nord est"]): return "ne"
	if _a(t, [" sud ouest"]): return "so"
	if _a(t, [" sud est"]): return "se"
	if _a(t, [" nord", " en haut"]): return "n"
	if _a(t, [" sud", " en bas"]): return "s"
	if _a(t, [" ouest", " a gauche"]): return "o"
	if _a(t, [" est ", " a droite"]): return "e"
	if _a(t, [" centre", " milieu"]): return "c"
	if _a(t, [" base", " maison", " noyau"]): return "base"
	return ""

# Renvoie la liste des ordres compris dans la phrase.
static func comprend(texte: String) -> Array:
	var r: Array = []
	var t := simplifie(texte)
	for sep in [" et puis ", " puis ", " ensuite ", " et "]: t = t.replace(sep, " , ")
	var g := 0
	var suite_bati := false
	for c0 in t.split(",", false):
		var c := " " + c0.strip_edges() + " "
		if c.strip_edges() == "": continue
		var non := _a(c, [" arrete", " stop", " plus de ", " cesse", " annule"])
		if _a(c, ["groupe un ", "groupe 1 ", "premier groupe", "groupe a "]): g = 1
		elif _a(c, ["groupe deux ", "groupe 2 ", "deuxieme groupe", "second groupe", "groupe b "]): g = 2
		elif _a(c, ["tout le monde", "toute l armee", "tous les ", "l armee"]): g = 0
		if _a(c, ["constru", "bati", "pose "]): suite_bati = true
		var d := _dir(c)
		var att := _a(c, ["attaqu", "assaut", "detrui", "charge", "fonce"])
		if _a(c, ["tourelle"]):
			r.append({"k": "perm", "q": "tour", "n": 0 if non else _nombre(c, 3)})
		elif (suite_bati or _a(c, ["constru", "bati", "pose "])) and _a(c, ["caserne", "usine", "raffinerie"]):
			suite_bati = true
			r.append({"k": "bati", "t": "caserne" if c.contains("caserne") else ("usine" if c.contains("usine") else "raffinerie")})
		elif _a(c, ["deux groupes", "2 groupes", "scinde", "separe", "divise"]):
			r.append({"k": "groupes"})
		elif _a(c, ["commando"]) and d != "":
			r.append({"k": "va", "g": -1, "dir": d, "att": false})
		elif _a(c, ["repli", "retraite", "revien", "rentre"]):
			r.append({"k": "va", "g": g, "dir": "base", "att": false})
		elif d != "" and (att or _a(c, [" va ", " vas ", " allez", " aille", "envoie", "explore", "avance", "direction", " vers ", "groupe", "armee", "monde", "defend", "protege"])):
			r.append({"k": "va", "g": g, "dir": d, "att": att or d == "ennemi"})
		elif att:
			r.append({"k": "va", "g": g, "dir": "ennemi", "att": true})
		elif _a(c, ["repar"]):
			r.append({"k": "perm", "q": "repare", "v": not non})
		elif _a(c, ["engin", "vehicule", "moto"]):
			r.append({"k": "perm", "q": "engin", "v": not non})
		elif _a(c, ["troupe", "soldat", "infanterie", "combattant", "renfort"]):
			r.append({"k": "perm", "q": "troupe", "v": not non})
		elif _a(c, [" pause"]):
			r.append({"k": "pause"})
		elif _a(c, [" halte", " stop", " arretez", " arrete"]):
			r.append({"k": "halte", "g": g})
		elif d == "base":
			r.append({"k": "cam"})
	return r

# ---------- écoute sur Android ----------
class Ecouteur:
	var v: Voix
	func onReadyForSpeech(_p) -> void: v.call_deferred("_dit", "J'écoute, parle…")
	func onBeginningOfSpeech() -> void: pass
	func onRmsChanged(_r) -> void: pass
	func onBufferReceived(_b) -> void: pass
	func onEndOfSpeech() -> void: v.call_deferred("_dit", "Je réfléchis…")
	func onError(code) -> void: v.call_deferred("_erreur", int(code))
	func onResults(b) -> void:
		var t := ""
		if b != null:
			var l = b.getStringArrayList("results_recognition")
			if l != null and l.size() > 0: t = str(l.get(0))
		v.call_deferred("_resultat", t)
	func onPartialResults(_b) -> void: pass
	func onEvent(_t, _p) -> void: pass
	func onSegmentResults(_b) -> void: pass
	func onEndOfSegmentedSession() -> void: pass
	func onLanguageDetection(_b) -> void: pass

var rt = null
var sr = null
var ecouteur: Ecouteur
var mandataire = null
var local := true            # d'abord la reconnaissance embarquée du téléphone, sinon celle par défaut
var en_cours := false
var etape := ""

func disponible() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime")

func ecoute() -> void:
	if not disponible():
		_dit("Le micro ne fonctionne que sur le téléphone")
		return
	if not ("android.permission.RECORD_AUDIO" in OS.get_granted_permissions()):
		OS.request_permission("android.permission.RECORD_AUDIO")
		_dit("Autorise le micro, puis appuie de nouveau sur Micro")
		return
	if en_cours: return
	en_cours = true
	rt = Engine.get_singleton("AndroidRuntime")
	var activite = rt.getActivity()
	activite.runOnUiThread(rt.createRunnableFromGodotCallable(_lance))
	get_tree().create_timer(12.0).timeout.connect(func() -> void:
		if en_cours:
			en_cours = false
			_dit("Micro : pas de réponse (arrêté à l'étape « %s »)" % etape))

# Tourne sur le fil d'interface d'Android (exigé par la reconnaissance de la parole).
func _lance() -> void:
	etape = "création"
	var SR = JavaClassWrapper.wrap("android.speech.SpeechRecognizer")
	var ctx = rt.getApplicationContext()
	if sr == null:
		var sdk: int = JavaClassWrapper.wrap("android.os.Build$VERSION").SDK_INT
		if local and sdk >= 31 and SR.isOnDeviceRecognitionAvailable(ctx): sr = SR.createOnDeviceSpeechRecognizer(ctx)
		else:
			local = false
			sr = SR.createSpeechRecognizer(ctx)
		if sr == null:
			call_deferred("_erreur", 4)
			return
		etape = "écouteur"
		ecouteur = Ecouteur.new()
		ecouteur.v = self
		mandataire = JavaClassWrapper.create_proxy(ecouteur, ["android.speech.RecognitionListener"])
		sr.setRecognitionListener(mandataire)
	etape = "demande"
	var Intent = JavaClassWrapper.wrap("android.content.Intent")
	var it = Intent.Intent("android.speech.action.RECOGNIZE_SPEECH")
	it.putExtra("android.speech.extra.LANGUAGE_MODEL", "free_form")
	it.putExtra("android.speech.extra.LANGUAGE", "fr-FR")
	etape = "démarrage"
	sr.startListening(it)
	etape = "attente de la voix"

func _dit(m: String) -> void:
	etat.emit(m)

func _resultat(t: String) -> void:
	en_cours = false
	if t == "": _dit("Je n'ai rien entendu")
	else: entendu.emit(t)

func _erreur(code: int) -> void:
	en_cours = false
	var m: String = ERREURS.get(code, "erreur %d" % code)
	if local and code in [4, 5, 12, 13]:
		# la reconnaissance embarquée ne sait pas le français ici : on bascule sur celle par défaut
		local = false
		var vieux = sr
		sr = null
		if vieux != null: rt.getActivity().runOnUiThread(rt.createRunnableFromGodotCallable(func() -> void: vieux.destroy()))
		_dit("Micro : %s. J'essaie l'autre mode, appuie de nouveau." % m)
	else: _dit("Micro : %s (code %d)" % [m, code])
