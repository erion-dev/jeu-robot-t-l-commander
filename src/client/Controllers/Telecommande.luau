--!strict
-- La télécommande à l'écran (modèle, écran allumé, manches, antenne) et les mesures d'un personnage qui la tient. Sert à la
-- cinématique (FilmController) et au public (TribuneController).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Attaches = require(Shared.Film.Attaches)
local Fiche = require(Shared.Film.TelecommandeFiche)
local Ouverture = require(Shared.Film.Ouverture)
local Posture = require(Shared.Film.Posture)
local Accent = require(Shared.Robots.Arachnide).Couleurs.Accent
local RobotPieces = require(script.Parent.RobotPieces)

local Telecommande = {}

local NOIR = Color3.fromRGB(8, 9, 12)
local BLANC = Color3.new(1, 1, 1)

type Morceau = { Part: BasePart, Place: CFrame, Segment: string, Cote: number, Neon: boolean }
export type Tele = { Modele: Model, Morceaux: { Morceau }, Ecran: BasePart, Lampe: PointLight, Texte: TextLabel, Barre: Frame, Liaison: TextLabel }

local function cadre(parent: Instance, couleur: Color3): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = couleur
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function texte(parent: Instance, contenu: string, police: Enum.Font, taille: number, couleur: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = police
	t.Text = contenu
	t.TextSize = taille
	t.TextColor3 = couleur
	t.Parent = parent
	return t
end

local function articulation(porteur: BasePart, porte: BasePart, attache: string): Posture.Lien?
	local a, b = Attaches.chercher(porteur, attache), Attaches.chercher(porte, attache)
	if a and b then
		return { Parent = porteur.Name, Dans = Attaches.dans(a).Position, Ici = Attaches.dans(b).Position }
	end
	for _, m in porte:GetChildren() do
		if m:IsA("Motor6D") and m.Part0 == porteur and m.Part1 == porte then
			return { Parent = porteur.Name, Dans = m.C0.Position, Ici = m.C1.Position }
		end
	end
	return nil
end

-- Articulations de ce personnage ; nil : personnage inconnu, ou pas encore entier.
function Telecommande.mesurer(personnage: Model): Posture.Gabarit?
	if personnage:FindFirstChild("Torso") then
		return Posture.R6
	end
	local liens: { [string]: Posture.Lien } = {}
	for _, x in Posture.Chaine do
		local porte, porteur = personnage:FindFirstChild(x[1]), personnage:FindFirstChild(x[2])
		if not (porte and porteur and porte:IsA("BasePart") and porteur:IsA("BasePart")) then
			return nil
		end
		local lien = articulation(porteur, porte, x[3])
		if not lien then
			return nil
		end
		liens[x[1]] = lien
	end
	local pied = personnage:FindFirstChild("LeftFoot")
	return if pied and pied:IsA("BasePart") then Posture.gabarit(liens, pied.Size.Y / 2) else nil
end

-- Copie de la télécommande, `k` fois sa taille ; nil si le modèle n'arrive pas.
function Telecommande.prendre(k: number): Tele?
	local source = ReplicatedStorage:WaitForChild("ModelesRobots"):WaitForChild("Telecommande", 6)
	if not source then
		return nil
	end
	local modele = Instance.new("Model")
	modele.Name = "Telecommande"
	local morceaux: { Morceau } = {}
	for _, fiche in Fiche.Pieces do
		local piece = source:WaitForChild(fiche.Nom, 4) :: BasePart?
		if not piece then
			return nil
		end
		if piece:GetAttribute("Texturee") then
			piece:WaitForChild("Surface", 4)
		end
		local place = piece:GetAttribute("Place") :: CFrame
		for _, cote in if fiche.Segment == "Manche" then { 1, -1 } else { 0 } do
			local copie = piece:Clone()
			copie.Size *= k
			copie.Parent = modele
			table.insert(morceaux, { Part = copie, Place = place.Rotation + place.Position * k, Segment = fiche.Segment, Cote = cote, Neon = copie.Material == Enum.Material.Neon })
		end
	end
	-- Écran : la face avant de cette plaque regarde vers le haut de la télécommande.
	local ecran = RobotPieces.forme(modele, Enum.PartType.Block, Vector3.new(Fiche.Ecran.Taille.X * k, Fiche.Ecran.Taille.Y * k, 0.01), Color3.fromRGB(16, 9, 4), Enum.Material.SmoothPlastic)
	local lampe = Instance.new("PointLight")
	lampe.Color = Accent
	lampe.Range = 7
	lampe.Brightness = 0
	lampe.Parent = ecran
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(540, 282)
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.Parent = ecran
	local fond = cadre(gui, Color3.fromRGB(26, 13, 4))
	fond.Size = UDim2.fromScale(1, 1)
	local nom = texte(fond, "MECHA ROBOTNICS", Enum.Font.GothamBlack, 44, Accent)
	nom.Size = UDim2.new(1, 0, 0, 90)
	local barre = cadre(fond, Accent)
	barre.Position = UDim2.fromOffset(40, 122)
	barre.Size = UDim2.fromOffset(0, 26)
	local contour = cadre(fond, NOIR)
	contour.BackgroundTransparency = 1
	contour.Position = UDim2.fromOffset(34, 116)
	contour.Size = UDim2.fromOffset(472, 38)
	local bord = Instance.new("UIStroke")
	bord.Color = Accent
	bord.Thickness = 3
	bord.Parent = contour
	local liaison = texte(fond, "", Enum.Font.GothamBold, 40, BLANC)
	liaison.Position = UDim2.fromOffset(0, 178)
	liaison.Size = UDim2.new(1, 0, 0, 70)
	return { Modele = modele, Morceaux = morceaux, Ecran = ecran, Lampe = lampe, Texte = nom, Barre = barre, Liaison = liaison }
end

-- Place chaque morceau pour cette image du film (ou du public) : `parts` et `places` se remplissent, à déplacer d'un coup.
function Telecommande.tenir(t: Tele, x: Ouverture.Tele, k: number, parts: { BasePart }, places: { CFrame })
	for _, m in t.Morceaux do
		local ici = x.Cadre
		if m.Segment == "Manche" then
			local pousse = if m.Cote > 0 then x.MancheD else x.MancheG
			ici *= CFrame.new(Fiche.Manche.X * m.Cote * k, Fiche.Manche.Y * k, Fiche.Manche.Z * k) * CFrame.Angles(-0.55 * pousse.Y, 0, -0.4 * pousse.X)
		elseif m.Segment == "Bouton" then
			ici *= CFrame.new((Fiche.Bouton - Vector3.new(0, 0.07 * x.Bouton, 0)) * k)
		elseif m.Segment == "Antenne" then
			ici *= CFrame.new((Fiche.Antenne + Vector3.new(0, 0, Fiche.Course * (1 - x.Antenne))) * k)
		end
		table.insert(parts, m.Part)
		table.insert(places, ici * m.Place)
		if m.Neon then
			local allume = x.Ecran > 0
			m.Part.Material = if allume then Enum.Material.Neon else Enum.Material.SmoothPlastic
			m.Part.Color = if allume then Accent else Accent:Lerp(NOIR, 0.55)
		end
	end
	table.insert(parts, t.Ecran)
	table.insert(places, x.Cadre * CFrame.new(Fiche.Ecran.Place * k) * CFrame.fromMatrix(Vector3.zero, -Vector3.xAxis, -Vector3.zAxis, -Vector3.yAxis))
	t.Texte.TextTransparency = if x.Ecran > 0.02 then 0 else 1
	t.Barre.Size = UDim2.fromOffset(460 * math.clamp(x.Ecran * 1.15, 0, 1), 26)
	t.Liaison.Text = if x.Ecran <= 0.02 then "" elseif x.Ecran < 0.9 then "RECHERCHE…" else "ROBOT CONNECTÉ"
	t.Lampe.Brightness = 1.1 * x.Ecran
end

return Telecommande
