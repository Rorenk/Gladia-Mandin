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
@export_enum("Nenhum", "Força", "Defesa", "Vida", "Velocidade") var atributo_treino: String = "Nenhum"
