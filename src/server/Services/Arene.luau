--!strict
-- Arène du prototype : sol, murs, rampes et marches pour essayer la marche, balcon des pilotes.

local Arene = {}

local RAYON = 62
local COTES = 12
local SOMBRE = Color3.fromRGB(44, 48, 57)
local CLAIR = Color3.fromRGB(86, 92, 104)
local ACCENT = Color3.fromRGB(255, 122, 24)

local dossier: Folder

local function bloc(nom: string, taille: Vector3, cf: CFrame, couleur: Color3, matiere: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = nom
	p.Anchored = true
	p.Size = taille
	p.CFrame = cf
	p.Color = couleur
	p.Material = matiere
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = dossier
	return p
end

local function rampe(taille: Vector3, cf: CFrame)
	local w = Instance.new("WedgePart")
	w.Name = "Rampe"
	w.Anchored = true
	w.Size = taille
	w.CFrame = cf
	w.Color = CLAIR
	w.Material = Enum.Material.DiamondPlate
	w.Parent = dossier
end

-- Construit l'arène et renvoie les places de départ des robots.
function Arene.construire(): { CFrame }
	dossier = Instance.new("Folder")
	dossier.Name = "Arene"

	bloc("Sol", Vector3.new(RAYON * 2 + 60, 4, RAYON * 2 + 60), CFrame.new(0, -2, 0), SOMBRE, Enum.Material.Concrete)
	for x = -2, 2 do
		for z = -2, 2 do
			if (x + z) % 2 == 0 then
				bloc("Dalle", Vector3.new(19, 0.1, 19), CFrame.new(x * 20, 0.02, z * 20), CLAIR, Enum.Material.Metal)
			end
		end
	end

	-- Murs, liseré lumineux et balcon tout autour.
	local largeur = 2 * RAYON * math.tan(math.pi / COTES) + 1
	for i = 1, COTES do
		local cote = CFrame.Angles(0, i * 2 * math.pi / COTES, 0)
		bloc("Mur", Vector3.new(largeur, 9, 3), cote * CFrame.new(0, 4.5, RAYON + 1.5), SOMBRE, Enum.Material.Metal)
		local lisere = bloc("Lisere", Vector3.new(largeur, 0.4, 0.2), cote * CFrame.new(0, 7.5, RAYON - 0.1), ACCENT, Enum.Material.Neon)
		lisere.CanCollide = false
		-- Au-dessus du mur : invisible, arrête les robots qui volent mais pas les tirs.
		local barriere = bloc("Barriere", Vector3.new(largeur, 40, 1), cote * CFrame.new(0, 29, RAYON + 0.5), SOMBRE, Enum.Material.SmoothPlastic)
		barriere.Transparency = 1
		barriere.CanQuery = false
		barriere.CastShadow = false
		bloc("Balcon", Vector3.new(largeur + 5, 1, 12), cote * CFrame.new(0, 8.5, RAYON + 8), CLAIR, Enum.Material.Metal)
		bloc("Garde", Vector3.new(largeur, 2.6, 0.4), cote * CFrame.new(0, 10.3, RAYON + 2.6), SOMBRE, Enum.Material.Metal)
		if i % 2 == 1 then
			-- Projecteurs tournés vers le centre : l'arène reste lisible au crépuscule.
			local phare = bloc("Projecteur", Vector3.new(3, 1.2, 1), cote * CFrame.new(0, 21, RAYON + 5) * CFrame.Angles(math.rad(-20), 0, 0), CLAIR, Enum.Material.Neon)
			phare.CanCollide = false
			phare.CanQuery = false
			bloc("Mat", Vector3.new(0.7, 12, 0.7), cote * CFrame.new(0, 14.7, RAYON + 5.6), SOMBRE, Enum.Material.Metal).CanCollide = false
			local lampe = Instance.new("SpotLight")
			lampe.Face = Enum.NormalId.Front
			lampe.Range = 60
			lampe.Angle = 85
			lampe.Brightness = 1.2 -- plus fort, il efface les ombres du soleil
			lampe.Color = Color3.fromRGB(215, 228, 255)
			lampe.Parent = phare
		end
		if i % 2 == 0 then
			local depart = Instance.new("SpawnLocation")
			depart.Name = "Pilote"
			depart.Anchored = true
			depart.Neutral = true
			depart.Duration = 0
			depart.Size = Vector3.new(6, 0.3, 6)
			depart.CFrame = cote * CFrame.new(0, 9.1, RAYON + 8)
			depart.Color = ACCENT
			depart.Material = Enum.Material.Metal
			depart.Parent = dossier
		end
	end

	-- Plateau central avec deux rampes, et des marches basses pour voir les pattes s'adapter.
	bloc("Plateau", Vector3.new(24, 3, 24), CFrame.new(0, 1.5, 0), CLAIR, Enum.Material.DiamondPlate)
	rampe(Vector3.new(18, 3, 14), CFrame.new(0, 1.5, -19))
	rampe(Vector3.new(18, 3, 14), CFrame.new(0, 1.5, 19) * CFrame.Angles(0, math.pi, 0))
	for i, h in { 0.5, 1, 1.5, 0.8, 1.2, 0.6 } do
		local x, z = 32 + (i % 3) * 5, -10 + i * 4
		bloc("Bosse", Vector3.new(5, h, 4), CFrame.new(x, h / 2, z) * CFrame.Angles(0, i, 0), SOMBRE, Enum.Material.Slate)
		bloc("Bosse", Vector3.new(5, h, 4), CFrame.new(-x, h / 2, -z) * CFrame.Angles(0, i, 0), SOMBRE, Enum.Material.Slate)
	end
	dossier.Parent = workspace

	local departs = {}
	for i = 1, 6 do
		-- Tournés vers le centre.
		table.insert(departs, CFrame.Angles(0, (i + 0.5) * math.pi / 3, 0) * CFrame.new(0, 0, 44))
	end
	return departs
end

return Arene
