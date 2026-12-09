class_name mobiliaRS
extends Resource

@export var id: StringName = &"mobilia"
@export var nome: String = "Mobília"
@export var categoria: StringName = &"geral"
@export var textura: Texture2D
@export var icone: Texture2D
@export var escala: Vector2 = Vector2.ONE
@export_range(0, 100) var chance_ruim: int = 50
@export_range(0, 100) var chance_bom: int = 35
@export_range(0, 100) var chance_excelente: int = 15
@export_enum("Nenhum", "Força", "Defesa", "Vida", "Velocidade", "Sorte", "Cooldown") var atributo_treino: String = "Nenhum"
@export var atributos_treino_adicionais: Array[String] = []
@export var preco_compra: int = 40
@export var preco_venda: int = 20
@export_range(0.0, 2.0, 0.01) var bonus_vida_percentual: float = 0.0
@export_range(0.0, 2.0, 0.01) var bonus_ataque_percentual: float = 0.0
@export_range(0.0, 2.0, 0.01) var bonus_defesa_percentual: float = 0.0
@export_range(0.0, 2.0, 0.01) var bonus_velocidade_percentual: float = 0.0
@export_range(0.0, 0.9, 0.01) var reducao_cooldown_percentual: float = 0.0
@export_range(0.0, 0.1, 0.005) var reducao_cooldown_treino_percentual: float = 0.0

func obter_atributos_treino() -> Array[String]:
	var atributos: Array[String] = []
	if atributo_treino != "Nenhum":
		atributos.append(atributo_treino)
	for atributo in atributos_treino_adicionais:
		if atributo != "Nenhum" and not atributos.has(atributo):
			atributos.append(atributo)
	return atributos
