--!strict
-- Schéma d'un robot vu de dessus (l'avant en haut), avec l'état de chaque partie en pourcentage.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Arachnide = require(ReplicatedStorage.Shared.Robots.Arachnide)
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)
local Equilibre = require(ReplicatedStorage.Shared.Robots.Equilibre)

local EffetsController = require(script.Parent.EffetsController)

local EtatRobot = {}

local FOND = Color3.fromRGB(24, 27, 33)
local PERDU = Color3.fromRGB(70, 74, 82)
local VERT = Color3.fromRGB(60, 165, 95)
local ORANGE = Color3.fromRGB(205, 115, 25)
local ROUGE = Color3.fromRGB(205, 50, 42)

EtatRobot.Taille = Vector2.new(216, 224)

export type Schema = { Cadre: Frame, Titre: TextLabel, Tete: TextLabel, Corps: TextLabel, Pattes: { TextLabel }, Bouclier: Frame, TexteBouclier: TextLabel }

function EtatRobot.couleur(part: number): Color3
	return if part <= 0 then PERDU elseif part > 0.6 then VERT elseif part > 0.3 then ORANGE else ROUGE
end

function EtatRobot.vies(modele: Model): (number, number, { number })
	local pattes = {}
	for i, n in ((modele:GetAttribute("PattesPourcent") or "") :: string):split(",") do
		pattes[i] = tonumber(n) or 100
	end
	local tete = (modele:GetAttribute("Tete") or Combat.Tete) :: number
	local corps = (modele:GetAttribute("Corps") or Combat.Corps) :: number
	return tete / Combat.Tete, corps / Combat.Corps, pattes
end

function EtatRobot.nouveau(parent: Instance, nom: string): Schema
	local cadre = Instance.new("Frame")
	cadre.Name = nom
	cadre.Size = UDim2.fromOffset(EtatRobot.Taille.X, EtatRobot.Taille.Y)
	cadre.BackgroundColor3 = FOND
	cadre.BackgroundTransparency = 0.3
	cadre.Visible = false
	local coin = Instance.new("UICorner")
	coin.CornerRadius = UDim.new(0, 12)
	coin.Parent = cadre

	local function case(x: number, y: number, largeur: number, hauteur: number, taille: number): TextLabel
		local t = Instance.new("TextLabel")
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.new(0.5, x, 0, 112 + y)
		t.Size = UDim2.fromOffset(largeur, hauteur)
		t.BorderSizePixel = 0
		t.Font = Enum.Font.GothamBold
		t.TextSize = taille
		t.TextColor3 = Color3.new(1, 1, 1)
		t.Parent = cadre
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 6)
		c.Parent = t
		return t
	end
	local titre = case(0, -99, 200, 18, 13)
	titre.BackgroundTransparency = 1
	titre.TextTruncate = Enum.TextTruncate.AtEnd
	local pattes = {}
	for i in Arachnide.Pattes do
		local pied = Equilibre.pied(i)
		pattes[i] = case(pied.X * 15, pied.Z * 11.5, 46, 20, 12)
	end
	-- Vie du bouclier : une barre sous le robot.
	local fond = case(0, 98, 196, 18, 12)
	fond.BackgroundColor3 = Color3.fromRGB(55, 60, 70)
	fond.Text = ""
	local plein = Instance.new("Frame")
	plein.BorderSizePixel = 0
	plein.Parent = fond
	local rond = Instance.new("UICorner")
	rond.CornerRadius = UDim.new(0, 6)
	rond.Parent = plein
	local texte = case(0, 98, 196, 18, 12)
	texte.BackgroundTransparency = 1
	texte.TextStrokeTransparency = 0.5
	texte.ZIndex = 2
	local schema = {
		Cadre = cadre,
		Titre = titre,
		Tete = case(0, -13, 118, 24, 14),
		Corps = case(0, 14, 118, 24, 14),
		Pattes = pattes,
		Bouclier = plein,
		TexteBouclier = texte,
	}
	cadre.Parent = parent
	return schema
end

-- Vie du bouclier (0 à 1), et s'il est brisé.
function EtatRobot.bouclier(modele: Model): (number, boolean)
	return ((modele:GetAttribute("Bouclier") or Combat.Bouclier.Vie) :: number) / Combat.Bouclier.Vie, modele:GetAttribute("BouclierCasse") == true
end

-- Remplit une barre de bouclier : grise tant qu'il est brisé.
function EtatRobot.remplir(plein: Frame, part: number, casse: boolean)
	plein.Size = UDim2.fromScale(math.clamp(part, 0, 1), 1)
	plein.BackgroundColor3 = if casse then Color3.fromRGB(120, 126, 138) else EffetsController.couleurBouclier(part)
end

-- Affiche l'état d'un robot ; nil cache le schéma.
function EtatRobot.montrer(schema: Schema, modele: Model?, titre: string)
	schema.Cadre.Visible = modele ~= nil
	if not modele then
		return
	end
	schema.Titre.Text = titre
	local tete, corps, pattes = EtatRobot.vies(modele)
	schema.Tete.Text = `Tête {math.ceil(tete * 100)} %`
	schema.Tete.BackgroundColor3 = EtatRobot.couleur(tete)
	schema.Corps.Text = `Corps {math.ceil(corps * 100)} %`
	schema.Corps.BackgroundColor3 = EtatRobot.couleur(corps)
	local part, casse = EtatRobot.bouclier(modele)
	EtatRobot.remplir(schema.Bouclier, part, casse)
	schema.TexteBouclier.Text = if modele:GetAttribute("Etourdi") then "SONNÉ" elseif casse then `Bouclier brisé {math.ceil(part * 100)} %` else `Bouclier {math.ceil(part * 100)} %`
	for i, case in schema.Pattes do
		local n = pattes[i] or 100
		case.Text = if n <= 0 then "—" else `{n} %`
		case.BackgroundColor3 = EtatRobot.couleur(n / 100)
		case.BackgroundTransparency = if n <= 0 then 0.5 else 0
	end
end

return EtatRobot
