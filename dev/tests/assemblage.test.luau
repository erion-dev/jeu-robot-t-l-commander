-- Le modèle importé est bien remis en place, quels que soient l'échelle et le quart de tour.
local roblox = require("@lune/roblox")
local load = require("./lib/load")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local Assemblage = load("src/shared/Robots/Assemblage.luau")
for _, nom in { "ArachnideFiche", "ArmesFiche" } do
	local Fiche = load(`src/shared/Robots/{nom}.luau`)
	for quart = 0, 3 do
		for _, tournees in { true, false } do
			local tour = CFrame.new(5, 40, -7) * CFrame.Angles(0, quart * math.pi / 2, 0)
			local importees = {}
			for _, p in Fiche.Pieces do
				importees[p.Nom] = { CFrame = tour * CFrame.new(p.Envoi * 3.7), Size = p.Taille * 3.7 }
				if not tournees then
					importees[p.Nom].CFrame = CFrame.new(importees[p.Nom].CFrame.Position)
				end
			end
			local r, erreur = Assemblage.normaliser(Fiche.Pieces, importees)
			assert(erreur < 1e-3, `erreur {erreur}`)
			for _, p in Fiche.Pieces do
				assert((r[p.Nom].Size - p.Taille).Magnitude < 1e-3, "taille")
				assert((r[p.Nom].CFrame.Position - p.Centre).Magnitude < 1e-3, "centre")
				if tournees then
					assert((r[p.Nom].CFrame.LookVector - Vector3.new(0, 0, -1)).Magnitude < 1e-3, "orientation")
				end
			end
		end
	end
end
print("assemblage : OK")
