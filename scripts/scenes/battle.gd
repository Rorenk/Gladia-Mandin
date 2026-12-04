extends Node2D

const RECOMPENSA_VITORIA := 100
@onready var tela_derrota: CanvasLayer = $TelaDerrota
var batalha_encerrada := false

const FONTE_ANUNCIO: Font = preload("res://assets/sprites/effects/fonteff.png")
const SHEET_FUMIGA: Texture2D = preload("res://assets/sprites/creatures/fumiga.png")    
const FUMIGA_LARGURA := 64
const FUMIGA_ALTURA := 64
const FUMIGA_INDICE := 0
const time_player : int = 2
const time_cpu : int = 3
const MAPAS := {
	"floresta": preload("res://scenes/forest_map.tscn"),
	"gelo": preload("res://scenes/ice_map.tscn"),
	"halloween": preload("res://scenes/halloween_map.tscn"),
}
const CENA_EVOLUCAO := preload("res://scenes/evolution_screen.tscn")

func _ready() -> void:
	var chave: String = MAPAS.keys().pick_random()
	var mapa: MapaBase = MAPAS[chave].instantiate()
	add_child(mapa)
	move_child(mapa, 0)
	await get_tree().physics_frame

	$CreaturePlayerUm.global_position = mapa.spawn_player.global_position
	$CreatureCpuUm.global_position = mapa.spawn_cpu.global_position

	$CreaturePlayerUm._carregar_creature_data(GameState.creature_escolhida.duplicate(true))
	var dados_adversario: CreatureResource = GameState.obter_adversario_campanha() if GameState.campanha_ativa else null
	if dados_adversario == null:
		dados_adversario = _sortear_creature_cpu()
	$CreatureCpuUm._carregar_creature_data(dados_adversario.duplicate(true))
	$CreaturePlayerUm.alvo = $CreatureCpuUm
	$CreatureCpuUm.alvo = $CreaturePlayerUm
	$CreaturePlayerUm.definir_time(time_player, [time_cpu])
	$CreatureCpuUm.definir_time(time_cpu, [time_player])

	$CreaturePlayerUm.creature_defeated.connect(_on_creature_defeated)
	$CreatureCpuUm.creature_defeated.connect(_on_creature_defeated)

	$Camera2D.definir_mapa(mapa.limites)
	$Camera2D.definir_alvos([$CreaturePlayerUm, $CreatureCpuUm])

	var anuncio := AnuncioCreature.new()
	anuncio.fonte = FONTE_ANUNCIO
	anuncio.y_jogador = 0.7
	anuncio.y_inimigo = 0.1
	add_child(anuncio)  
	await _intro(mapa, anuncio)

func _intro(mapa: MapaBase, anuncio: AnuncioCreature) -> void:
	var cam: Camera2D = $Camera2D
	var player: CreatureBattleTemplate = $CreaturePlayerUm
	var cpu: CreatureBattleTemplate = $CreatureCpuUm
	var centro: Vector2 = mapa.limites.get_center()
	var dados: CreatureResource = player.creature_dados
	var dados_cpu: CreatureResource = cpu.creature_dados
	var textura: Texture2D = _textura_creature(dados)
	var textura_cpu: Texture2D = _textura_creature(dados_cpu)

	for c in [player, cpu]:
		c.visible = false
		c.process_mode = Node.PROCESS_MODE_DISABLED

	cam.modo_manual = true
	cam.global_position = centro
	cam.zoom = Vector2(cam.zoom_min, cam.zoom_min)
	var zoom_foco: float = cam.zoom_min * 1.4

	await get_tree().create_timer(0.6, false).timeout
	await cam.focar(player.global_position, zoom_foco, 0.9)
	await _spawnar(player)
	anuncio.mostrar(dados.creature_name, textura, true)

	await cam.focar(cpu.global_position, zoom_foco, 0.9)
	await _spawnar(cpu)
	anuncio.mostrar(dados_cpu.creature_name, textura_cpu, false)
	await get_tree().create_timer(1.4, false).timeout

	await cam.focar(centro, cam.zoom_min, 0.9)
	var sprite_fumiga := _frame_do_sheet(SHEET_FUMIGA, FUMIGA_LARGURA, FUMIGA_ALTURA, FUMIGA_INDICE)
	await anuncio.mostrar_ready_fight(sprite_fumiga)
	cam.liberar()
	for c in [player, cpu]:
		c.process_mode = Node.PROCESS_MODE_INHERIT

func _on_creature_defeated(criatura: CreatureBattleTemplate) -> void:
	if batalha_encerrada:
		return
	batalha_encerrada = true

	var perdedor: CreatureBattleTemplate = criatura
	var vencedor: CreatureBattleTemplate = $CreatureCpuUm if criatura == $CreaturePlayerUm else $CreaturePlayerUm
	_parar_criaturas()
	vencedor.anim_vitoria()

	if criatura == $CreaturePlayerUm:
		_derrota()
	else:
		_vitoria()

func _parar_criaturas() -> void:
	for c in [$CreaturePlayerUm, $CreatureCpuUm]:
		c.alvo = null          # para de atacar e de andar
		c.velocity = Vector2.ZERO
		# NÃO desativar o process_mode: senão a animação para junto

func _vitoria() -> void:
	GameState.adicionar_dinheiro(RECOMPENSA_VITORIA)
	LojaGlobal.sortear_loja()
	_mostrar_mensagem("VITORIA", Color(1.0, 0.85, 0.2))
	await get_tree().create_timer(7.0, false).timeout
	if GameState.campanha_ativa:
		GameState.registrar_vitoria_campanha()
		var destino := "ending" if GameState.batalhas_concluidas >= GameState.TOTAL_BATALHAS_CAMPANHA else "house"
		GameState.abrir_mapa_campanha(destino)
	else:
		get_tree().change_scene_to_file("res://scenes/loja_scenes/loja_mandinhos.tscn")

func _derrota() -> void:
	_mostrar_mensagem("DERROTA", Color(0.9, 0.2, 0.2))
	await get_tree().create_timer(7.0, false).timeout
	GameState.resetar()
	LojaGlobal.sortear_loja()   # nova partida: novas cartas e compras liberadas
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _mostrar_mensagem(texto: String, cor: Color) -> void:
	var camada := CanvasLayer.new()
	camada.layer = 20
	add_child(camada)

	var label := Label.new()
	label.text = texto
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONTE_ANUNCIO)   
	label.add_theme_font_size_override("font_size", 29)
	label.add_theme_color_override("font_color", cor)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	camada.add_child(label)

	# aparece com um fade rápido
	label.modulate.a = 0.0
	create_tween().tween_property(label, "modulate:a", 1.0, 0.4)

func _spawnar(c: Node2D) -> void:
	var escala_original: Vector2 = c.scale
	c.scale = Vector2.ZERO
	c.visible = true
	var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "scale", escala_original, 0.5)
	await t.finished

func _textura_creature(dados: CreatureResource) -> Texture2D:
	var frames: SpriteFrames = dados.creature_sprite_sheet
	if frames == null:
		return null
	var anim: StringName = &"idle"
	if not frames.has_animation(anim):
		var nomes := frames.get_animation_names()
		if nomes.is_empty():
			return null
		anim = nomes[0]
	return frames.get_frame_texture(anim, 0)

func _frame_do_sheet(sheet: Texture2D, largura: int, altura: int, indice: int) -> Texture2D:
	if sheet == null:
		return null
	var colunas := maxi(1, sheet.get_width() / largura)
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(
		(indice % colunas) * largura,
		floori(float(indice) / colunas) * altura,
		largura,
		altura
	)
	return atlas

func _sortear_creature_cpu() -> CreatureResource:
	var escolhida: CreatureResource = GameState.creature_escolhida
	var candidatas: Array[CreatureResource] = []

	for arquivo in DirAccess.get_files_at("res://resources/creatures/"):
		if not arquivo.ends_with(".tres"):
			continue
		var c: CreatureResource = load("res://resources/creatures/" + arquivo)
		if c.creature_name == escolhida.creature_name:
			continue
		if c.creature_form != escolhida.creature_form:
			continue
		candidatas.append(c)

	if candidatas.is_empty():
		return escolhida

	var sem_repetir: Array[CreatureResource] = []
	for c in candidatas:
		if c.creature_name != GameState.ultimo_adversario:
			sem_repetir.append(c)
	if not sem_repetir.is_empty():
		candidatas = sem_repetir

	var sorteada: CreatureResource = candidatas.pick_random()
	GameState.ultimo_adversario = sorteada.creature_name
	return sorteada

# ===================== TRAILER (apague este bloco para remover) =====================
var _trocando := false

func _trailer_ligar() -> void:
	for c in [$CreaturePlayerUm, $CreatureCpuUm]:
		if not c.creature_dados.hp_changed.is_connected(_trailer_on_hit):
			c.creature_dados.hp_changed.connect(_trailer_on_hit)

func _trailer_on_hit() -> void:
	if _trocando:
		return
	_trocando = true
	await get_tree().create_timer(0.2).timeout   # Breve delay do golpe acertar antes do corte
	_trailer_trocar()

func _trailer_trocar() -> void:
	get_tree().change_scene_to_packed(CENA_EVOLUCAO)
# =================== FIM DO TRAILER ===================
