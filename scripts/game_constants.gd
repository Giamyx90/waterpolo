class_name GameConstants
extends RefCounted

# Campo olimpico 3D (metri: x in [-13, 13], z in [-8, 8])
const POOL_HALF_W: float = 13.0
const POOL_HALF_H: float = 8.0
const POOL_LEFT: float = -13.0
const POOL_RIGHT: float = 13.0
const POOL_TOP: float = -8.0
const POOL_BOTTOM: float = 8.0
const POOL_CENTER: Vector3 = Vector3(0.0, 0.0, 0.0)
const POOL_DEPTH: float = 2.1

# Distanze regolamentari calibrate per favorire veri Tiri Liberi oltre i 5m!
const TWO_M_DIST: float = 2.0
const FIVE_M_DIST: float = 4.6

# Porte
const GOAL_HALF_W: float = 2.35
const GOAL_HEIGHT: float = 1.45
const GOAL_DEPTH: float = 1.25

# Fisica base (metri / secondi)
const PLAYER_RADIUS: float = 0.56
const BALL_RADIUS: float = 0.165
const SWIMMER_Y: float = -0.82 # Stile libero/dorso ALTO: testa, spalle e braccia ben fuori dall'acqua!

# Regole reali pallanuoto
const TOTAL_QUARTERS: int = 4
const QUARTER_DURATION: float = 45.0
const SHOT_CLOCK_DURATION: float = 30.0
const EXCLUSION_DURATION: float = 20.0
const MAX_PERSONAL_FOULS: int = 3
const OFFSIDE_2M_GRACE: float = 2.4

# Pozzetti espulsione REALI World Aquatics:
# IN ACQUA nello spazio tra il delimitatore di corsia (z=-8.0) e il bordo piscina (z=-10.0)!
const BLUE_EXCL_POS: Vector3 = Vector3(-11.8, 0.0, -9.0)
const RED_EXCL_POS: Vector3 = Vector3(11.8, 0.0, -9.0)

# Dimensioni reali della vasca olimpica esterna (piu' grande del campo di gioco!)
const BASIN_HALF_W: float = 16.0
const BASIN_HALF_H: float = 10.0

# Colori tema
const BLUE_MAIN: Color = Color(0.09, 0.52, 0.96)
const BLUE_GLOW: Color = Color(0.32, 0.88, 1.0)
const RED_MAIN: Color = Color(0.92, 0.20, 0.20)
const RED_GLOW: Color = Color(1.0, 0.56, 0.25)
const GOLD: Color = Color(1.0, 0.86, 0.24)

const DIFFICULTIES := [
	{"name": "FACILE", "speed": 0.80, "aggro": 0.65, "special_rate": 0.35},
	{"name": "NORMALE", "speed": 0.96, "aggro": 0.85, "special_rate": 0.65},
	{"name": "CAMPIONE", "speed": 1.12, "aggro": 1.00, "special_rate": 0.95},
]

# Tutte le principali Nazionali mondiali di pallanuoto
const NATIONAL_TEAMS := [
	{"code": "ITA", "name": "ITALIA", "primary": Color(0.04, 0.42, 0.96), "accent": Color(0.97, 0.98, 1.0), "flag": [Color(0.0, 0.57, 0.27), Color(0.98, 0.98, 0.98), Color(0.81, 0.17, 0.21)], "anthem": "IT"},
	{"code": "HUN", "name": "UNGHERIA", "primary": Color(0.82, 0.14, 0.17), "accent": Color(0.22, 0.56, 0.28), "flag": [Color(0.81, 0.17, 0.21), Color(0.98, 0.98, 0.98), Color(0.26, 0.44, 0.28)], "anthem": "EU"},
	{"code": "ESP", "name": "SPAGNA", "primary": Color(0.85, 0.12, 0.15), "accent": Color(0.98, 0.78, 0.12), "flag": [Color(0.77, 0.06, 0.12), Color(0.98, 0.78, 0.12), Color(0.77, 0.06, 0.12)], "anthem": "EU"},
	{"code": "SRB", "name": "SERBIA", "primary": Color(0.72, 0.10, 0.18), "accent": Color(0.10, 0.24, 0.56), "flag": [Color(0.77, 0.13, 0.18), Color(0.05, 0.25, 0.49), Color(0.98, 0.98, 0.98)], "anthem": "SL"},
	{"code": "CRO", "name": "CROAZIA", "primary": Color(0.95, 0.96, 0.98), "accent": Color(0.88, 0.12, 0.16), "flag": [Color(0.90, 0.12, 0.16), Color(0.98, 0.98, 0.98), Color(0.09, 0.24, 0.62)], "anthem": "SL"},
	{"code": "GRE", "name": "GRECIA", "primary": Color(0.05, 0.37, 0.69), "accent": Color(0.97, 0.98, 1.0), "flag": [Color(0.05, 0.37, 0.69), Color(0.98, 0.98, 0.98), Color(0.05, 0.37, 0.69)], "anthem": "EU"},
	{"code": "MNE", "name": "MONTENEGRO", "primary": Color(0.78, 0.06, 0.18), "accent": Color(0.96, 0.78, 0.20), "flag": [Color(0.78, 0.06, 0.18), Color(0.96, 0.78, 0.20), Color(0.78, 0.06, 0.18)], "anthem": "SL"},
	{"code": "USA", "name": "STATI UNITI", "primary": Color(0.04, 0.19, 0.42), "accent": Color(0.82, 0.12, 0.18), "flag": [Color(0.04, 0.19, 0.42), Color(0.98, 0.98, 0.98), Color(0.72, 0.10, 0.18)], "anthem": "US"},
	{"code": "FRA", "name": "FRANCIA", "primary": Color(0.0, 0.16, 0.40), "accent": Color(0.90, 0.16, 0.20), "flag": [Color(0.0, 0.15, 0.33), Color(0.98, 0.98, 0.98), Color(0.85, 0.16, 0.22)], "anthem": "EU"},
	{"code": "NED", "name": "OLANDA", "primary": Color(0.95, 0.42, 0.10), "accent": Color(0.98, 0.98, 1.0), "flag": [Color(0.72, 0.10, 0.18), Color(0.98, 0.98, 0.98), Color(0.13, 0.28, 0.56)], "anthem": "EU"},
	{"code": "GER", "name": "GERMANIA", "primary": Color(0.14, 0.14, 0.17), "accent": Color(0.98, 0.80, 0.14), "flag": [Color(0.10, 0.10, 0.12), Color(0.82, 0.12, 0.16), Color(0.98, 0.80, 0.12)], "anthem": "EU"},
	{"code": "AUS", "name": "AUSTRALIA", "primary": Color(0.98, 0.78, 0.08), "accent": Color(0.04, 0.48, 0.24), "flag": [Color(0.0, 0.16, 0.48), Color(0.98, 0.98, 0.98), Color(0.82, 0.12, 0.18)], "anthem": "US"},
	{"code": "JPN", "name": "GIAPPONE", "primary": Color(0.04, 0.24, 0.66), "accent": Color(0.86, 0.10, 0.16), "flag": [Color(0.98, 0.98, 0.98), Color(0.78, 0.06, 0.18), Color(0.98, 0.98, 0.98)], "anthem": "JP"},
	{"code": "BRA", "name": "BRASILE", "primary": Color(0.98, 0.84, 0.08), "accent": Color(0.0, 0.56, 0.24), "flag": [Color(0.0, 0.58, 0.26), Color(0.98, 0.84, 0.08), Color(0.0, 0.58, 0.26)], "anthem": "US"},
	{"code": "CAN", "name": "CANADA", "primary": Color(0.85, 0.06, 0.15), "accent": Color(0.98, 0.98, 1.0), "flag": [Color(0.85, 0.06, 0.15), Color(0.98, 0.98, 0.98), Color(0.85, 0.06, 0.15)], "anthem": "US"},
	{"code": "CHN", "name": "CINA", "primary": Color(0.86, 0.14, 0.08), "accent": Color(0.98, 0.84, 0.12), "flag": [Color(0.86, 0.14, 0.08), Color(0.98, 0.84, 0.12), Color(0.86, 0.14, 0.08)], "anthem": "JP"},
]
