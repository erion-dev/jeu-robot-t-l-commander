--!strict
-- Montre le viseur choisi par le joueur, au centre d'un cadre : en jeu, et en petit dans les paramètres. Le dessin vient de `Viseur`
-- (pur) ; ici on le pose à l'écran, avec sa couleur, son contour, l'image Roblox du joueur et ses mouvements.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Viseurs = require(ReplicatedStorage.Shared.Assets).Viseurs
local Preferences = require(ReplicatedStorage.Shared.Reglages.Preferences)
local Viseur = require(ReplicatedStorage.Shared.Reglages.Viseur)

local Reticule = {}

local NOIR = Color3.fromRGB(10, 11, 14)
local BLANC = Color3.new(1, 1, 1)
local GRIS = Color3.fromRGB(130, 134, 142)
local TOUR = 1.8 -- degrés par seconde pour 1 de « tourne »
local OUVRE = 14 -- écart en plus, à fond, à la taille 100
local SAUT = 16 -- points : ce que le viseur monte au tir, à fond
-- Halo : des copies plus larges et presque transparentes sous le dessin. Élargie de, transparence.
local HALOS = { { 3, 0.72 }, { 7, 0.86 }, { 12, 0.93 } }

-- `Rayon` : place prise autour du centre. `Peindre` : gris pendant la recharge. `Avancer` : à chaque image, `ouvre` de 0 à 1.
-- `Peindre` prend aussi : vise-t-on un ennemi ? `Tirer` : le coup part.
export type Reticule = { Rayon: number, Peindre: (pret: boolean, ennemi: boolean?) -> (), Avancer: (dt: number, ouvre: number) -> (), Tirer: () -> () }

-- Une image de notre galerie est à nous ; celle d'un joueur est souvent un « décal », que Roblox ne montre que par sa vignette.
function Reticule.notre(id: number): boolean
	for _, notre in Viseurs :: any do
		if notre == id then
			return true
		end
	end
	return false
end

function Reticule.adresse(id: number): string
	return string.format(if Reticule.notre(id) then "rbxassetid://%d" else "rbxthumb://type=Asset&id=%d&w=420&h=420", id)
end

local function arcEnCiel(): Color3
	return Color3.fromHSV(os.clock() * 0.22 % 1, 0.8, 1)
end

-- `forme` : autre que celle des réglages (vignettes du menu). `echelle` : part de la taille.
function Reticule.dessiner(parent: GuiObject, v: Preferences.Valeurs, forme: string?, echelle: number?): Reticule
	for _, enfant in parent:GetChildren() do
		if enfant.Name == "Reticule" then
			enfant:Destroy()
		end
	end
	local cadre = Instance.new("Frame")
	cadre.Name = "Reticule"
	cadre.AnchorPoint = Vector2.new(0.5, 0.5)
	cadre.Position = UDim2.fromScale(0.5, 0.5)
	cadre.Size = UDim2.fromOffset(100, 100)
	cadre.BackgroundTransparency = 1
	cadre.Parent = parent
	local echelleCadre = Instance.new("UIScale")
	echelleCadre.Parent = cadre

	local function teinte(nom: string?): Color3
		if (nom or v.ViseurCouleur) == "ArcEnCiel" then
			return arcEnCiel()
		end
		local r, g, b = Preferences.couleur(v, nom)
		return Color3.fromRGB(r, g, b)
	end
	local nomPoint = if v.ViseurPointCouleur == Preferences.Pareil then nil else v.ViseurPointCouleur
	local nomBord = if v.ViseurContourCouleur == Preferences.Pareil then nil else v.ViseurContourCouleur
	local nomEnnemi = if v.ViseurEnnemi == Preferences.Pareil then nil else v.ViseurEnnemi
	local change = v.ViseurCouleur == "ArcEnCiel" or nomPoint == "ArcEnCiel" or (nomBord == "ArcEnCiel" and v.ViseurContour > 0) or nomEnnemi == "ArcEnCiel"
	local couleur, couleurPoint = teinte(), teinte(nomPoint)
	-- Sauf demande, un viseur presque noir a un contour clair, les autres un contour noir.
	local bord = if nomBord then teinte(nomBord) elseif couleur.R * 0.3 + couleur.G * 0.59 + couleur.B * 0.11 < 0.2 then BLANC else NOIR
	local clair = 1 - v.ViseurOpacite / 100
	local contour = v.ViseurContour
	local trace = Viseur.tracer(v, forme, echelle)
	local epais = math.max(v.ViseurTrait * math.max(v.ViseurTaille / 100 * (echelle or 1), 0.6), 1)

	type Pose = { Objet: Frame, Piece: Viseur.Piece, Large: number, Haut: number }
	local poses: { Pose } = {}
	local peints: { { Objet: Frame | UIStroke, Point: boolean } } = {}
	local bords: { Frame | UIStroke } = {}

	local function poser(piece: Viseur.Piece, plus: number, dessus: boolean, halo: number?): Frame
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.new(0.5, piece.X, 0.5, piece.Y)
		f.Size = UDim2.fromOffset(piece.Large + plus, piece.Haut + plus)
		f.Rotation = piece.Angle
		f.BackgroundColor3 = bord
		f.BackgroundTransparency = halo or clair
		f.BorderSizePixel = 0
		f.ZIndex = if halo then 1 elseif piece.Point then (if dessus then 5 else 4) elseif dessus then 3 else 2
		if piece.Genre ~= "Barre" or halo then
			local coin = Instance.new("UICorner")
			coin.CornerRadius = UDim.new(1, 0)
			coin.Parent = f
		end
		f.Parent = cadre
		table.insert(poses, { Objet = f, Piece = piece, Large = piece.Large + plus, Haut = piece.Haut + plus })
		return f
	end
	local function tour(f: Frame, epaisseur: number, halo: number?): UIStroke
		f.BackgroundTransparency = 1
		local s = Instance.new("UIStroke")
		s.Thickness = epaisseur
		s.Color = bord
		s.Transparency = halo or clair
		s.Parent = f
		return s
	end
	if v.ViseurHalo > 0 and not forme then
		for _, h in HALOS do
			local large = h[1] * math.clamp(v.ViseurTaille / 100, 0.7, 2)
			local voile = 1 - (1 - h[2]) * v.ViseurHalo / 100 * v.ViseurOpacite / 100
			for _, piece in trace.Pieces do
				if piece.Genre == "Cercle" then
					table.insert(peints, { Objet = tour(poser(piece, -large, false, voile), epais + large, voile), Point = false })
				else
					table.insert(peints, { Objet = poser(piece, large, false, voile), Point = piece.Point })
				end
			end
		end
	end
	for _, piece in trace.Pieces do
		if piece.Genre == "Cercle" then
			if contour > 0 then
				table.insert(bords, tour(poser(piece, -2 * contour, false), epais + 2 * contour))
			end
			table.insert(peints, { Objet = tour(poser(piece, 0, true), epais), Point = false })
		else
			if contour > 0 then
				table.insert(bords, poser(piece, 2 * contour, false))
			end
			table.insert(peints, { Objet = poser(piece, 0, true), Point = piece.Point })
		end
	end

	-- L'image du joueur. Tant que Roblox ne l'a pas donnée (ou s'il la refuse), un point garde la visée.
	local image: ImageLabel? = nil
	local cote = trace.Image or 0
	local ouvreMax = v.ViseurBouge / 100 * OUVRE * (if trace.Image then math.max(cote / 80, 1) else v.ViseurTaille / 100)
	if trace.Image then
		local i = Instance.new("ImageLabel")
		i.AnchorPoint = Vector2.new(0.5, 0.5)
		i.Position = UDim2.fromScale(0.5, 0.5)
		i.Size = UDim2.fromOffset(cote, cote)
		i.Rotation = v.ViseurRotation
		i.BackgroundTransparency = 1
		i.ScaleType = Enum.ScaleType.Fit
		i.ImageTransparency = clair
		i.Image = Reticule.adresse(v.ViseurImage)
		i.ZIndex = 3
		i.Parent = cadre
		image = i
		local secours = Instance.new("Frame")
		secours.AnchorPoint = Vector2.new(0.5, 0.5)
		secours.Position = UDim2.fromScale(0.5, 0.5)
		secours.Size = UDim2.fromOffset(6, 6)
		secours.BackgroundColor3 = couleur
		secours.BorderSizePixel = 0
		secours.ZIndex = 1
		secours.Visible = not i.IsLoaded
		secours.Parent = cadre
		local coin = Instance.new("UICorner")
		coin.CornerRadius = UDim.new(1, 0)
		coin.Parent = secours
		i:GetPropertyChangedSignal("IsLoaded"):Connect(function()
			secours.Visible = not i.IsLoaded
		end)
	end

	local pretAvant, viseAvant = true, false
	local couleurEnnemi = if nomEnnemi then teinte(nomEnnemi) else nil
	local function mettre(objet: Frame | UIStroke, c: Color3)
		if objet:IsA("UIStroke") then
			objet.Color = c
		else
			(objet :: Frame).BackgroundColor3 = c
		end
	end
	local function peindre()
		local vif = pretAvant or not v.ViseurGris
		for _, x in peints do
			mettre(x.Objet, if not vif then GRIS elseif viseAvant then couleurEnnemi or couleur elseif x.Point then couleurPoint else couleur)
		end
		if image then
			image.ImageColor3 = if not vif then GRIS elseif viseAvant then couleurEnnemi or couleur elseif v.ViseurImageCouleur then couleur else BLANC
		end
	end
	peindre()

	local ecartAvant = 0
	local saut = 0
	return {
		Rayon = trace.Rayon,
		Peindre = function(pret: boolean, ennemi: boolean?)
			local vise = ennemi == true and couleurEnnemi ~= nil
			if pret ~= pretAvant or vise ~= viseAvant then
				pretAvant, viseAvant = pret, vise
				peindre()
			end
		end,
		Tirer = function()
			saut = v.ViseurRecul / 100
		end,
		Avancer = function(dt: number, ouvre: number)
			if v.ViseurTourne ~= 0 then
				cadre.Rotation = (cadre.Rotation + v.ViseurTourne * TOUR * dt) % 360
			end
			if change then
				couleur, couleurPoint = teinte(), teinte(nomPoint)
				couleurEnnemi = if nomEnnemi then teinte(nomEnnemi) else nil
				peindre()
				if nomBord == "ArcEnCiel" then
					bord = arcEnCiel()
					for _, b in bords do
						mettre(b, bord)
					end
				end
			end
			if v.ViseurBat > 0 or saut > 0 then
				saut = if saut > 0.01 then saut * math.exp(-9 * dt) else 0
				-- Deux coups rapprochés puis un repos, comme un cœur.
				local t = os.clock() * 1.15 % 1
				local coeur = math.max(math.sin(math.min(t / 0.22, 1) * math.pi), 0.7 * math.sin(math.clamp((t - 0.26) / 0.24, 0, 1) * math.pi))
				echelleCadre.Scale = 1 + v.ViseurBat / 100 * 0.35 * coeur + saut * 0.35
				cadre.Position = UDim2.new(0.5, 0, 0.5, -saut * SAUT)
			end
			local ecart = math.clamp(ouvre, 0, 1) * ouvreMax
			if math.abs(ecart - ecartAvant) < 0.1 and (ecart > 0 or ecartAvant == 0) then
				return
			end
			ecartAvant = ecart
			for _, x in poses do
				local piece = x.Piece
				if piece.Genre == "Cercle" then
					x.Objet.Size = UDim2.fromOffset(x.Large + ecart * 2, x.Haut + ecart * 2)
				elseif not piece.Point then
					x.Objet.Position = UDim2.new(0.5, piece.X + piece.VX * ecart, 0.5, piece.Y + piece.VY * ecart)
				end
			end
			if image then
				image.Size = UDim2.fromOffset(cote + ecart * 2, cote + ecart * 2)
			end
		end,
	}
end

return Reticule
