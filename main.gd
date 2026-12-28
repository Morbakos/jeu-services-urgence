extends Node3D

const VITESSE := 6.0
const GAZ := Vector3(6, 0.6, -1)
const VICTIME := Vector3(-3, 0.6, -5)
const FOYER := Vector3(1, 2, -3.5)

var joueur: CharacterBody3D
var camera: Camera3D
var info: Label
var feu: MeshInstance3D
var victime: MeshInstance3D
var gaz: MeshInstance3D
var equipes: Array = []
var prochaine := 0
var intensite := 1.0
var chrono_gaz := 60.0
var renfort := -1.0
var victime_vue := false
var gaz_vu := false
var victime_sauve := false
var gaz_securise := false
var fin := ""
var glisse_depuis = null
var direction_tactile := Vector2.ZERO

func _ready() -> void:
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-55, 30, 0)
	add_child(soleil)
	_solide(Vector3(0, -0.5, 0), Vector3(50, 1, 40), Color.DARK_SLATE_GRAY)
	_solide(Vector3(0, 2, 0), Vector3(8, 4, 6), Color.BEIGE)
	feu = _bloc(FOYER, Vector3(2.5, 5, 2.5), Color.ORANGE)
	victime = _bloc(VICTIME, Vector3(0.6, 1.2, 0.6), Color.YELLOW)
	gaz = _bloc(GAZ, Vector3(0.8, 1.2, 0.8), Color.PURPLE)
	victime.visible = false
	gaz.visible = false
	_nouvelle_equipe()

	joueur = CharacterBody3D.new()
	joueur.position = Vector3(0, 1, 12)
	var forme := CollisionShape3D.new()
	forme.shape = CapsuleShape3D.new()
	joueur.add_child(forme)
	var corps := MeshInstance3D.new()
	corps.mesh = CapsuleMesh.new()
	joueur.add_child(corps)
	add_child(joueur)
	camera = Camera3D.new()
	add_child(camera)

	var interface := CanvasLayer.new()
	add_child(interface)
	info = Label.new()
	info.position = Vector2(20, 20)
	interface.add_child(info)
	var barre := HBoxContainer.new()
	interface.add_child(barre)
	barre.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 20)
	barre.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bouton(barre, "Envoyer une équipe ici", _ordonner)
	_bouton(barre, "Demander un renfort", _demander_renfort)
	_bouton(barre, "Recommencer", func(): get_tree().reload_current_scene())

func _bouton(parent: Node, texte: String, action: Callable) -> void:
	var bouton := Button.new()
	bouton.text = texte
	bouton.custom_minimum_size = Vector2(220, 70)
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.pressed.connect(action)
	parent.add_child(bouton)

func _bloc(pos: Vector3, taille: Vector3, couleur: Color) -> MeshInstance3D:
	var bloc := MeshInstance3D.new()
	var boite := BoxMesh.new()
	boite.size = taille
	var matiere := StandardMaterial3D.new()
	matiere.albedo_color = couleur
	boite.material = matiere
	bloc.mesh = boite
	bloc.position = pos
	add_child(bloc)
	return bloc

func _solide(pos: Vector3, taille: Vector3, couleur: Color) -> void:
	var corps := StaticBody3D.new()
	var forme := CollisionShape3D.new()
	var volume := BoxShape3D.new()
	volume.size = taille
	forme.shape = volume
	corps.add_child(forme)
	_bloc(pos, taille, couleur).add_child(corps)

func _nouvelle_equipe() -> void:
	var noeud := _bloc(Vector3(-10 - equipes.size() * 2, 0.8, 12), Vector3(1, 1.6, 1), Color.RED)
	equipes.append({"noeud": noeud, "trajet": []})

func _ordonner() -> void:
	if fin != "":
		return
	var equipe: Dictionary = equipes[prochaine % equipes.size()]
	prochaine += 1
	var depart: Vector3 = equipe.noeud.position
	var but := Vector3(joueur.position.x, 0.8, joueur.position.z)
	# Contourne la maison en passant par un côté.
	var cote := 7.5 if but.x >= 0 else -7.5
	equipe.trajet = [Vector3(cote, 0.8, depart.z), Vector3(cote, 0.8, but.z), but]

func _demander_renfort() -> void:
	if fin == "" and renfort < 0.0 and equipes.size() < 2:
		renfort = 8.0

# Le tactile est converti en événements souris par Godot.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		glisse_depuis = event.position if event.pressed else null
		direction_tactile = Vector2.ZERO
	elif event is InputEventMouseMotion and glisse_depuis != null:
		direction_tactile = ((event.position - glisse_depuis) / 80.0).limit_length(1.0)

func _touche(a: Key, b: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0

func _physics_process(delta: float) -> void:
	var dir := direction_tactile
	dir.x += _touche(KEY_D, KEY_RIGHT) - _touche(KEY_A, KEY_LEFT)
	dir.y += _touche(KEY_S, KEY_DOWN) - _touche(KEY_W, KEY_UP)
	dir = dir.limit_length(1.0)
	joueur.velocity = Vector3(dir.x, 0, dir.y) * VITESSE
	joueur.move_and_slide()
	camera.position = joueur.position + Vector3(0, 6, 8)
	camera.look_at(joueur.position + Vector3.UP)

	# Reconnaissance : il faut s'approcher pour découvrir.
	if joueur.position.distance_to(VICTIME) < 4.0:
		victime_vue = true
	if joueur.position.distance_to(GAZ) < 4.0:
		gaz_vu = true
	victime.visible = victime_vue and not victime_sauve
	gaz.visible = gaz_vu
	if fin == "":
		_simuler(delta)
	_afficher()

func _simuler(delta: float) -> void:
	if renfort >= 0.0:
		renfort -= delta
		if renfort < 0.0:
			_nouvelle_equipe()
	intensite += 0.01 * delta
	for equipe in equipes:
		var noeud: MeshInstance3D = equipe.noeud
		if not equipe.trajet.is_empty():
			noeud.position = noeud.position.move_toward(equipe.trajet[0], 5.0 * delta)
			if noeud.position == equipe.trajet[0]:
				equipe.trajet.pop_front()
		elif victime_vue and not victime_sauve and noeud.position.distance_to(VICTIME) < 3.0:
			victime_sauve = true
		elif gaz_vu and not gaz_securise and noeud.position.distance_to(GAZ) < 3.0:
			gaz_securise = true
		elif noeud.position.distance_to(FOYER) < 9.0:
			# Attaquer par l'arrière est bien plus efficace.
			intensite -= (0.05 if noeud.position.z < -3.0 else 0.02) * delta
	if not gaz_securise:
		chrono_gaz -= delta
	feu.scale = Vector3.ONE * clampf(intensite, 0.1, 1.5)
	if chrono_gaz <= 0.0:
		fin = "La bouteille de gaz a explosé."
	elif intensite >= 2.0:
		fin = "La maison est perdue."
	elif intensite <= 0.0:
		feu.visible = false
		fin = "Feu éteint, victime sauvée !" if victime_sauve else "Feu éteint, mais une victime a été oubliée."

func _afficher() -> void:
	if fin != "":
		info.text = fin
		return
	var victimes := "inconnues" if not victime_vue else ("à l'abri" if victime_sauve else "1 à l'arrière !")
	var danger := "inconnus"
	if gaz_vu:
		danger = "gaz sécurisé" if gaz_securise else "gaz, explosion dans %d s" % ceili(chrono_gaz)
	info.text = "Feu : %d %%\nOccupants : %s\nDangers : %s\nÉquipes : %d%s" % [
		ceili(intensite * 100), victimes, danger, equipes.size(),
		" (renfort en route)" if renfort >= 0.0 else ""]
