@tool
class_name ItemData
extends Resource

## Data-driven definition of an in-game item.
## Can be placed as a .tres file in res://resources/items/
## and is automatically detected by InventoryManager at runtime.

enum Category {
	GENERAL = 0,     ## General items
	CONSUMABLE = 1,  ## Food, drinks, snacks (e.g. apple, fish)
	KEY_ITEM = 2,    ## Key items & quest items
	CURRENCY = 3,    ## Currencies (e.g. battery, coins)
	TOOL = 4,        ## Tools & equipment (e.g. lantern, fishing rod)
	COLLECTIBLE = 5  ## Collectibles & treasures
}

@export_group("Basic Info")
@export var id: String = ""              ## Unique ID (e.g. "apple"). If empty, the filename is used!
@export var name: String = ""            ## Display name (e.g. "Juicy Apple")
@export_multiline var description: String = "" ## Description for inventory detail view
@export var icon: Texture2D              ## 2D icon for slots and HUD
@export var model_scene: PackedScene     ## 3D model (GLB/TSCN) for 3D inventory preview & world drop

@export_group("Properties")
@export var category: Category = Category.GENERAL
@export var max_stack: int = 99          ## Maximum stack size
@export var is_currency: bool = false    ## Whether this item counts as energy/currency
@export var currency_attribute: String = "energy" ## Which manager attribute should be synchronized
@export var value: int = 1               ## Coin or trade value
@export var can_drop: bool = true        ## Whether the item can be dropped

@export_group("Audio & Feedback")
@export var sound_pickup: AudioStream    ## Optional custom pickup sound

func get_category_name() -> String:
	match category:
		Category.CONSUMABLE:
			return "Consumable"
		Category.KEY_ITEM:
			return "Key Item"
		Category.CURRENCY:
			return "Currency"
		Category.TOOL:
			return "Tool"
		Category.COLLECTIBLE:
			return "Collectible"
		_:
			return "Item"
