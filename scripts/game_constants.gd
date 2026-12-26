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
const BALL_RADIUS: float = 0.27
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
