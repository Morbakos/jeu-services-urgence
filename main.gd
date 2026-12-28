extends Node3D

const VITESSE := 6.0
const CASERNE := Vector3(-18, 0.8, 0)

var joueur: CharacterBody3D
var camion: MeshInstance3D
var feu: MeshInstance3D
var camera: Camera3D
var info: Label
var vue_gestion := false
var intensite := 1.0
var camion_en_route := false
var glisse_depuis = null
var direction_tactile := Vector2.ZERO

func _ready() -> void:
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-55, 30, 0)
	add_child(soleil)

	_bloc(Vector3(0, -0.5, 0), Vector3(50, 1, 30), Color.DARK_SLATE_GRAY, true)
	for x in range(-16, 20, 8):
		for z in [-9, 9]:
			_bloc(Vector3(x, 2, z), Vector3(5, 4, 5), Color.BEIGE, true)
	_bloc(Vector3(-22, 1.5, 0), Vector3(3, 3, 6), Color.FIREBRICK, true)

	camion = _bloc(CASERNE, Vector3(3, 1.6, 1.8), Color.RED, false)
	feu = _bloc(Vector3(14, 1, 3), Vector3(2, 2, 2), Color.ORANGE, false)

	joueur = CharacterBody3D.new()
	joueur.position = Vector3(-14, 1, 3)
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
	var bouton := Button.new()
	bouton.text = "Changer de vue"
	bouton.position = Vector2(20, 20)
	bouton.custom_minimum_size = Vector2(200, 60)
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.pressed.connect(_changer_de_vue)
	interface.add_child(bouton)
	info = Label.new()
	info.position = Vector2(20, 90)
	interface.add_child(info)

func _bloc(pos: Vector3, taille: Vector3, couleur: Color, solide: bool) -> MeshInstance3D:
	var bloc := MeshInstance3D.new()
	var boite := BoxMesh.new()
	boite.size = taille
	var matiere := StandardMaterial3D.new()
	matiere.albedo_color = couleur
	boite.material = matiere
	bloc.mesh = boite
	bloc.position = pos
	add_child(bloc)
	if solide:
		var corps := StaticBody3D.new()
		var forme := CollisionShape3D.new()
		var volume := BoxShape3D.new()
		volume.size = taille
		forme.shape = volume
		corps.add_child(forme)
		bloc.add_child(corps)
	return bloc

func _changer_de_vue() -> void:
	vue_gestion = not vue_gestion
	glisse_depuis = null
	direction_tactile = Vector2.ZERO

# Le tactile est converti en événements souris par Godot.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if vue_gestion:
			if event.pressed and intensite > 0.0:
				camion_en_route = true
		else:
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
	if vue_gestion:
		dir = Vector2.ZERO
	dir = dir.limit_length(1.0)
	joueur.velocity = Vector3(dir.x, 0, dir.y) * VITESSE
	joueur.move_and_slide()

	if camion_en_route:
		var cible := Vector3(feu.position.x - 3, CASERNE.y, 0)
		camion.position = camion.position.move_toward(cible, 8.0 * delta)
		if camion.position == cible:
			intensite -= 0.15 * delta
	if not vue_gestion and joueur.position.distance_to(feu.position) < 3.5:
		intensite -= 0.3 * delta
	intensite = maxf(intensite, 0.0)
	feu.visible = intensite > 0.0
	feu.scale = Vector3.ONE * maxf(intensite, 0.1)

	if vue_gestion:
		camera.position = Vector3(0, 35, 12)
		camera.look_at(Vector3.ZERO)
	else:
		camera.position = joueur.position + Vector3(0, 4, 7)
		camera.look_at(joueur.position + Vector3.UP)

	if intensite <= 0.0:
		info.text = "Feu éteint !"
	elif vue_gestion:
		info.text = "Touchez la carte pour envoyer le camion. Feu : %d %%" % ceili(intensite * 100)
	else:
		info.text = "ZQSD, flèches ou glisser le doigt. Approchez du feu : %d %%" % ceili(intensite * 100)
