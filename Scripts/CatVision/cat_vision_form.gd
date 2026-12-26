class_name CatVisionForm
extends Resource

## What a character turns into for the cat while Q is held.
##
## Until a model is ready the character glows with its aura. Put a scene into
## `model` and it replaces the aura and the ordinary look by itself.

## Used until the character trusts the cat.
@export var aura_color := Color(.25, .5, 1.)
@export var model: PackedScene
@export_group("Trusted")
## After a purr or another friendly turn. Without this the look stays the same.
@export var changes_when_trusted := false
@export var trusted_aura_color := Color(1., .78, .22)
## Empty keeps `model` and only changes the aura.
@export var trusted_model: PackedScene
@export_group("Aura")
@export_range(0., 3., .05) var brightness := 1.
## Beats per second. A threat pulses fast, a calm character slowly.
@export_range(0., 4., .05) var pulse := .4
## Keep the glow around a finished model.
@export var aura_with_model := false

func color_for(trusted: bool) -> Color:
	return trusted_aura_color if trusted and changes_when_trusted else aura_color

func model_for(trusted: bool) -> PackedScene:
	return trusted_model if trusted and changes_when_trusted and trusted_model != null else model
