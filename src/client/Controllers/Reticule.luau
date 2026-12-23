--!strict
-- Dessine le viseur choisi par le joueur, au centre d'un cadre : en jeu, et en petit dans les paramètres.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Preferences = require(ReplicatedStorage.Shared.Reglages.Preferences)

local Reticule = {}

local NOIR = Color3.fromRGB(10, 11, 14)
local GRIS = Color3.fromRGB(130, 134, 142)

export type Reticule = { Peindre: (pret: boolean) -> () }

-- `forme` : autre que celle des réglages (vignettes du menu). `echelle` : part de la taille.
function Reticule.dessiner(parent: Frame, v: Preferences.Valeurs, forme: string?, echelle: number?): Reticule
	for _, enfant in parent:GetChildren() do
		if enfant.Name == "Reticule" then
			enfant:Destroy()
		end
	end
	local cadre = Instance.new("Frame")
	cadre.Name = "Reticule"
	cadre.AnchorPoint = Vector2.new(0.5, 0.5)
	cadre.Position = UDim2.fromScale(0.5, 0.5)
	cadre.Size = UDim2.fromOffset(0, 0)
	cadre.BackgroundTransparency = 1
	cadre.Parent = parent

	local r, g, b = Preferences.couleur(v)
	local couleur = Color3.fromRGB(r, g, b)
	local k = v.ViseurTaille / 100 * (echelle or 1)
	local trait = math.max(v.ViseurTrait * math.max(k, 0.6), 1)
	local clair = 1 - v.ViseurOpacite / 100
	local contour = v.ViseurContour
	local pleins: { Frame } = {}
	local bords: { UIStroke } = {}

	local function poser(x: number, y: number, large: number, haut: number, teinte: Color3, ordre: number): Frame
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(large, haut)
		f.BackgroundColor3 = teinte
		f.BackgroundTransparency = clair
		f.BorderSizePixel = 0
		f.ZIndex = ordre
		f.Parent = cadre
		return f
	end
	local function barre(x: number, y: number, large: number, haut: number, angle: number?)
		if contour then
			poser(x, y, large + 2, haut + 2, NOIR, 1).Rotation = angle or 0
		end
		local f = poser(x, y, large, haut, couleur, 2)
		f.Rotation = angle or 0
		table.insert(pleins, f)
	end
	local function arrondir(f: Frame)
		local coin = Instance.new("UICorner")
		coin.CornerRadius = UDim.new(1, 0)
		coin.Parent = f
	end
	local function point(diametre: number)
		if contour then
			arrondir(poser(0, 0, diametre + 2, diametre + 2, NOIR, 1))
		end
		local f = poser(0, 0, diametre, diametre, couleur, 2)
		arrondir(f)
		table.insert(pleins, f)
	end
	local function cercle(diametre: number)
		for i = if contour then 1 else 2, 2 do
			local f = poser(0, 0, diametre, diametre, couleur, i)
			f.BackgroundTransparency = 1
			arrondir(f)
			local s = Instance.new("UIStroke")
			s.Thickness = if i == 1 then trait + 1.5 else trait
			s.Color = if i == 1 then NOIR else couleur
			s.Transparency = clair
			s.Parent = f
			if i == 2 then
				table.insert(bords, s)
			end
		end
	end

	local choix = forme or v.ViseurForme
	local ecart, long = v.ViseurEcart * k, 9 * k
	if choix == "Rond" then
		cercle((16 + v.ViseurEcart * 2) * k)
		point(math.max(5 * k, trait))
	elseif choix == "Cercle" then
		cercle((16 + v.ViseurEcart * 2) * k)
	elseif choix == "Point" then
		point(math.max((3 + v.ViseurTrait * 1.5) * k, 2))
	elseif choix == "Chevron" then
		-- La pointe est exactement là où ça tire.
		for _, s in { -1, 1 } do
			barre(s * 5 * k, 5 * k, 15 * k, trait, s * 45)
		end
	else
		for _, s in { -1, 1 } do
			barre(s * (ecart + long / 2), 0, long, trait)
			barre(0, s * (ecart + long / 2), trait, long)
		end
		if choix == "CroixPoint" then
			point(math.max(trait * 1.3, 2))
		end
	end

	local avant: boolean? = true
	return {
		Peindre = function(pret: boolean)
			if pret == avant then
				return
			end
			avant = pret
			for _, f in pleins do
				f.BackgroundColor3 = if pret then couleur else GRIS
			end
			for _, s in bords do
				s.Color = if pret then couleur else GRIS
			end
		end,
	}
end

return Reticule
