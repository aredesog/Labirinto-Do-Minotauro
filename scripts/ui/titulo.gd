extends Node3D
## Tela de título: maquete da arena com o Minotauro ao fundo, câmera girando
## devagar e o menu (Jogar, Como jogar, Opções, Créditos, Sair).
##
## Para mudar os nomes nos créditos, edite CREDITOS abaixo.
##
## SEM TEXTO: os botões são ícones (jogar ▶, ajuda ?, engrenagem, créditos,
## sair) e o "Como jogar" é um diagrama de pictogramas (DIAGRAMA abaixo).
## O texto antigo (COMO_JOGAR) fica só como dica ao passar o mouse.

const CENA_JOGO := "res://cenas/fase_principal.tscn"
## Créditos: "# " no começo da linha = título de seção (dourado).
const CREDITOS := """# LABIRINTO DO MINOTAURO
Trabalho de Computação Gráfica · Ciência da Computação · UNIFAL-MG

# Grupo "Herdeiros de Luca"
Guilherme Aredes
Melissa Alves
Mel Dias
Diego Vinna
Francisco Toro
Pedro Ferreira

# Modelagem 3D (Blender)
Diego Vinna
Pedro Ferreira

# Programação e Godot
Guilherme Aredes
Melissa Alves
Mel Dias
Francisco Toro

# Personagens
Minotauro, minitaurinhos e Ariadne: modelados pelo grupo
Rig e animações: Blender

# Tecnologia
Motor: Godot 4.7 (renderizador Compatibilidade)
Shader toon, Raio-X de CG e labirinto procedural feitos no projeto
Sons e músicas: feitos pelo grupo

# Inspiração
The Legend of Zelda: Link's Awakening

Baseado no mito grego de Teseu, Ariadne e o Minotauro.
Obrigado por jogar!"""
const COMO_JOGAR := """WASD / setas — andar
Espaço / J — espada
Shift / L (segurar) — escudo: bloqueia golpes e pedras que vêm da frente
E / K — usar (alavanca, braseiro, espelho)
Andar contra a estátua — empurrar
Esc — pausa (lá dá para reiniciar a sala)
F1 — Raio-X de CG (colisões, normais, reflexões) · F2 tilt-shift · F3 toon/PBR

Cada porta é um portal para uma sala sorteada.
Vença os minitaurinhos, resolva os 3 enigmas e liberte os 13 atenienses.
O novelo de Ariadne te traz de volta 3 vezes. Depois... acabou o fio.
Contra o Minotauro: faça ele bater nas colunas com a investida!"""

## "Como jogar" em pictogramas: cada linha é uma frase visual.
const DIAGRAMA := [
	["setas", "teseu", "|", "|", "tecla_espaco", "espada", "minitauro"],
	["tecla_shift", "escudo", "|", "|", "tecla:E", "usar", "chama", "espelho"],
	["teseu", "seta", "estatua", "seta", "placa"],
	["portal", "seta", "diamante", "diamante", "diamante", "seta", "minotauro"],
	["minotauro", "seta", "coluna", "estrelas", "|", "espada"],
	["novelo", "novelo", "novelo", "seta", "reiniciar", "teseu"],
	["tecla:Esc", "pausa", "reiniciar", "|", "tecla:F1", "olho"],
]

@export var velocidade_camera: float = 0.12
@export var raio_camera: float = 11.5
@export var altura_camera: float = 7.5

var _tempo := 0.0
var _saindo := false
## Rolagem dos créditos: anda sozinha; a roda do mouse / setas assumem.
var _rolagem: ScrollContainer
var _rolagem_pos := 0.0
var _rolagem_pausa := 0.0
var _botoes_qualidade := {}
var _rotulos_volume := {}
var _botao_tela_cheia: Button

@onready var _camera: Camera3D = $Camera
@onready var _ui: CanvasLayer = $UI
@onready var _principal: Control = $UI/Principal
@onready var _paineis := {
	"como": $UI/ComoJogar, "opcoes": $UI/Opcoes, "creditos": $UI/Creditos,
}
@onready var _fade: ColorRect = $UI/Fade


func _ready() -> void:
	Engine.time_scale = 1.0   # nunca começar o menu em câmera lenta
	Config.registrar_controles()
	Config.carregar()
	Config.aplicar_qualidade(self)
	Toon.instalar(get_tree())
	Som.musica("titulo", 1.0)
	# braseiros acesos e o Teseu parado, olhando para o Minotauro
	for b in find_children("*", "", true, false):
		if b is Braseiro:
			b.acender()
	var teseu := get_node_or_null("Teseu")
	if teseu and teseu.has_method("definir_controle"):
		teseu.definir_controle(false)
	Config.aplicar_tela_cheia()
	_montar_pictogramas()
	_montar_creditos()
	_montar_opcoes()
	for nome in _paineis:
		_moldura(_paineis[nome])
	var b_principal := $UI/Principal/Caixa/Coluna
	b_principal.get_node("Jogar").pressed.connect(_jogar)
	b_principal.get_node("ComoJogar").pressed.connect(_abrir.bind("como"))
	b_principal.get_node("Opcoes").pressed.connect(_abrir.bind("opcoes"))
	b_principal.get_node("Creditos").pressed.connect(_abrir.bind("creditos"))
	b_principal.get_node("Sair").pressed.connect(func(): get_tree().quit())
	for nome in _paineis:
		_paineis[nome].get_node("Caixa/Coluna/Voltar").pressed.connect(_voltar)
	var op := $UI/Opcoes/Caixa/Coluna
	op.get_node("Qualidade").pressed.connect(_trocar_qualidade)
	op.get_node("Musica/Barra").value = Config.volume_musica * 100.0
	op.get_node("Efeitos/Barra").value = Config.volume_efeitos * 100.0
	op.get_node("Musica/Barra").value_changed.connect(func(v):
		Config.volume_musica = v / 100.0
		Config.aplicar_volumes()
		_atualizar_volumes())
	op.get_node("Efeitos/Barra").value_changed.connect(func(v):
		Config.volume_efeitos = v / 100.0
		Config.aplicar_volumes()
		_atualizar_volumes()
		Som.tocar("espada"))
	_atualizar_qualidade()
	_atualizar_volumes()
	for b in find_children("*", "Button", true, false):
		(b as Button).focus_entered.connect(func(): Som.tocar("menu_mover", 0.0, 0.0))
		(b as Button).pressed.connect(func(): Som.tocar("menu_ok", 0.0, 0.0))
	_voltar()
	# entrada: título desce e a tela clareia
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, 1.2)
	var logo := $UI/Principal/Logo as Control
	logo.modulate.a = 0.0
	create_tween().tween_property(logo, "modulate:a", 1.0, 1.5).set_delay(0.4)


func _process(delta: float) -> void:
	# a câmera balança num arco na frente da arena (o Minotauro sempre à vista)
	_tempo += delta
	var angulo := sin(_tempo * velocidade_camera) * 0.65
	var centro := Vector3(0, 1.2, -0.5)
	_camera.global_position = centro + Vector3(sin(angulo) * raio_camera, altura_camera, cos(angulo) * raio_camera)
	# mira um pouco à esquerda do centro: a arena fica do lado direito da tela,
	# livre do menu
	_camera.look_at(centro - _camera.global_basis.x * 2.6, Vector3.UP)
	var logo := $UI/Principal/Logo as Control
	logo.position.y = 50.0 + sin(Time.get_ticks_msec() * 0.0015) * 5.0
	_rolar_creditos(delta)


## Os créditos sobem sozinhos devagar; se o jogador rolar (roda do mouse,
## setas, arrastar a barra), a rolagem automática espera 3 s e continua dali.
func _rolar_creditos(delta: float) -> void:
	if _rolagem == null or not $UI/Creditos.visible:
		return
	var barra := _rolagem.get_v_scroll_bar()
	var fim := maxf(barra.max_value - barra.page, 0.0)
	if absf(_rolagem.scroll_vertical - _rolagem_pos) > 1.5:
		_rolagem_pausa = 3.0   # o jogador mexeu
		_rolagem_pos = _rolagem.scroll_vertical
	if _rolagem_pausa > 0.0:
		_rolagem_pausa -= delta
		return
	if _rolagem_pos >= fim:
		_rolagem_pausa = 2.5   # chegou no fim: espera e volta ao começo
		_rolagem_pos = 0.0
		create_tween().tween_property(_rolagem, "scroll_vertical", 0, 0.8).set_delay(2.0)
		return
	_rolagem_pos = minf(_rolagem_pos + 38.0 * delta, fim)
	_rolagem.scroll_vertical = int(_rolagem_pos)


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("pausar") or evento.is_action_pressed("ui_cancel"):
		if not _principal.visible:
			_voltar()
			get_viewport().set_input_as_handled()


func _abrir(nome: String) -> void:
	_principal.visible = false
	for n in _paineis:
		_paineis[n].visible = n == nome
	_paineis[nome].get_node("Caixa/Coluna/Voltar").grab_focus()
	if nome == "opcoes":
		_botoes_qualidade[Config.qualidade].grab_focus()
	if nome == "creditos" and _rolagem:
		_rolagem.scroll_vertical = 0
		_rolagem_pos = 0.0
		_rolagem_pausa = 1.2


func _voltar() -> void:
	Config.salvar()
	for n in _paineis:
		_paineis[n].visible = false
	_principal.visible = true
	$UI/Principal/Caixa/Coluna/Jogar.grab_focus()


const NOME_QUALIDADE := {"baixa": "BAIXA (PC fraco / GPU integrada)",
	"media": "MÉDIA (luz das tochas, sem tilt-shift nem antisserrilhado)",
	"alta": "ALTA (tudo ligado)"}


func _trocar_qualidade() -> void:
	_definir_qualidade(Config.proxima_qualidade())


func _definir_qualidade(nivel: String) -> void:
	Config.qualidade = nivel
	Config.aplicar_qualidade(self)
	Toon.reaplicar()
	_atualizar_qualidade()


func _atualizar_qualidade() -> void:
	var b := $UI/Opcoes/Caixa/Coluna/Qualidade as Button
	b.text = ""
	b.tooltip_text = "Qualidade gráfica: %s" % NOME_QUALIDADE[Config.qualidade]
	for nivel in _botoes_qualidade:
		var bq := _botoes_qualidade[nivel] as Button
		bq.button_pressed = nivel == Config.qualidade


func _atualizar_volumes() -> void:
	var op := $UI/Opcoes/Caixa/Coluna
	for nome in _rotulos_volume:
		var v: float = op.get_node(nome + "/Barra").value
		(_rotulos_volume[nome] as Label).text = "%d%%" % roundi(v)


## Moldura escura com borda dourada atrás da coluna do painel (o painel
## "flutuava" solto em cima da arena).
func _moldura(painel: Control) -> void:
	var caixa := painel.get_node("Caixa") as Container
	var col := caixa.get_node("Coluna") as Control
	var fundo := Panel.new()
	fundo.name = "Moldura"
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.06, 0.13, 0.94)
	st.border_color = Color("#e8d8a8")
	st.set_border_width_all(3)
	st.set_corner_radius_all(16)
	st.shadow_color = Color(0, 0, 0, 0.45)
	st.shadow_size = 14
	fundo.add_theme_stylebox_override("panel", st)
	caixa.add_child(fundo)
	caixa.move_child(fundo, 0)
	var ajustar := func():
		fundo.custom_minimum_size = col.size + Vector2(64, 44)
	col.resized.connect(ajustar)
	ajustar.call()


## Créditos numa área com rolagem (o texto era maior que a tela e saía para
## fora). Títulos de seção em dourado.
func _montar_creditos() -> void:
	var col := $UI/Creditos/Caixa/Coluna as VBoxContainer
	var antigo := col.get_node("Texto") as Label
	var rich := RichTextLabel.new()
	rich.name = "Texto"
	rich.bbcode_enabled = true
	rich.fit_content = true
	rich.scroll_active = false
	rich.custom_minimum_size = Vector2(760, 0)
	rich.mouse_filter = Control.MOUSE_FILTER_PASS
	rich.add_theme_font_size_override("normal_font_size", 22)
	rich.add_theme_font_size_override("bold_font_size", 26)
	rich.add_theme_color_override("default_color", Color("#fff3d6"))
	rich.add_theme_color_override("font_outline_color", Color("#2a1d14"))
	rich.add_theme_constant_override("outline_size", 6)
	rich.add_theme_constant_override("line_separation", 6)
	var bb := "[center]"
	for linha in CREDITOS.split("\n"):
		if linha.begins_with("# "):
			bb += "\n[b][color=#ffc94a]%s[/color][/b]\n" % linha.substr(2)
		else:
			bb += linha + "\n"
	rich.text = bb + "\n\n[/center]"
	_rolagem = ScrollContainer.new()
	_rolagem.name = "Rolagem"
	_rolagem.custom_minimum_size = Vector2(800, 430)
	_rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rolagem.follow_focus = false
	col.add_child(_rolagem)
	col.move_child(_rolagem, antigo.get_index())
	col.remove_child(antigo)
	antigo.queue_free()
	_rolagem.add_child(rich)
	# barra de rolagem no estilo dos botões
	var barra := _rolagem.get_v_scroll_bar()
	var trilho := StyleBoxFlat.new()
	trilho.bg_color = Color(1, 1, 1, 0.08)
	trilho.set_corner_radius_all(4)
	trilho.content_margin_left = 4
	trilho.content_margin_right = 4
	var pega := StyleBoxFlat.new()
	pega.bg_color = Color("#e8d8a8")
	pega.set_corner_radius_all(4)
	barra.add_theme_stylebox_override("scroll", trilho)
	barra.add_theme_stylebox_override("grabber", pega)
	var pega2 := pega.duplicate() as StyleBoxFlat
	pega2.bg_color = Color("#ffc94a")
	barra.add_theme_stylebox_override("grabber_highlight", pega2)
	barra.add_theme_stylebox_override("grabber_pressed", pega2)


## Opções reorganizadas em linhas do mesmo tamanho:
##   [ícone]  [ baixa | média | alta ]
##   [ícone]  [ tela cheia ✓/✗ ]
##   [ícone]  [=====barra=====]  80%
##   [ícone]  [=====barra=====] 100%
func _montar_opcoes() -> void:
	var col := $UI/Opcoes/Caixa/Coluna as VBoxContainer
	col.add_theme_constant_override("separation", 18)
	var est := _estilos_opcao()
	# qualidade: 3 botões (1, 2 ou 3 barras); o antigo botão fica escondido
	var velho := col.get_node("Qualidade") as Button
	velho.visible = false
	var linha_q := _linha(col, "LinhaQualidade", "qualidade_alta", velho.get_index())
	var grupo := ButtonGroup.new()
	var caixa_q := HBoxContainer.new()
	caixa_q.add_theme_constant_override("separation", 10)
	caixa_q.custom_minimum_size = Vector2(340, 0)
	linha_q.add_child(caixa_q)
	for nivel in Config.NIVEIS:
		var b := Button.new()
		b.name = "Qualidade_" + nivel
		b.toggle_mode = true
		b.button_group = grupo
		b.custom_minimum_size = Vector2(106, 54)
		b.tooltip_text = "Qualidade gráfica: " + NOME_QUALIDADE[nivel]
		for k in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(k, est[0] if k in ["normal", "hover"] else est[1])
		b.add_theme_stylebox_override("pressed", est[2])
		b.add_theme_stylebox_override("hover_pressed", est[2])
		caixa_q.add_child(b)
		FraseVisual.em_botao(b, ["qualidade_" + nivel], 16.0)
		b.pressed.connect(_definir_qualidade.bind(nivel))
		b.focus_entered.connect(func(): Som.tocar("menu_mover", 0.0, 0.0))
		_botoes_qualidade[nivel] = b
	_rotulo_valor(linha_q, "")
	# tela cheia
	var linha_t := _linha(col, "LinhaTelaCheia", "tela_cheia", linha_q.get_index() + 1)
	_botao_tela_cheia = Button.new()
	_botao_tela_cheia.name = "TelaCheia"
	_botao_tela_cheia.toggle_mode = true
	_botao_tela_cheia.custom_minimum_size = Vector2(340, 54)
	_botao_tela_cheia.tooltip_text = "Tela cheia (liga/desliga)"
	_botao_tela_cheia.add_theme_stylebox_override("normal", est[0])
	_botao_tela_cheia.add_theme_stylebox_override("hover", est[1])
	_botao_tela_cheia.add_theme_stylebox_override("focus", est[1])
	_botao_tela_cheia.add_theme_stylebox_override("pressed", est[2])
	_botao_tela_cheia.add_theme_stylebox_override("hover_pressed", est[2])
	linha_t.add_child(_botao_tela_cheia)
	_rotulo_valor(linha_t, "")
	_botao_tela_cheia.button_pressed = Config.tela_cheia
	FraseVisual.em_botao(_botao_tela_cheia, ["certo" if Config.tela_cheia else "errado"], 15.0)
	_botao_tela_cheia.toggled.connect(func(ligado: bool):
		Config.tela_cheia = ligado
		Config.aplicar_tela_cheia()
		Som.tocar("menu_ok", 0.0, 0.0)
		FraseVisual.em_botao(_botao_tela_cheia, ["certo" if ligado else "errado"], 15.0))
	# volumes: ícone com largura fixa, barra mais grossa e o valor em %
	for nome in ["Musica", "Efeitos"]:
		var linha := col.get_node(nome) as HBoxContainer
		linha.add_theme_constant_override("separation", 16)
		var rot := linha.get_node("Rotulo") as Label
		rot.custom_minimum_size = Vector2(56, 0)
		var barra := linha.get_node("Barra") as HSlider
		barra.custom_minimum_size = Vector2(340, 40)
		_estilizar_barra(barra)
		_rotulos_volume[nome] = _rotulo_valor(linha, "100%")
	var voltar := col.get_node("Voltar") as Button
	voltar.custom_minimum_size.x = 260
	var titulo := col.get_node("Titulo") as Control
	titulo.custom_minimum_size.y = 64


func _linha(col: Control, nome: String, icone: String, indice: int) -> HBoxContainer:
	var linha := HBoxContainer.new()
	linha.name = nome
	linha.add_theme_constant_override("separation", 16)
	col.add_child(linha)
	col.move_child(linha, indice)
	var rot := Label.new()
	rot.custom_minimum_size = Vector2(56, 0)
	linha.add_child(rot)
	FraseVisual.em_rotulo(rot, [icone], 16.0)
	return linha


func _rotulo_valor(linha: Control, texto: String) -> Label:
	var l := Label.new()
	l.text = texto
	l.custom_minimum_size = Vector2(64, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color("#fff3d6"))
	l.add_theme_color_override("font_outline_color", Color("#2a1d14"))
	l.add_theme_constant_override("outline_size", 6)
	linha.add_child(l)
	return l


## [normal, foco, selecionado]
func _estilos_opcao() -> Array:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.06, 0.09, 0.18, 0.95)
	normal.border_color = Color("#8a7d5c")
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(10)
	var foco := normal.duplicate() as StyleBoxFlat
	foco.border_color = Color("#ffc94a")
	foco.set_border_width_all(3)
	var sel := normal.duplicate() as StyleBoxFlat
	sel.bg_color = Color(0.2, 0.17, 0.08, 0.97)
	sel.border_color = Color("#ffc94a")
	sel.set_border_width_all(4)
	return [normal, foco, sel]


func _estilizar_barra(barra: HSlider) -> void:
	var trilho := StyleBoxFlat.new()
	trilho.bg_color = Color(0.02, 0.03, 0.08, 0.9)
	trilho.border_color = Color("#8a7d5c")
	trilho.set_border_width_all(2)
	trilho.set_corner_radius_all(6)
	trilho.content_margin_top = 5
	trilho.content_margin_bottom = 5
	var cheio := StyleBoxFlat.new()
	cheio.bg_color = Color("#ffc94a")
	cheio.set_corner_radius_all(6)
	cheio.content_margin_top = 5
	cheio.content_margin_bottom = 5
	barra.add_theme_stylebox_override("slider", trilho)
	barra.add_theme_stylebox_override("grabber_area", cheio)
	barra.add_theme_stylebox_override("grabber_area_highlight", cheio)
	var pega := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	pega.fill(Color(0, 0, 0, 0))
	for y in 22:
		for x in 22:
			var d := Vector2(x - 10.5, y - 10.5).length()
			if d < 10.5:
				pega.set_pixel(x, y, Color("#2a1d14") if d > 8.0 else Color("#fff3d6"))
	var tex := ImageTexture.create_from_image(pega)
	barra.add_theme_icon_override("grabber", tex)
	barra.add_theme_icon_override("grabber_highlight", tex)


## Troca os textos dos menus por ícones.
func _montar_pictogramas() -> void:
	var col := $UI/Principal/Caixa/Coluna
	FraseVisual.em_botao(col.get_node("Jogar"), ["jogar"], 22.0)
	FraseVisual.em_botao(col.get_node("ComoJogar"), ["ajuda"], 19.0)
	FraseVisual.em_botao(col.get_node("Opcoes"), ["engrenagem"], 19.0)
	FraseVisual.em_botao(col.get_node("Creditos"), ["creditos"], 19.0)
	FraseVisual.em_botao(col.get_node("Sair"), ["sair"], 19.0)
	for nome in _paineis:
		FraseVisual.em_botao(_paineis[nome].get_node("Caixa/Coluna/Voltar"), ["voltar"], 19.0)
	FraseVisual.em_rotulo($UI/Principal/Logo/Linha3, ["teseu", "novelo", "seta", "minotauro"], 16.0)
	FraseVisual.em_rotulo($UI/ComoJogar/Caixa/Coluna/Titulo, ["ajuda"], 28.0)
	FraseVisual.em_rotulo($UI/Creditos/Caixa/Coluna/Titulo, ["creditos"], 28.0)
	FraseVisual.em_rotulo($UI/Opcoes/Caixa/Coluna/Titulo, ["engrenagem"], 28.0)
	FraseVisual.em_rotulo($UI/Opcoes/Caixa/Coluna/Musica/Rotulo, ["musica"], 16.0)
	FraseVisual.em_rotulo($UI/Opcoes/Caixa/Coluna/Efeitos/Rotulo, ["som"], 16.0)
	$UI/Opcoes/Caixa/Coluna/Dica.visible = false
	# "Como jogar": o texto vira um diagrama de frases visuais
	var texto := $UI/ComoJogar/Caixa/Coluna/Texto as Label
	texto.text = ""
	texto.tooltip_text = COMO_JOGAR
	texto.visible = false
	var diagrama := VBoxContainer.new()
	diagrama.name = "Diagrama"
	diagrama.add_theme_constant_override("separation", 6)
	texto.get_parent().add_child(diagrama)
	texto.get_parent().move_child(diagrama, texto.get_index())
	for linha in DIAGRAMA:
		var f := FraseVisual.new()
		f.raio = 19.0
		f.icones = linha
		diagrama.add_child(f)


func _jogar() -> void:
	if _saindo:
		return
	_saindo = true
	Config.salvar()
	Config.mostrar_abertura = true
	Som.tocar("portal")
	Som.musica("", 0.8)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.8)
	await tw.finished
	get_tree().change_scene_to_file(CENA_JOGO)
