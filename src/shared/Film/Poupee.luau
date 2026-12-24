--!strict
-- Le corps d'un joueur qui tombe, en vraie physique : chaque articulation devient une rotule qui ne plie que comme un vrai corps. Ici : où
-- sont les rotules et jusqu'où elles vont. Pur, testé hors de Roblox ; ChuteController fabrique le corps.
-- Chaque rotule a deux repères, un dans la pièce qui porte et un dans la pièce portée. Leur axe X suit l'os : la rotule laisse un angle
-- d'au plus `Cone` degrés entre les deux, et une torsion d'au plus `Torsion`.

local Posture = require(script.Parent.Posture)

export type Rotule = { Nom: string, Porteur: string, Dans: CFrame, Ici: CFrame, Cone: number, Torsion: number }
type Regle = { Haut: boolean, Repos: Vector3, Cone: number, Torsion: number }

local Poupee = {}

-- `Repos` : milieu de ce que l'articulation peut faire, en degrés : X vers l'avant (positif : le bout de l'os part devant), Z vers
-- l'extérieur. `Haut` : l'os monte (tête, buste) au lieu de descendre.
local REGLES: { [string]: Regle } = {
	Head = { Haut = true, Repos = Vector3.new(0, 0, 0), Cone = 38, Torsion = 50 },
	UpperTorso = { Haut = true, Repos = Vector3.new(12, 0, 0), Cone = 28, Torsion = 25 },
	UpperArm = { Haut = false, Repos = Vector3.new(20, 0, 50), Cone = 82, Torsion = 60 },
	LowerArm = { Haut = false, Repos = Vector3.new(55, 0, 0), Cone = 57, Torsion = 20 },
	Hand = { Haut = false, Repos = Vector3.new(0, 0, 0), Cone = 35, Torsion = 20 },
	UpperLeg = { Haut = false, Repos = Vector3.new(28, 0, 8), Cone = 52, Torsion = 25 },
	LowerLeg = { Haut = false, Repos = Vector3.new(-56, 0, 0), Cone = 58, Torsion = 12 },
	Foot = { Haut = false, Repos = Vector3.new(0, 0, 0), Cone = 25, Torsion = 15 },
}
-- Vieux personnages à six pièces.
local VIEUX = { Arm = "UpperArm", Leg = "UpperLeg" }

-- Repère d'un os au repos : X le long de l'os.
local function repere(haut: boolean): CFrame
	local x = Vector3.new(0, if haut then 1 else -1, 0)
	local y = Vector3.new(0, 0, -1)
	return CFrame.fromMatrix(Vector3.zero, x, y, x:Cross(y))
end

function Poupee.rotules(g: Posture.Gabarit): { Rotule }
	local rotules: { Rotule } = {}
	for nom, lien in g.Liens do
		local gauche = nom:sub(1, 4) == "Left"
		local court = nom:gsub("^Left ?", ""):gsub("^Right ?", "")
		local regle = REGLES[VIEUX[court] or court]
		local os = repere(regle.Haut)
		local avant, dehors = math.rad(regle.Repos.X), math.rad(regle.Repos.Z) * (if gauche then -1 else 1)
		-- Tourner autour de X envoie le bas de l'os devant, mais son haut derrière.
		local repos = CFrame.Angles(if regle.Haut then -avant else avant, 0, 0) * CFrame.Angles(0, 0, dehors)
		table.insert(rotules, {
			Nom = nom,
			Porteur = lien.Parent,
			Dans = CFrame.new(lien.Dans) * repos * os,
			Ici = CFrame.new(lien.Ici) * os,
			Cone = regle.Cone,
			Torsion = regle.Torsion,
		})
	end
	return rotules
end

-- Vitesse de cette pièce quand tout le corps part à `vitesse` en culbutant vers l'avant de son trajet. `bras` : de son milieu à la pièce.
function Poupee.elan(vitesse: Vector3, bras: Vector3): Vector3
	local plat = Vector3.new(vitesse.X, 0, vitesse.Z)
	if plat.Magnitude < 1 then
		return vitesse
	end
	local tour = Vector3.new(0, 1, 0):Cross(plat.Unit) * math.min(vitesse.Magnitude * 0.12, 7)
	return vitesse + tour:Cross(bras)
end

return Poupee
