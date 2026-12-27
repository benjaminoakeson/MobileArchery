class_name CurrencyData
extends Resource
## One kind of currency, such as an emerald or a gold coin.

@export_range(1, 1000, 1, "or_greater") var value: int = 1
## Its root must be a CurrencyItem.
@export var scene: PackedScene
## Used instead of the scene's own material. Leave empty to keep that one.
@export var material: Material
