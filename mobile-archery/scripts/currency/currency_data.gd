class_name CurrencyData
extends Resource
## One kind of currency, such as an emerald or a gold coin.

@export_range(1, 1000, 1, "or_greater") var value: int = 1
## Its root must be a CurrencyItem.
@export var scene: PackedScene
## Used instead of the scene's own material. Leave empty to keep that one.
@export var material: Material
## Compared to other currencies.
@export_range(0.1, 10.0, 0.05, "or_greater") var size: float = 1.0
## Time it flies freely after it is thrown, before it can be collected.
@export_range(0.05, 10.0, 0.05, "suffix:s") var free_time: float = 0.35
## Pieces made ahead of time. More are added if they run out.
@export_range(0, 64) var pool_size: int = 3
