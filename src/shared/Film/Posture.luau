--!strict
-- Pose du personnage du joueur dans la cinématique : debout, la télécommande dans les deux mains. Marche pour n'importe quel avatar :
-- on mesure ses articulations, puis les bras et les jambes se plient pour amener chaque main et chaque pied au bon endroit.
-- Calcul pur, testé hors de Roblox. Repère : pieds au sol à l'origine, il regarde vers -Z.

export type Lien = { Parent: string, Dans: Vector3, Ici: Vector3 } -- articulation vue de la pièce qui porte, et de la pièce portée
export type Gabarit = { Liens: { [string]: Lien }, Bassin: number, Taille: number, R6: boolean }
export type Pose = {
	Baisse: number, -- genoux pliés, en studs
	Penche: number, -- buste, positif vers l'arrière
	Tour: number, -- buste vers la gauche
	Site: number, -- regard, positif vers le haut
	Lacet: number,
	Ecart: number, -- pieds écartés, en studs
	MainG: Vector3?, -- où est la paume, dans le monde
	MainD: Vector3?,
}

local Posture = {}

-- Pièce portée par quelle autre, et nom de l'articulation (attache présente des deux côtés).
Posture.Chaine = {
	{ "UpperTorso", "LowerTorso", "WaistRigAttachment" },
	{ "Head", "UpperTorso", "NeckRigAttachment" },
	{ "LeftUpperArm", "UpperTorso", "LeftShoulderRigAttachment" },
	{ "LeftLowerArm", "LeftUpperArm", "LeftElbowRigAttachment" },
	{ "LeftHand", "LeftLowerArm", "LeftWristRigAttachment" },
	{ "RightUpperArm", "UpperTorso", "RightShoulderRigAttachment" },
	{ "RightLowerArm", "RightUpperArm", "RightElbowRigAttachment" },
	{ "RightHand", "RightLowerArm", "RightWristRigAttachment" },
	{ "LeftUpperLeg", "LowerTorso", "LeftHipRigAttachment" },
	{ "LeftLowerLeg", "LeftUpperLeg", "LeftKneeRigAttachment" },
	{ "LeftFoot", "LeftLowerLeg", "LeftAnkleRigAttachment" },
	{ "RightUpperLeg", "LowerTorso", "RightHipRigAttachment" },
	{ "RightLowerLeg", "RightUpperLeg", "RightKneeRigAttachment" },
	{ "RightFoot", "RightLowerLeg", "RightAnkleRigAttachment" },
}

local HAUT = Vector3.new(0, 1, 0)

-- `liens` : ce qu'on a mesuré. `dessous` : distance du milieu du pied à la semelle.
function Posture.gabarit(liens: { [string]: Lien }, dessous: number): Gabarit
	local bas, haut = 0, 0
	for _, nom in { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" } do
		local l = liens[nom]
		bas += l.Dans.Y - l.Ici.Y
	end
	for _, nom in { "UpperTorso", "Head" } do
		haut += liens[nom].Dans.Y - liens[nom].Ici.Y
	end
	local bassin = dessous - bas
	return { Liens = liens, Bassin = bassin, Taille = bassin + haut, R6 = false }
end

-- Vieux personnages à six pièces.
Posture.R6 = {
	Liens = {
		Head = { Parent = "Torso", Dans = Vector3.new(0, 1, 0), Ici = Vector3.new(0, -0.5, 0) },
		["Left Arm"] = { Parent = "Torso", Dans = Vector3.new(-1, 0.5, 0), Ici = Vector3.new(0.5, 0.5, 0) },
		["Right Arm"] = { Parent = "Torso", Dans = Vector3.new(1, 0.5, 0), Ici = Vector3.new(-0.5, 0.5, 0) },
		["Left Leg"] = { Parent = "Torso", Dans = Vector3.new(-1, -1, 0), Ici = Vector3.new(-0.5, 1, 0) },
		["Right Leg"] = { Parent = "Torso", Dans = Vector3.new(1, -1, 0), Ici = Vector3.new(0.5, 1, 0) },
	},
	Bassin = 3,
	Taille = 4.5,
	R6 = true,
} :: Gabarit

-- Repère dont Y suit `y` et X reste au plus près de `x`.
local function repere(y: Vector3, x: Vector3): CFrame
	local v = y.Unit
	local u = x - v * x:Dot(v)
	u = if u.Magnitude > 1e-4 then u.Unit else v:Cross(Vector3.new(0, 0, 1)).Unit
	return CFrame.fromMatrix(Vector3.zero, u, v, u:Cross(v))
end

-- Pièce qui tourne autour de son articulation `ici` (posée en `place`) pour que son vecteur `local1` parte vers `vers`.
local function tourner(place: Vector3, ici: Vector3, local1: Vector3, vers: Vector3, charniere: Vector3, sens: number): CFrame
	local r = repere(vers, charniere * sens) * repere(local1, Vector3.new(1, 0, 0)):Inverse()
	return r + (place - r:VectorToWorldSpace(ici))
end

-- Deux os et un bout (main ou pied). `bout` : point du dernier morceau à amener en `but`. `plie` : de quel côté va le coude.
local function membre(poses: { [string]: CFrame }, g: Gabarit, noms: { string }, but: Vector3, bout: Vector3, plie: Vector3, sens: number)
	local un, deux, trois = g.Liens[noms[1]], g.Liens[noms[2]], g.Liens[noms[3]]
	local epaule = poses[un.Parent] * un.Dans
	local os1 = deux.Dans - un.Ici
	-- L'avant-bras et la main ne font qu'un : du coude jusqu'à la paume.
	local os2 = trois.Dans - deux.Ici + (bout - trois.Ici)
	local a, b = os1.Magnitude, os2.Magnitude
	local brut = but - epaule
	local d = math.clamp(brut.Magnitude, math.abs(a - b) + 0.02, a + b - 0.01)
	local u = brut.Unit
	local n = plie - u * plie:Dot(u)
	n = if n.Magnitude > 1e-3 then n.Unit else u:Cross(Vector3.new(1, 0, 0)).Unit
	local cosinus = math.clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1)
	local coude = epaule + u * a * cosinus + n * a * math.sqrt(1 - cosinus * cosinus)
	local charniere = n:Cross(u)
	poses[noms[1]] = tourner(epaule, un.Ici, os1, coude - epaule, charniere, sens)
	poses[noms[2]] = tourner(coude, deux.Ici, os2, epaule + u * d - coude, charniere, sens)
	local bras = poses[noms[2]]
	poses[noms[3]] = bras + (bras:VectorToWorldSpace(trois.Dans - trois.Ici))
end

-- Place de chaque pièce du corps. `cadre` : pieds au sol, tourné vers où il regarde.
function Posture.poser(g: Gabarit, cadre: CFrame, p: Pose): { [string]: CFrame }
	local poses: { [string]: CFrame } = {}
	local function porter(nom: string, tourne: CFrame)
		local l = g.Liens[nom]
		poses[nom] = poses[l.Parent] * CFrame.new(l.Dans) * tourne * CFrame.new(-l.Ici)
	end
	local regard = CFrame.Angles(0, p.Lacet, 0) * CFrame.Angles(p.Site, 0, 0)
	if g.R6 then
		poses.Torso = cadre * CFrame.new(0, g.Bassin, 0) * CFrame.Angles(p.Penche, p.Tour, 0)
		porter("Head", regard)
		for _, x in { { "Left Arm", p.MainG, 1 }, { "Right Arm", p.MainD, -1 } } :: { { any } } do
			local l, but = g.Liens[x[1]], x[2]
			if but then
				local epaule = poses.Torso * l.Dans
				local bout = Vector3.new(0, -0.9, 0) - l.Ici
				poses[x[1]] = tourner(epaule, l.Ici, bout, but - epaule, cadre.RightVector, 1)
			else
				porter(x[1], CFrame.identity)
			end
		end
		porter("Left Leg", CFrame.Angles(0, 0, -p.Ecart * 0.25))
		porter("Right Leg", CFrame.Angles(0, 0, p.Ecart * 0.25))
		return poses
	end
	poses.LowerTorso = cadre * CFrame.new(0, g.Bassin - p.Baisse, 0) * CFrame.Angles(p.Penche * 0.3, p.Tour * 0.4, 0)
	porter("UpperTorso", CFrame.Angles(p.Penche * 0.7, p.Tour * 0.6, 0))
	porter("Head", regard)
	for _, cote in { "Left", "Right" } do
		local sens = if cote == "Left" then -1 else 1
		local but = if cote == "Left" then p.MainG else p.MainD
		local bras = { `{cote}UpperArm`, `{cote}LowerArm`, `{cote}Hand` }
		if but then
			membre(poses, g, bras, but, Vector3.zero, cadre:VectorToWorldSpace(Vector3.new(sens * 0.55, -1, 0.25)), 1)
		else
			for _, nom in bras do
				porter(nom, CFrame.identity)
			end
		end
		local hanche, genou, pied = g.Liens[`{cote}UpperLeg`], g.Liens[`{cote}LowerLeg`], g.Liens[`{cote}Foot`]
		-- Cheville à sa hauteur de repos, un peu écartée.
		local repos = hanche.Dans - hanche.Ici + genou.Dans - genou.Ici + pied.Dans
		local cheville = cadre * (Vector3.new(repos.X + sens * p.Ecart, g.Bassin + repos.Y, repos.Z))
		membre(poses, g, { `{cote}UpperLeg`, `{cote}LowerLeg`, `{cote}Foot` }, cheville, pied.Ici, cadre.LookVector + cadre.RightVector * sens * 0.25, -1)
		poses[`{cote}Foot`] = cadre.Rotation * CFrame.Angles(0, -sens * 0.18, 0) + cheville - (cadre.Rotation * CFrame.Angles(0, -sens * 0.18, 0)):VectorToWorldSpace(pied.Ici)
	end
	return poses
end

-- Bras seuls, pour un personnage animé par Roblox : `buste` est la vraie place de son torse, `mainG` et `mainD` celles des paumes.
-- `regard` : tête, vue du torse. Rend la place de la tête et de chaque morceau de bras.
function Posture.tenir(g: Gabarit, buste: CFrame, mainG: Vector3, mainD: Vector3, regard: CFrame): { [string]: CFrame }
	local torse = if g.R6 then "Torso" else "UpperTorso"
	local poses: { [string]: CFrame } = { [torse] = buste }
	for _, x in { { "Left", mainG, -1 }, { "Right", mainD, 1 } } :: { { any } } do
		local cote: string, but: Vector3, sens: number = x[1], x[2], x[3]
		if g.R6 then
			local l = g.Liens[`{cote} Arm`]
			local epaule = buste * l.Dans
			poses[`{cote} Arm`] = tourner(epaule, l.Ici, Vector3.new(0, -0.9, 0) - l.Ici, but - epaule, buste.RightVector, 1)
		else
			membre(poses, g, { `{cote}UpperArm`, `{cote}LowerArm`, `{cote}Hand` }, but, Vector3.zero, buste:VectorToWorldSpace(Vector3.new(sens * 0.55, -1, 0.25)), 1)
		end
	end
	local tete = g.Liens.Head
	poses.Head = buste * CFrame.new(tete.Dans) * regard * CFrame.new(-tete.Ici)
	return poses
end

-- Hauteur d'un personnage : tout ce qui se tient à hauteur d'yeux est agrandi d'autant.
function Posture.echelle(g: Gabarit): number
	return math.clamp(g.Taille / Posture.Repere, 0.7, 1.5)
end
Posture.Repere = 4.6 -- milieu de la tête d'un personnage ordinaire

Posture.Haut = HAUT
return Posture
