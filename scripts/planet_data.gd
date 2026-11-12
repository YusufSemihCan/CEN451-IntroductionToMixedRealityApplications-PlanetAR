class_name PlanetData
extends RefCounted
## Static data for every body in the AR solar system.
##
## Two kinds of numbers live here:
##   * DISPLAY values (radius_m, orbit_m, spin_s) – compressed so the whole system fits on a table.
##     Real distances would put Neptune 3.5 km away if Earth were 1 cm wide.
##   * REAL values (diameter_km, distance, day, year, …) – NASA planetary fact sheet figures shown
##     in the info panel when a planet is tapped.
## Orbital periods keep their REAL ratios (period_years), so Mercury really laps Neptune ~680 times.
## Spin direction comes from the axial tilt: Venus (177°) and Uranus (98°) are tilted past 90°,
## so a normal spin about their flipped axis looks retrograde – exactly how NASA defines it.

const BODIES: Array[Dictionary] = [
	{
		"name": "Sun", "texture": "res://textures/2k_sun.jpg", "emissive": true,
		"radius_m": 0.070, "orbit_m": 0.0, "period_years": 0.0, "spin_s": 25.0, "tilt_deg": 7.25,
		"color": Color(1.0, 0.72, 0.25),
		"facts": {
			"Type": "G-type main-sequence star",
			"Diameter": "1,392,700 km (109 × Earth)",
			"Surface temperature": "≈ 5,500 °C",
			"Rotation": "≈ 25 days (at equator)",
			"Mass": "99.86 % of the Solar System",
		},
		"blurb": "The Sun's gravity holds every planet in orbit. In this app it is also the light source: an OmniLight3D at its centre lights the day side of each planet.",
	},
	{
		"name": "Mercury", "texture": "res://textures/2k_mercury.jpg",
		"radius_m": 0.010, "orbit_m": 0.16, "period_years": 0.241, "spin_s": 30.0, "tilt_deg": 0.03,
		"color": Color(0.62, 0.6, 0.58),
		"facts": {
			"Diameter": "4,879 km", "Distance from Sun": "57.9 million km (0.39 AU)",
			"Day (rotation)": "58.6 Earth days", "Year": "88 Earth days", "Moons": "0", "Mean temperature": "167 °C",
		},
		"blurb": "The smallest planet and the closest to the Sun. It has almost no atmosphere, so temperatures swing from 430 °C by day to −180 °C at night.",
	},
	{
		"name": "Venus", "texture": "res://textures/2k_venus_atmosphere.jpg",
		"radius_m": 0.017, "orbit_m": 0.22, "period_years": 0.615, "spin_s": 30.0, "tilt_deg": 177.4,
		"color": Color(0.9, 0.78, 0.5),
		"facts": {
			"Diameter": "12,104 km", "Distance from Sun": "108.2 million km (0.72 AU)",
			"Day (rotation)": "243 Earth days (retrograde)", "Year": "224.7 Earth days", "Moons": "0", "Mean temperature": "464 °C",
		},
		"blurb": "The hottest planet: a thick CO₂ atmosphere traps heat. Venus spins backwards, so the Sun rises in the west.",
	},
	{
		"name": "Earth", "texture": "res://textures/2k_earth_daymap.jpg",
		"radius_m": 0.018, "orbit_m": 0.29, "period_years": 1.0, "spin_s": 4.0, "tilt_deg": 23.44,
		"color": Color(0.3, 0.5, 0.9), "moon": true,
		# Extra maps used by the single-planet view (PlanetView).
		"night_texture": "res://textures/2k_earth_nightmap.jpg",
		"clouds_texture": "res://textures/2k_earth_clouds.jpg",
		"facts": {
			"Diameter": "12,756 km", "Distance from Sun": "149.6 million km (1 AU)",
			"Day (rotation)": "23.9 hours", "Year": "365.25 days", "Moons": "1", "Mean temperature": "15 °C",
		},
		"blurb": "Our home – the only known world with liquid surface water and life. Its 23.4° tilt causes the seasons; watch the tilted axis stay fixed as it orbits.",
	},
	{
		"name": "Mars", "texture": "res://textures/2k_mars.jpg",
		"radius_m": 0.013, "orbit_m": 0.36, "period_years": 1.881, "spin_s": 4.1, "tilt_deg": 25.19,
		"color": Color(0.85, 0.42, 0.25),
		"facts": {
			"Diameter": "6,792 km", "Distance from Sun": "228 million km (1.52 AU)",
			"Day (rotation)": "24.6 hours", "Year": "687 Earth days", "Moons": "2 (Phobos, Deimos)", "Mean temperature": "−65 °C",
		},
		"blurb": "The Red Planet. Iron oxide dust colours its surface, and it hosts Olympus Mons, the tallest volcano in the Solar System.",
	},
	{
		"name": "Jupiter", "texture": "res://textures/2k_jupiter.jpg",
		"radius_m": 0.045, "orbit_m": 0.50, "period_years": 11.86, "spin_s": 2.5, "tilt_deg": 3.13,
		"color": Color(0.85, 0.72, 0.55),
		"facts": {
			"Diameter": "142,984 km", "Distance from Sun": "778.5 million km (5.2 AU)",
			"Day (rotation)": "9.9 hours", "Year": "11.9 Earth years", "Moons": "95+", "Mean temperature": "−110 °C",
		},
		"blurb": "The largest planet – more than twice the mass of all the others combined. The Great Red Spot is a storm wider than Earth.",
	},
	{
		"name": "Saturn", "texture": "res://textures/2k_saturn.jpg", "rings": "res://textures/2k_saturn_ring_alpha.png",
		"radius_m": 0.038, "orbit_m": 0.64, "period_years": 29.46, "spin_s": 2.7, "tilt_deg": 26.73,
		"color": Color(0.9, 0.82, 0.6),
		"facts": {
			"Diameter": "120,536 km", "Distance from Sun": "1.43 billion km (9.5 AU)",
			"Day (rotation)": "10.7 hours", "Year": "29.4 Earth years", "Moons": "270+", "Mean temperature": "−140 °C",
		},
		"blurb": "Famous for its rings of ice and rock, which are hundreds of thousands of km wide but mostly only about 10 m thick.",
	},
	{
		"name": "Uranus", "texture": "res://textures/2k_uranus.jpg",
		"radius_m": 0.026, "orbit_m": 0.76, "period_years": 84.01, "spin_s": 3.5, "tilt_deg": 97.77,
		"color": Color(0.6, 0.85, 0.9),
		"facts": {
			"Diameter": "51,118 km", "Distance from Sun": "2.87 billion km (19.2 AU)",
			"Day (rotation)": "17.2 hours (retrograde)", "Year": "84 Earth years", "Moons": "28+", "Mean temperature": "−195 °C",
		},
		"blurb": "An ice giant that rolls around the Sun on its side (≈ 98° tilt), probably after an ancient collision.",
	},
	{
		"name": "Neptune", "texture": "res://textures/2k_neptune.jpg",
		"radius_m": 0.025, "orbit_m": 0.87, "period_years": 164.8, "spin_s": 3.3, "tilt_deg": 28.32,
		"color": Color(0.3, 0.45, 0.95),
		"facts": {
			"Diameter": "49,528 km", "Distance from Sun": "4.5 billion km (30.1 AU)",
			"Day (rotation)": "16.1 hours", "Year": "164.8 Earth years", "Moons": "16", "Mean temperature": "−200 °C",
		},
		"blurb": "The windiest planet, with supersonic winds over 2,000 km/h. It has completed only one orbit since its discovery in 1846.",
	},
]

## Earth's Moon (child of Earth, display values only).
const MOON: Dictionary = {
	"texture": "res://textures/2k_moon.jpg", "radius_m": 0.005, "orbit_m": 0.032, "period_days": 27.3,
}
