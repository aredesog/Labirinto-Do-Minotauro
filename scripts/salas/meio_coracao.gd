class_name MeioCoracao
extends Node3D
## Meio coração que sai de uma ânfora quebrada (como no Zelda): pula para
## fora do vaso, fica flutuando e cura meio coração (1 ponto de vida) quando
## o Teseu encosta nele.
##
## É um Sprite3D sempre de frente para a câmera (billboard) com a imagem
## assets/ui/meio_coracao.png (fundo transparente).

const RAIO_PEGAR := 0.75
const IMAGEM := "res://assets/ui/meio_coracao.png"

var _t := 0.0
var _pegou := false
var _pronto := false
var _sprite: Sprite3D
var _altura_base := 0.55


func _ready() -> void:
	add_to_group("meio_coracao")
	_sprite = Sprite3D.new()
	_sprite.name = "Sprite"
	_sprite.texture = load(IMAGEM)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.shaded = false
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.pixel_size = 0.65 / 256.0   # ≈ 0,65 m de altura
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sprite)
	# sombrinha redonda no chão (mostra onde ele está)
	var sombra := MeshInstance3D.new()
	sombra.name = "Sombra"
	var disco := CylinderMesh.new()
	disco.top_radius = 0.16
	disco.bottom_radius = 0.16
	disco.height = 0.005
	sombra.mesh = disco
	var ms := StandardMaterial3D.new()
	ms.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ms.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ms.albedo_color = Color(0, 0, 0, 0.3)
	sombra.material_override = ms
	sombra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sombra.set_meta("toon", true)
	sombra.position.y = 0.03
	add_child(sombra)


## Pulo para fora da ânfora (arco curto, para o meio da sala) antes de poder
## ser pego. `centro`: para onde ele cai (não cai dentro da parede).
func sair_do_vaso(de: Vector3, centro := Vector3.INF) -> void:
	global_position = de
	scale = Vector3.ONE * 0.2
	var lado := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	if centro != Vector3.INF:
		var para := centro - de
		para.y = 0.0
		lado = para.normalized() + lado * 0.35
	var alvo := de + lado.normalized() * 0.9
	alvo.y = de.y - 0.4
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	tw.tween_method(func(k: float):
		var p := de.lerp(alvo, k)
		p.y = lerpf(de.y, alvo.y, k) + sin(k * PI) * 1.0
		global_position = p, 0.0, 1.0, 0.45)
	tw.chain().tween_callback(func():
		_altura_base = 0.0
		_pronto = true)


func _process(delta: float) -> void:
	_t += delta
	_sprite.position.y = _altura_base + 0.4 + sin(_t * 3.0) * 0.07
	if not _pronto or _pegou:
		return
	var jogador := get_tree().get_first_node_in_group("jogador") as Node3D
	if jogador == null:
		return
	var d := jogador.global_position - global_position
	d.y = 0.0
	if d.length() < RAIO_PEGAR:
		_pegar(jogador)


func _pegar(jogador: Node) -> void:
	_pegou = true
	if jogador.has_method("curar"):
		jogador.curar(1)
	Som.tocar("cura", 0.0, 0.05)
	Efeitos.faisca(_sprite.global_position, Color(1.0, 0.45, 0.45))
	var tw := create_tween().set_parallel()
	tw.tween_property(_sprite, "position:y", _sprite.position.y + 0.8, 0.3)
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.3).set_delay(0.05)
	tw.chain().tween_callback(queue_free)
