-- Articulations du personnage en blocs de Roblox, agrandies de `e` : `Avatar.liens(e)` pour Posture.gabarit.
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

return Avatar
