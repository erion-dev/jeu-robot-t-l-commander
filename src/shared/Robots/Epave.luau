--!strict
-- Robot détruit qui reste d'un seul tenant : tête penchée, canon qui pend, pattes recroquevillées comme une araignée morte.
-- Même calcul pour le serveur (hauteur au sol) et les écrans. Calcul pur, testé hors de Roblox.
-- Repère de l'épave : son centre, -Z devant, comme les objets de Membre.

local Arachnide = require(script.Parent.Arachnide)
local Cinematique = require(script.Parent.Cinematique)
local Fiche = require(script.Parent.ArachnideFiche)
local Visee = require(script.Parent.Visee)

export type Pose = { Corps: CFrame, Tete: CFrame, Tourelle: CFrame, Canon: CFrame, Bras: CFrame, Sortie: number, Pattes: { [number]: Cinematique.Pose } }

local Epave = {
	Centre = 4.6, -- hauteur du centre dans le repère du robot debout
	Membres = { 1, 3 }, -- pattes qui tombent quand il est détruit, au moins et au plus
	Enfonce = 1.1, -- les boîtes de `hauteur` dépassent d'environ un stud le vrai métal (mesuré sur le modèle)
}

local mesures = {
	HancheVersGenou = Fiche.HancheVersGenou,
	GenouVersCheville = Fiche.GenouVersCheville,
	HauteurPince = Fiche.HauteurPince * Arachnide.EchellePince,
}

local function hasard(i: number, k: number): number
	return (math.sin(i * 12.9 + k * 78.2) * 43758.5) % 1
end

-- `pattes` : texte de Combat.texte ; les pattes à 0 n'y sont plus.
function Epave.pose(pattes: string): Pose
	local centre = CFrame.new(0, -Epave.Centre, 0)
	local cou = CFrame.new(Arachnide.PivotTete)
	local tete = centre * cou * CFrame.Angles(-0.16, 0.3, 0.12) * cou:Inverse()
	local vise = Visee.new({
		PivotTourelle = Arachnide.ReduireTete(Fiche.PivotTourelle),
		InclinaisonTourelle = Fiche.InclinaisonTourelle,
		Tourillon = Fiche.Tourillon,
	}, Arachnide.Visee, 0):avancer(tete, 0.55, -0.5, 1, true)
	local places = {}
	for i, patte in Arachnide.Pattes do
		if pattes:sub(i, i) ~= "0" then
			local loin = 1.5 + 1.1 * hasard(i, 1)
			local azimut = patte.Azimut + 0.5 * (hasard(i, 2) - 0.5)
			local pied = Vector3.new(patte.Hanche.X, 0.4 + 1.3 * hasard(i, 3), patte.Hanche.Z) + Vector3.new(math.sin(azimut), 0, -math.cos(azimut)) * loin
			places[i] = Cinematique.patte(centre, patte.Hanche, mesures, centre * pied, -0.5)
		end
	end
	return { Corps = centre, Tete = tete, Tourelle = vise.Tourelle, Canon = vise.Canon, Bras = vise.Bras, Sortie = vise.Sortie, Pattes = places }
end

-- Distance entre le centre et le point le plus bas une fois l'épave tournée ainsi.
function Epave.hauteur(rotation: CFrame, pattes: string): number
	local pose = Epave.pose(pattes)
	local bas = 0
	local function boite(repere: CFrame, centre: Vector3, taille: Vector3)
		for coin = 0, 7 do
			local signe = Vector3.new(if coin % 2 == 0 then -0.5 else 0.5, if coin // 2 % 2 == 0 then -0.5 else 0.5, if coin < 4 then -0.5 else 0.5)
			bas = math.min(bas, (rotation * (repere * (centre + taille * signe))).Y)
		end
	end
	for _, p in Fiche.Pieces do
		local nom, cote = p.Segment, p.Segment:sub(-1)
		if cote == "D" or cote == "G" then
			nom = nom:sub(1, -2)
			local k = if nom == "Pince" then Arachnide.EchellePince else 1
			for i, place in pose.Pattes do
				if Arachnide.Pattes[i].Cote == cote then
					boite((place :: any)[nom], p.Centre * k, p.Taille * k)
				end
			end
		elseif nom == "Tete" then
			boite(pose.Tete, Arachnide.ReduireTete(p.Centre), p.Taille * Arachnide.EchelleTete)
		else
			boite((pose :: any)[nom], p.Centre, p.Taille)
		end
	end
	return -bas - Epave.Enfonce
end

-- Façons de finir au sol : sur le dos ou couché sur le côté. `tirage` de 0 à 1.
function Epave.couche(tirage: number): CFrame
	local choix = { CFrame.Angles(0.35, 0, 2.7), CFrame.Angles(-0.2, 0, 1.75), CFrame.Angles(0.3, 0, -2.5), CFrame.Angles(-0.25, 0, -1.8) }
	return choix[math.min(math.floor(tirage * #choix) + 1, #choix)]
end

return Epave
