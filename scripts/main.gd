extends Node2D
## Entry scene for Mining.


func _ready() -> void:
	Events.subscribe(&"game_started", _on_game_started)
	Events.publish(&"game_started")


func _on_game_started() -> void:
	print("Mining started")
