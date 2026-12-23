--!strict
-- Réglages du robot arachnide : pattes, allure, vitesse, couleurs.
-- Repère du robot : X à droite, Y en haut, -Z devant, origine au sol sous le corps.

export type Patte = {
	Nom: string,
	Cote: "D" | "G", -- maillage à utiliser (les deux sont des miroirs)
	Hanche: Vector3,
	Azimut: number, -- direction du pied au repos : 0 = devant, positif vers la droite (radians)
	Decalage: number, -- décalage dans le cycle de marche (0 à 1)
}

local HAUTEUR_HANCHE = 3.956
local pattes: { Patte } = {}

-- Une patte avant droite et ses trois reflets. Deux pattes voisines ne se lèvent jamais ensemble.
local function quatuor(nom: string, x: number, z: number, degres: number, groupe: number, retard: number)
	for _, avant in { true, false } do
		for _, droite in { true, false } do
			local azimut = math.rad(if avant then degres else 180 - degres)
			local memeGroupe = avant == droite
			table.insert(pattes, {
				Nom = `{nom}{if avant then "Avant" else "Arriere"}{if droite then "Droite" else "Gauche"}`,
				Cote = if memeGroupe then "D" else "G",
				Hanche = Vector3.new(if droite then x else -x, HAUTEUR_HANCHE, if avant then -z else z),
				Azimut = if droite then azimut else -azimut,
				Decalage = (groupe + (if memeGroupe then 0 else 0.5) + (if avant then 0 else retard)) % 1,
			} :: Patte)
		end
	end
end
quatuor("Longue", 1.275, 2.54, 20, 0, 0.06)
quatuor("Laterale", 1.94, 1.58, 56, 0.5, 0.06)

-- Tête affichée plus petite que dans le modèle, réduite autour du cou. Le canon garde sa taille.
local PIVOT_TETE = Vector3.new(0, 5.775, 0)
local ECHELLE_TETE = 0.7

return {
	EchelleTete = ECHELLE_TETE,
	-- Point de la tête du modèle (repère du robot) une fois la tête réduite.
	ReduireTete = function(p: Vector3): Vector3
		return PIVOT_TETE + (p - PIVOT_TETE) * ECHELLE_TETE
	end,
	-- Pinces un peu plus grandes que dans le modèle. Mâchoires : charnière et angle (radians) ouvertes ou serrées.
	EchellePince = 1.8,
	Machoire = { Charniere = Vector2.new(0.39, -0.15), Ouverte = 0.95, Serree = 0.12 },
	Pattes = pattes,
	HauteurCorps = 0.05, -- de l'origine du modèle au-dessus du sol
	PivotTete = PIVOT_TETE,
	RayonPied = 3.75, -- distance hanche-pied au repos, vue de dessus
	Vitesse = 11, -- studs par seconde
	Course = 1.7, -- fois plus vite en courant : les arènes sont grandes
	Acceleration = 26,
	Rotation = 2, -- radians par seconde
	Foulee = { Min = 1.1, Max = 2.1, Course = 2.9 }, -- chemin parcouru pied posé : lent, rapide, en courant
	PartPosee = 0.56, -- part du cycle où le pied est au sol
	Levee = { Min = 0.55, Max = 1.05 },
	Racine = { Taille = Vector3.new(4.8, 3, 4.8), Hauteur = 4.2 }, -- centre au-dessus du sol ; elle tient dans le corps rond de `Murs.Robot`
	-- Bas et Haut : débattement du canon par rapport à la tourelle, qui penche de 13 degrés vers l'avant.
	-- Bras : studs de sortie par radian visé vers le bas (mesuré pour contourner la tête).
	Visee = { Vitesse = 4, Bas = -1.55, Haut = 1.55, Bras = 2.3 },
	LongueurCanon = 3.2,
	Couleurs = {
		Coque = Color3.fromRGB(148, 153, 161),
		Noyau = Color3.fromRGB(44, 47, 54),
		Accent = Color3.fromRGB(255, 122, 24),
	},
}
