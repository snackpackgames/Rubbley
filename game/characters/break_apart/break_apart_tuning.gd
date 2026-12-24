class_name BreakApartTuning
extends Resource
## How one body type breaks apart (ADR 0017, #142): the Doomed beat's shake and swell, how
## the face goes, and the burst of chunks, dust and a flash. Lengths in R are shares of the
## body's visual radius. Defaults are Rubbley's rumble. Read-only at runtime.

## How a Floating Face goes: [constant BURN] eats holes in it with a hot rim, and
## [constant POP] grows it as it fades.
enum FaceDissolve {
	BURN,
	POP,
}

@export_group("Beat")
## How long the Doomed beat lasts before the burst, in seconds.
@export_range(0.05, 5.0, 0.01) var beat_s := 0.9
## How far the body shakes at full strength, in R.
@export_range(0.0, 1.0, 0.001) var shake_r := 0.14
## How much the body has swollen by the end of the beat, as a share of its size.
@export_range(0.0, 1.0, 0.001) var swell := 0.15
## How many times a second the shake picks a new offset.
@export_range(1.0, 120.0, 0.1) var shake_rate_hz := 30.0
## How fast the body chases the shake's offset, per second.
@export_range(1.0, 200.0, 0.1) var shake_chase_per_s := 60.0
## The shake's height as a share of its width.
@export_range(0.0, 1.0, 0.01) var shake_vertical_share := 0.3
## The share of the full shake the beat starts at.
@export_range(0.0, 1.0, 0.01) var shake_ramp_from := 0.35
## The least share of the full shake a held break pulses down to.
@export_range(0.0, 1.0, 0.01) var held_pulse_low := 0.8
## How fast a held break pulses, in radians per second.
@export_range(0.0, 60.0, 0.1) var held_pulse_rad_per_s := 7.0

@export_group("Face")
## How far the pupils dart on each axis, from 0 (centred) to 1.
@export_range(0.0, 1.0, 0.01) var pupil_dart_reach := 0.35
## How fast the pupils ease toward each dart, per second.
@export_range(0.0, 100.0, 0.1) var pupil_dart_ease_per_s := 20.0
## How the face goes when the body bursts.
@export var face_dissolve := FaceDissolve.BURN
## How long the face takes to dissolve, in seconds.
@export_range(0.01, 5.0, 0.01) var dissolve_s := 0.3
## How many times its size a popping face grows to.
@export_range(1.0, 5.0, 0.01) var pop_face_grow := 1.6

@export_group("Chunks")
## How many chunks the burst throws.
@export_range(1, 200, 1) var chunk_count := 28
## A chunk's radius, in R.
@export_range(0.01, 1.0, 0.01) var chunk_size_r := 0.18
## The fastest a chunk starts from a body of radius 1, in m/s. It grows with √R.
@export_range(0.0, 100.0, 0.1) var scatter_speed_m_per_s := 8.0
## How long a chunk lasts, in seconds.
@export_range(0.05, 10.0, 0.01) var chunk_lifetime_s := 1.0
## The radius of the ball the chunks start in, in R.
@export_range(0.0, 2.0, 0.01) var emission_radius_r := 0.6
## How wide the chunks spread, in degrees.
@export_range(0.0, 180.0, 1.0) var spread_deg := 180.0
## How flat to the Play Plane the chunks spread, from 0 to 1.
@export_range(0.0, 1.0, 0.01) var flatness := 0.6
## The slowest a chunk starts, as a share of the fastest.
@export_range(0.0, 1.0, 0.01) var start_speed_min := 0.5
## The smallest chunk, as a multiple of the chunk size.
@export_range(0.01, 5.0, 0.01) var chunk_scale_min := 0.6
## The largest chunk, as a multiple of the chunk size.
@export_range(0.01, 5.0, 0.01) var chunk_scale_max := 1.4
## The share of its life after which a chunk shrinks away.
@export_range(0.0, 1.0, 0.01) var shrink_from := 0.6
## The fastest a chunk tumbles either way, in degrees per second.
@export_range(0.0, 3600.0, 1.0) var chunk_tumble_deg_per_s := 360.0

@export_group("Dust")
## How many puffs of dust the burst throws.
@export_range(0, 200, 1) var dust_count := 10
## A puff's full width, in R, before its own scale.
@export_range(0.01, 5.0, 0.01) var dust_size_r := 0.9
## The smallest puff, as a multiple of the dust size.
@export_range(0.01, 5.0, 0.01) var dust_scale_min := 0.8
## The largest puff, as a multiple of the dust size.
@export_range(0.01, 5.0, 0.01) var dust_scale_max := 1.6
## The grey the dust leans toward from the body's colour.
@export var dust_grey := Color(0.85, 0.82, 0.78)
## How far the dust leans toward the grey, from 0 to 1.
@export_range(0.0, 1.0, 0.01) var dust_grey_blend := 0.55
## The dust's speed as a share of the chunks'.
@export_range(0.0, 1.0, 0.01) var dust_speed_share := 0.3
## The share of its full size a puff starts at.
@export_range(0.0, 1.0, 0.01) var dust_scale_from := 0.4
## The dust's opacity when it starts.
@export_range(0.0, 1.0, 0.01) var dust_alpha := 0.7
## The dust's lifetime as a share of the chunks'.
@export_range(0.0, 1.0, 0.01) var dust_lifetime_share := 0.8

@export_group("Flash")
## The flash's colour and opacity when it starts.
@export var flash_color := Color(1.0, 0.95, 0.85, 0.9)
## How many times the body's size the flash grows to.
@export_range(1.0, 5.0, 0.01) var flash_scale := 1.6
## How long the flash lasts, in seconds.
@export_range(0.01, 2.0, 0.01) var flash_s := 0.12
