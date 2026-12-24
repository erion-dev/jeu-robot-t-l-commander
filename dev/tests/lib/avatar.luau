-- Articulations du personnage en blocs de Roblox, agrandies de `e` : `Avatar.liens(e)` pour Posture.gabarit.
-- `Avatar.personnage(ecran, place)` : tout le personnage, debout, dans le faux écran ; `place` est le milieu de sa racine.
local roblox = require("@lune/roblox")
local load = require("./load")
local Posture = load("src/shared/Film/Posture.luau")
local V = roblox.Vector3.new

local ATTACHES = {
	LowerTorso = { WaistRigAttachment = V(0, 0.2, 0), LeftHipRigAttachment = V(-0.5, -0.2, 0), RightHipRigAttachment = V(0.5, -0.2, 0) },
	UpperTorso = { WaistRigAttachment = V(0, -0.8, 0), NeckRigAttachment = V(0, 0.8, 0), LeftShoulderRigAttachment = V(-1, 0.563, 0), RightShoulderRigAttachment = V(1, 0.563, 0) },
	Head = { NeckRigAttachment = V(0, -0.6, 0) },
}
for cote, s in { Left = -1, Right = 1 } do
	ATTACHES[cote .. "UpperArm"] = { [cote .. "ShoulderRigAttachment"] = V(-0.5 * s, 0.394, 0), [cote .. "ElbowRigAttachment"] = V(0, -0.334, 0) }
	ATTACHES[cote .. "LowerArm"] = { [cote .. "ElbowRigAttachment"] = V(0, 0.259, 0), [cote .. "WristRigAttachment"] = V(0, -0.501, 0) }
	ATTACHES[cote .. "Hand"] = { [cote .. "WristRigAttachment"] = V(0, 0.125, 0) }
	ATTACHES[cote .. "UpperLeg"] = { [cote .. "HipRigAttachment"] = V(0, 0.421, 0), [cote .. "KneeRigAttachment"] = V(0, -0.401, 0) }
	ATTACHES[cote .. "LowerLeg"] = { [cote .. "KneeRigAttachment"] = V(0, 0.379, 0), [cote .. "AnkleRigAttachment"] = V(0, -0.547, 0) }
	ATTACHES[cote .. "Foot"] = { [cote .. "AnkleRigAttachment"] = V(0, 0.102, 0) }
end

local Avatar = {}

function Avatar.liens(e: any): any
	local liens = {}
	for _, x in Posture.Chaine do
		liens[x[1]] = { Parent = x[2], Dans = ATTACHES[x[2]][x[3]] * e, Ici = ATTACHES[x[1]][x[3]] * e }
	end
	return liens
end

function Avatar.personnage(ecran: any, place: any): any
	local C = roblox.CFrame.new
	local modele = ecran.creer("Model")
	modele.Name, modele.Archivable = "Joueur", false
	local function piece(nom: string, cf: any, taille: any): any
		local p = ecran.creer("MeshPart")
		p.Name, p.Size, p.CFrame = nom, taille, cf
		p.Parent = modele
		return p
	end
	local racine = piece("HumanoidRootPart", place, V(2, 2, 1))
	piece("LowerTorso", place * C(0, -0.8, 0), V(2, 0.4, 1))
	local liens = Avatar.liens(1)
	for _, x in Posture.Chaine do
		local l = liens[x[1]]
		piece(x[1], modele:FindFirstChild(l.Parent).CFrame * C(l.Dans) * C(l.Ici):Inverse(), V(1, 0.6, 1))
	end
	for nom, liste in ATTACHES do
		for a, ici in liste do
			local attache = ecran.creer("Attachment")
			attache.Name, attache.CFrame, attache.Position = a, C(ici), ici
			attache.Parent = modele:FindFirstChild(nom)
		end
	end
	local visage = ecran.creer("Decal")
	visage.Name = "face"
	visage.Parent = modele:FindFirstChild("Head")
	local chapeau, anse, lien = ecran.creer("Accessory"), ecran.creer("Part"), ecran.creer("Weld")
	chapeau.Name, anse.Name = "Chapeau", "Handle"
	anse.CFrame = modele:FindFirstChild("Head").CFrame * C(0, 0.8, 0)
	lien.Part0, lien.Part1, lien.C0, lien.C1 = anse, modele:FindFirstChild("Head"), C(0, 0, 0), C(0, 0.8, 0)
	lien.Parent, anse.Parent, chapeau.Parent = anse, chapeau, modele
	local h = ecran.creer("Humanoid")
	h.Name, h.HipHeight, h.PlatformStand = "Humanoid", 2, false
	h.Parent = modele
	modele.PrimaryPart = racine
	return modele
end

return Avatar
