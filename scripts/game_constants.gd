class_name GameConstants
extends RefCounted

const VIEW_W: float = 1280.0
const VIEW_H: float = 720.0

# Piscina (area di gioco regolamentare scalata)
const POOL_RECT: Rect2 = Rect2(96.0, 128.0, 1088.0, 520.0)
const POOL_LEFT: float = 96.0
const POOL_RIGHT: float = 1184.0
const POOL_TOP: float = 128.0
const POOL_BOTTOM: float = 648.0
const POOL_CENTER: Vector2 = Vector2(640.0, 388.0)

# Distanze regolamentari pallanuoto (2m rossa, 5m/6m gialla)
const TWO_M_DIST: float = 87.0
const FIVE_M_DIST: float = 218.0

# Porte
const GOAL_HEIGHT: float = 180.0
const GOAL_TOP: float = 388.0 - 90.0
const GOAL_BOTTOM: float = 388.0 + 90.0
const GOAL_DEPTH: float = 54.0

# Pozzetti espulsioni (bordi vasca superiori)
const BLUE_EXCLUSION_BOX: Rect2 = Rect2(118.0, 92.0, 120.0, 32.0)
const RED_EXCLUSION_BOX: Rect2 = Rect2(1042.0, 92.0, 120.0, 32.0)

# Fisica base
const PLAYER_RADIUS: float = 20.0
const BALL_RADIUS: float = 13.0

# Regole reali pallanuoto (durate adattate a ritmo arcade fluido)
const TOTAL_QUARTERS: int = 4
const QUARTER_DURATION: float = 45.0     # 4 x 45s = 3:00 totali
const SHOT_CLOCK_DURATION: float = 30.0  # 30s regolamentari per l'attacco
const EXCLUSION_DURATION: float = 20.0   # 20s espulsione temporanea (superiorita' numerica)
const MAX_PERSONAL_FOULS: int = 3        # Alla 3a espulsione -> fuori per la partita
const OFFSIDE_2M_GRACE: float = 2.2      # Tolleranza prima del fischio 2 metri

# Colori tema
const BLUE_MAIN: Color = Color(0.11, 0.56, 0.98)
const BLUE_GLOW: Color = Color(0.32, 0.88, 1.0)
const RED_MAIN: Color = Color(0.95, 0.24, 0.24)
const RED_GLOW: Color = Color(1.0, 0.56, 0.25)
const GOLD: Color = Color(1.0, 0.86, 0.24)

# Difficolta: [nome, velocita_ai, reazione_ai, aggro, special_rate, foul_rate]
const DIFFICULTIES := [
	{"name": "FACILE", "speed": 0.80, "react": 0.45, "aggro": 0.65, "special_rate": 0.35, "foul_rate": 0.45},
	{"name": "NORMALE", "speed": 0.95, "react": 0.72, "aggro": 0.85, "special_rate": 0.65, "foul_rate": 0.65},
	{"name": "CAMPIONE", "speed": 1.12, "react": 0.96, "aggro": 1.0, "special_rate": 0.95, "foul_rate": 0.85},
]
