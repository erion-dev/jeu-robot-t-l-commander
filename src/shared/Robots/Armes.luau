--!strict
-- Ce qu'une pince peut porter pour frapper : patte arrachée, armes tombées du ciel. Et la grenade, qu'on gagne.
-- Règles et formes. Repère comme dans Membre : origine au milieu, -Z vers le bout, la poignée derrière (Z = 3), le
-- tranchant vers -Y. Une arme n'est qu'une ligne ici : la lui ajouter suffit pour qu'elle apparaisse dans l'arène.

export type Piece = { Forme: "Bloc" | "Coin" | "Cylindre" | "Boule", Taille: Vector3, Place: CFrame, Teinte: string }
export type Arme = {
	Nom: string,
	Portee: number, -- distance maximum entre les deux robots
	Force: number, -- multiplie les coups de pince
	Patte: number, -- et encore une fois sur une patte
	Choc: number, -- équilibre perdu en plus
	Recharge: number,
	Coups: number, -- avant de se briser ; un lancer qui touche en use deux
	Bout: number, -- où est la pointe, pour le ruban de lumière
	Couleur: Color3,
	Pieces: { Piece },
}

local CYAN = Color3.fromRGB(70, 200, 255)
local ORANGE = Color3.fromRGB(255, 122, 24)
local ROUGE = Color3.fromRGB(255, 60, 40)

-- Cylindre le long de Z (ceux de Roblox sont le long de X).
local LONG = CFrame.Angles(0, math.pi / 2, 0)

local function bloc(teinte: string, x: number, y: number, z: number, place: Vector3): Piece
	return { Forme = "Bloc", Taille = Vector3.new(x, y, z), Place = CFrame.new(place), Teinte = teinte }
end
local function manche(teinte: string, diametre: number, long: number, z: number): Piece
	return { Forme = "Cylindre", Taille = Vector3.new(long, diametre, diametre), Place = CFrame.new(0, 0, z) * LONG, Teinte = teinte }
end
-- Coin plein derrière, qui descend vers l'avant. `tourne` : autour de Z.
local function coin(teinte: string, x: number, y: number, z: number, place: Vector3, tourne: CFrame?): Piece
	return { Forme = "Coin", Taille = Vector3.new(x, y, z), Place = CFrame.new(place) * (tourne or CFrame.identity), Teinte = teinte }
end
local RETOURNE = CFrame.Angles(0, 0, math.pi)
local DEMI_TOUR = CFrame.Angles(0, math.pi, 0)

local Armes: { [string]: Arme } = {
	Patte = { Nom = "Patte", Portee = 15, Force = 1.5, Patte = 1, Choc = 0, Recharge = 0.9, Coups = 6, Bout = -3, Couleur = ORANGE, Pieces = {} },
	Epee = {
		Nom = "Épée plasma",
		Portee = 18,
		Force = 1.7,
		Patte = 1,
		Choc = 0,
		Recharge = 0.65,
		Coups = 12,
		Bout = -8,
		Couleur = CYAN,
		Pieces = {
			manche("Sombre", 0.6, 3.4, 3.3),
			bloc("Accent", 0.85, 0.85, 0.7, Vector3.new(0, 0, 5.2)),
			bloc("Coque", 0.95, 3, 0.7, Vector3.new(0, 0, 1.3)),
			bloc("Accent", 1.05, 1.5, 0.3, Vector3.new(0, 0, 1.3)),
			bloc("Sombre", 0.42, 0.75, 8.6, Vector3.new(0, 0, -3.3)),
			bloc("Lumiere", 0.2, 1.35, 8.6, Vector3.new(0, 0, -3.3)),
			coin("Lumiere", 0.2, 0.675, 1.6, Vector3.new(0, 0.3375, -8.4)),
			coin("Lumiere", 0.2, 0.675, 1.6, Vector3.new(0, -0.3375, -8.4), RETOURNE),
		},
	},
	Marteau = {
		Nom = "Marteau",
		Portee = 15,
		Force = 2.5,
		Patte = 0.8,
		Choc = 25,
		Recharge = 1.3,
		Coups = 8,
		Bout = -5,
		Couleur = ORANGE,
		Pieces = {
			manche("Sombre", 0.65, 10, 0.2),
			manche("Accent", 0.8, 0.5, 5),
			manche("Accent", 0.8, 0.4, 1.6),
			bloc("Coque", 2.3, 2.9, 2.7, Vector3.new(0, 0, -5)),
			bloc("Lumiere", 2.1, 0.35, 2.5, Vector3.new(0, 1.6, -5)),
			bloc("Lumiere", 2.1, 0.35, 2.5, Vector3.new(0, -1.6, -5)),
			bloc("Sombre", 2.6, 1, 3, Vector3.new(0, 2.25, -5)),
			bloc("Sombre", 2.6, 1, 3, Vector3.new(0, -2.25, -5)),
			bloc("Accent", 2.4, 0.7, 0.9, Vector3.new(0, 0, -5)),
		},
	},
	Hache = {
		Nom = "Hache",
		Portee = 16,
		Force = 1.6,
		Patte = 1.7, -- faite pour couper les pattes
		Choc = 8,
		Recharge = 1,
		Coups = 10,
		Bout = -5,
		Couleur = ROUGE,
		Pieces = {
			manche("Sombre", 0.6, 10.5, 0.2),
			manche("Accent", 0.75, 0.5, 5.2),
			bloc("Accent", 0.95, 1.1, 2, Vector3.new(0, 0, -4.4)),
			bloc("Coque", 0.5, 1.6, 2.2, Vector3.new(0, -1.3, -4.4)),
			bloc("Coque", 0.42, 1.5, 2.6, Vector3.new(0, -2.6, -4.4)),
			coin("Coque", 0.42, 1.5, 1.3, Vector3.new(0, -2.6, -6.35)),
			coin("Coque", 0.42, 1.5, 1.3, Vector3.new(0, -2.6, -2.45), DEMI_TOUR),
			bloc("Lumiere", 0.24, 0.4, 5.2, Vector3.new(0, -3.5, -4.4)),
			coin("Sombre", 0.5, 1.4, 1, Vector3.new(0, 1.2, -4.9)),
			coin("Sombre", 0.5, 1.4, 1, Vector3.new(0, 1.2, -3.9), DEMI_TOUR),
		},
	},
	-- Ne se porte pas : elle se lance (voir Combat.Grenade).
	Grenade = {
		Nom = "Grenade",
		Portee = 0,
		Force = 0,
		Patte = 0,
		Choc = 0,
		Recharge = 0,
		Coups = 1,
		Bout = 1,
		Couleur = ROUGE,
		Pieces = {
			{ Forme = "Boule", Taille = Vector3.one * 2.4, Place = CFrame.identity, Teinte = "Sombre" },
			manche("Lumiere", 2.5, 0.35, 0),
			manche("Accent", 1.9, 0.5, 0.95),
			manche("Accent", 1.9, 0.5, -0.95),
			manche("Coque", 0.9, 0.8, 1.5),
		},
	},
}

-- Celles qui tombent du ciel.
local AuSol = { "Epee", "Marteau", "Hache" }

return { Liste = Armes, AuSol = AuSol, Maximum = 4, Delai = 9, Premiere = 3 }
