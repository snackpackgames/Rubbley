class_name FaceAtlas
extends Resource
## A Face Style's packed parts (ADR 0023): the colour and tint-mask atlases, their grid and
## each part's cell. [code]scripts/pack_face_style.py[/code] writes it; never edit it by hand.

## Every part on its own 256 × 256 cell, in sorted part-name order.
@export var color: Texture2D
## Single-channel, on the same grid: white where a part's tint mask is set.
@export var tint: Texture2D
## How many cells across the atlases are.
@export_range(1, 64) var columns := 1
## How many cells down the atlases are.
@export_range(1, 64) var rows := 1
## Each part's cell index, by part name, counted along rows from the top left.
@export var cells: Dictionary[StringName, int] = { }
