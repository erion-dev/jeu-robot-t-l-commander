--!strict
-- Mouvements des bras armés : comment chaque arme se porte, s'arme pour un lancer et frappe. Trois coups par arme, dans
-- l'ordre de la série. Calcul pur, testé hors de Roblox.
-- Vecteurs vus du robot : X vers le côté du bras, Y en haut, Z droit devant ; `Main` depuis le centre de la racine. Un robot
-- détruit se porte à deux pinces (voir COUPS.Epave).

local Armes = require(script.Parent.Armes)

-- `Fil` : où regarde le tranchant (vers le bas si rien n'est dit).
export type Pose = { Main: Vector3, Dir: Vector3, Fil: Vector3 }
-- `T` : part de la durée du mouvement. `Vif` : y arrive en accélérant ; `Suite` : y arrive en freinant.
type Cle = { T: number, Main: Vector3, Dir: Vector3, Fil: Vector3?, Vif: boolean?, Suite: boolean? }
-- `Bond` : hauteur sautée avant de toucher. `Tour` : le corps fait un tour complet. `Appui` : s'accroupit après avoir touché.
export type Coup = { Cles: { Cle }, Bond: number?, Tour: boolean?, Appui: number? }

local Gestes = {}

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local BAS = v(0, -1, 0)

local function contact(genre: string): number
	return Armes.Liste[genre].Contact / Armes.Liste[genre].Duree
end
local E, M, H, P, C = contact("Epee"), contact("Marteau"), contact("Hache"), contact("Patte"), contact("Epave")

local COUPS: { [string]: { Coup } } = {
	Epee = {
		{ -- taille descendante
			Cles = {
				{ T = 0.15, Main = v(3.6, 4.8, 2.4), Dir = v(0.6, 0.75, -0.35), Fil = v(-0.3, 0.2, 1) },
				{ T = E, Main = v(1.4, 2.4, 7), Dir = v(0.1, 0.05, 1), Fil = v(-0.7, -0.7, 0), Vif = true },
				{ T = 0.5, Main = v(-2.4, 0.4, 5.2), Dir = v(-0.9, -0.4, 0.25), Fil = v(-0.2, -0.4, -1), Suite = true },
			},
		},
		{ -- revers qui remonte
			Cles = {
				{ T = 0.15, Main = v(-2.8, 0.4, 4.6), Dir = v(-0.95, -0.35, -0.1), Fil = v(-0.1, 0.2, 1) },
				{ T = E, Main = v(0.6, 2.2, 7), Dir = v(-0.1, 0.05, 1), Fil = v(0.8, 0.6, 0), Vif = true },
				{ T = 0.5, Main = v(4.6, 4.4, 3.4), Dir = v(0.85, 0.55, 0), Fil = v(0, 0.6, -0.8), Suite = true },
			},
		},
		{ -- grande fauche : le croissant de plasma part d'ici
			Cles = {
				{ T = 0.16, Main = v(5.4, 2.4, 1.2), Dir = v(0.75, 0.05, -0.7), Fil = v(0.6, 0, 0.8) },
				{ T = E, Main = v(1.2, 2.2, 7.4), Dir = v(0.15, 0, 1), Fil = v(-1, 0, 0), Vif = true },
				{ T = 0.52, Main = v(-3, 2, 4.8), Dir = v(-1, 0.05, -0.15), Fil = v(0.1, 0, -1), Suite = true },
			},
			Bond = 1.3,
		},
	},
	Marteau = {
		{ -- par-dessus l'épaule
			Cles = {
				{ T = 0.22, Main = v(2, 4.9, 2.4), Dir = v(0.1, 0.7, -0.7) },
				{ T = 0.28, Main = v(2, 5, 2.4), Dir = v(0.1, 0.65, -0.75) },
				{ T = M, Main = v(1, 0.4, 5.4), Dir = v(-0.05, -0.55, 0.83), Vif = true },
				{ T = 0.6, Main = v(1, 0.3, 5.4), Dir = v(-0.05, -0.55, 0.83), Suite = true },
			},
			Appui = 0.8,
		},
		{ -- par l'autre épaule
			Cles = {
				{ T = 0.22, Main = v(-1.2, 4.9, 3), Dir = v(-0.45, 0.7, -0.55) },
				{ T = 0.28, Main = v(-1.3, 5, 3), Dir = v(-0.45, 0.65, -0.6) },
				{ T = M, Main = v(1.6, 0.4, 5.4), Dir = v(0.12, -0.55, 0.82), Vif = true },
				{ T = 0.6, Main = v(1.6, 0.3, 5.4), Dir = v(0.12, -0.55, 0.82), Suite = true },
			},
			Appui = 0.8,
		},
		{ -- il saute et s'abat de tout son poids
			Cles = {
				{ T = 0.2, Main = v(1, 5.1, 2.6), Dir = v(0, 0.45, -0.9) },
				{ T = 0.29, Main = v(1, 5.2, 2.8), Dir = v(0, 0.6, -0.8) },
				{ T = M, Main = v(0.6, 0.2, 5.2), Dir = v(0, -0.55, 0.83), Vif = true },
				{ T = 0.68, Main = v(0.6, 0.1, 5.2), Dir = v(0, -0.55, 0.83), Suite = true },
			},
			Bond = 3.4,
			Appui = 1.5,
		},
	},
	Hache = {
		{ -- de haut en bas, en biais
			Cles = {
				{ T = 0.18, Main = v(4, 4.8, 2.2), Dir = v(0.55, 0.75, -0.4), Fil = v(-0.4, 0.3, 0.9) },
				{ T = H, Main = v(1.4, 1.2, 6.8), Dir = v(0, -0.15, 1), Fil = v(-0.6, -0.8, 0), Vif = true },
				{ T = 0.5, Main = v(-2, -0.6, 5.2), Dir = v(-0.8, -0.4, 0.45), Fil = v(-0.4, -0.3, -0.9), Suite = true },
			},
		},
		{ -- fauche basse, à hauteur des pattes
			Cles = {
				{ T = 0.18, Main = v(-2.6, 0.2, 4.6), Dir = v(-0.95, 0, -0.3), Fil = v(-0.3, 0, 0.95) },
				{ T = H, Main = v(0.6, -0.6, 6.8), Dir = v(-0.1, -0.15, 1), Fil = v(1, 0, 0), Vif = true },
				{ T = 0.5, Main = v(4.8, 0.8, 3.2), Dir = v(1, 0.05, -0.1), Fil = v(-0.1, 0, -1), Suite = true },
			},
		},
		{ -- tourbillon : la hache reste tendue sur le côté, tout le corps tourne
			Cles = {
				{ T = 0.12, Main = v(5.6, 1, 2.6), Dir = v(1, -0.05, 0.05), Fil = v(0, 0, 1) },
				{ T = H, Main = v(5.8, 0.8, 2.8), Dir = v(1, -0.08, 0.1), Fil = v(0, 0, 1) },
				{ T = 0.72, Main = v(5.8, 0.8, 2.8), Dir = v(1, -0.08, 0.1), Fil = v(0, 0, 1) },
			},
			Bond = 0.9,
			Tour = true,
		},
	},
	Patte = {
		{ -- massue, par-dessus la tête
			Cles = {
				{ T = 0.16, Main = v(1.6, 4.9, 2.6), Dir = v(0.15, 0.9, -0.4) },
				{ T = P, Main = v(0.8, 1.8, 6.9), Dir = v(-0.05, -0.2, 1), Vif = true },
				{ T = 0.5, Main = v(0.4, 0.2, 6.4), Dir = v(-0.1, -0.5, 0.85), Suite = true },
			},
		},
		{ -- de côté
			Cles = {
				{ T = 0.16, Main = v(5, 3, 1.8), Dir = v(0.85, 0.3, -0.45), Fil = v(0.3, 0, 0.95) },
				{ T = P, Main = v(1.2, 2, 6.8), Dir = v(0.1, 0, 1), Fil = v(-1, 0, 0), Vif = true },
				{ T = 0.5, Main = v(-2.6, 1.6, 5), Dir = v(-0.95, 0, 0.2), Fil = v(-0.2, 0, -1), Suite = true },
			},
		},
		{
			Cles = {
				{ T = 0.18, Main = v(1.2, 5.1, 2.6), Dir = v(0, 0.7, -0.7) },
				{ T = P, Main = v(0.6, 1.4, 6.9), Dir = v(0, -0.3, 1), Vif = true },
				{ T = 0.55, Main = v(0.6, -0.4, 6), Dir = v(0, -0.6, 0.8), Suite = true },
			},
			Bond = 1.6,
			Appui = 0.6,
		},
	},
	-- À deux pinces, pattes en l'air : `Main` est ici le centre de l'épave, X vers la droite du robot, `Fil` le ciel.
	Epave = {
		{ -- balancée de tout le corps, de droite à gauche
			Cles = {
				{ T = 0.24, Main = v(3.8, 1.2, 5.6), Dir = v(0.62, 0, 0.78), Fil = v(-0.2, 1, 0) },
				{ T = C, Main = v(0.6, 0.8, 8), Dir = v(-0.1, 0, 1), Fil = v(0.35, 1, 0), Vif = true },
				{ T = 0.55, Main = v(-3.2, 0.6, 6.2), Dir = v(-0.55, 0, 0.83), Fil = v(0.1, 1, 0), Suite = true },
			},
		},
		{ -- et retour
			Cles = {
				{ T = 0.24, Main = v(-3.8, 1.2, 5.6), Dir = v(-0.62, 0, 0.78), Fil = v(0.2, 1, 0) },
				{ T = C, Main = v(-0.6, 0.8, 8), Dir = v(0.1, 0, 1), Fil = v(-0.35, 1, 0), Vif = true },
				{ T = 0.55, Main = v(3.2, 0.6, 6.2), Dir = v(0.55, 0, 0.83), Fil = v(-0.1, 1, 0), Suite = true },
			},
		},
		{ -- levée haut, puis abattue
			Cles = {
				{ T = 0.26, Main = v(0, 4, 5.8), Dir = v(0, 0.75, 0.65), Fil = v(0, 0.65, -0.75) },
				{ T = C, Main = v(0, -0.2, 8), Dir = v(0, -0.45, 0.9), Fil = v(0, 0.9, 0.45), Vif = true },
				{ T = 0.62, Main = v(0, -0.4, 7.9), Dir = v(0, -0.5, 0.86), Fil = v(0, 0.86, 0.5), Suite = true },
			},
			Bond = 1.8,
			Appui = 0.8,
		},
	},
}

-- L'arme au repos, pendant qu'on marche.
local REPOS: { [string]: Pose } = {
	Patte = { Main = v(2.8, 2.6, 4.4), Dir = v(0.35, 0.8, 0.55), Fil = BAS },
	Epee = { Main = v(3.4, 1.4, 4.6), Dir = v(0.3, 0.8, 0.5), Fil = v(-0.2, 0, 1) }, -- pointe levée, prête
	Marteau = { Main = v(3.4, 2.4, 3.4), Dir = v(0.4, 0.75, -0.5), Fil = v(0, 0.3, 1) }, -- sur l'épaule
	Hache = { Main = v(4, 0.8, 4.2), Dir = v(0.75, 0.2, 0.6), Fil = v(-0.5, -0.4, 0.7) }, -- basse, de côté
	Epave = { Main = v(0, 0.5, 7.2), Dir = v(0, 0.12, 1), Fil = v(0, 1, -0.12) }, -- devant lui, à bout de bras
}
-- Bras en arrière, avant de lâcher.
local JAVELOT: Pose = { Main = v(4, 4.8, 1.8), Dir = v(0, 0.25, 1), Fil = BAS }
local ARMER: { [string]: Pose } = {
	Marteau = { Main = v(3.6, 4.8, 1.6), Dir = v(0.15, 0.75, -0.6), Fil = BAS },
	Hache = { Main = v(3.6, 4.8, 1.8), Dir = v(0.1, 0.85, -0.5), Fil = BAS },
	Epave = { Main = v(0, 3.4, 6), Dir = v(0, 0.55, 0.83), Fil = v(0, 0.83, -0.55) },
}

function Gestes.repos(genre: string): Pose
	return REPOS[genre] or REPOS.Patte
end

function Gestes.armer(genre: string): Pose
	return ARMER[genre] or JAVELOT
end

function Gestes.coup(genre: string, rang: number): Coup
	local liste = COUPS[genre] or COUPS.Patte
	return liste[(rang - 1) % #liste + 1]
end

-- Moment où il touche, en part de la durée.
function Gestes.contact(genre: string): number
	return contact(genre)
end

local function courbe(t: number, cle: Cle): number
	return if cle.Vif then t * t * t elseif cle.Suite then 1 - (1 - t) ^ 3 else t * t * (3 - 2 * t)
end

-- Place de l'arme à `x` (0 à 1) du mouvement, et sa part (0 : au repos, 1 : tout au coup).
function Gestes.pose(coup: Coup, x: number): (Pose, number)
	local cles = coup.Cles
	local a, b = cles[1], cles[1]
	for _, c in cles do
		b = c
		if x < c.T then
			break
		end
		a = c
	end
	local t = if b.T > a.T then math.clamp((x - a.T) / (b.T - a.T), 0, 1) else 1
	t = courbe(t, b)
	local pose = {
		Main = a.Main:Lerp(b.Main, t),
		Dir = a.Dir.Unit:Lerp(b.Dir.Unit, t).Unit,
		Fil = (a.Fil or BAS).Unit:Lerp((b.Fil or BAS).Unit, t),
	}
	local fin = cles[#cles].T
	local entre = math.clamp(x / cles[1].T, 0, 1)
	local sort = math.clamp((1 - x) / (1 - fin), 0, 1)
	local part = math.min(entre * entre * (3 - 2 * entre), sort * sort * (3 - 2 * sort))
	return pose, part
end

-- Tout le corps suit : hauteur du bond, part du tour complet (0 à 1), accroupi.
function Gestes.corps(coup: Coup, touche: number, x: number): (number, number, number)
	local bond = if coup.Bond and x < touche then coup.Bond * math.sin(math.pi * (x / touche) ^ 1.4) else 0
	local tour = 0
	if coup.Tour then
		local t = math.clamp((x - 0.12) / 0.6, 0, 1)
		tour = 1 - (1 - t) ^ 2.2
	end
	local appui = if coup.Appui and x >= touche and x < 0.72 then coup.Appui else 0
	return bond, tour, appui
end

-- L'arme fend l'air : sa traînée se voit.
function Gestes.fend(coup: Coup, x: number): boolean
	return x > coup.Cles[1].T * 0.8 and x < (if coup.Tour then 0.76 else 0.5)
end

return Gestes
