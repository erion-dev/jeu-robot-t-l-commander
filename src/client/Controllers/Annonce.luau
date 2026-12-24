--!strict
-- Nom de la carte à l'arrivée : il s'écrit, puis s'efface en entier. Tout est dans un seul CanvasGroup : le contour des lettres disparaît avec elles, et
-- rien ne reste en transparence à l'écran.

local TweenService = game:GetService("TweenService")
local Habillage = require(script.Parent.Habillage)

local Annonce = {}

Annonce.Duree = 2 -- secondes à l'écran
local ENTREE, SORTIE = 0.4, 0.5
local groupe: CanvasGroup
local titre: TextLabel
local sousTitre: TextLabel
local trait: Frame
local numero = 0 -- une nouvelle annonce, ou un nouveau départ, annule la précédente

local function ecrire(corps: number, police: Font, y: number, couleur: Color3, bord: number): TextLabel
	local t = Habillage.centrer(Habillage.texte(groupe, "", corps, police, UDim2.fromOffset(0, y), UDim2.new(1, 0, 0, corps), couleur))
	Habillage.ajuster(t, corps) -- un nom long rétrécit sur un petit écran
	Habillage.cerner(t, bord)
	return t
end

function Annonce.preparer(gui: ScreenGui)
	groupe = Instance.new("CanvasGroup")
	groupe.Name = "Annonce"
	groupe.AnchorPoint = Vector2.new(0.5, 0.5)
	groupe.Position = UDim2.fromScale(0.5, 0.3)
	groupe.Size = UDim2.new(0.86, 0, 0, 134)
	groupe.BackgroundTransparency = 1
	groupe.Visible = false
	groupe.Parent = gui
	titre = ecrire(76, Habillage.Polices.Choc, 2, Habillage.Couleurs.Blanc, 3)
	trait = Habillage.filet(groupe, UDim2.new(0.5, 0, 0, 87), UDim2.new(), true)
	trait.AnchorPoint = Vector2.new(0.5, 0)
	sousTitre = ecrire(28, Habillage.Polices.Gras, 100, Color3.fromRGB(255, 205, 160), 2)
end

function Annonce.cacher()
	numero += 1
	groupe.Visible = false
end

function Annonce.montrer(nom: string, texte: string)
	numero += 1
	local ici = numero
	titre.Text, sousTitre.Text = nom, texte
	local function fondre(vers: number, duree: number)
		local info = TweenInfo.new(duree, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(groupe, info, { GroupTransparency = vers }):Play()
		TweenService:Create(trait, info, { Size = UDim2.fromOffset(if vers == 0 then 420 else 0, 3) }):Play()
	end
	groupe.GroupTransparency = 1
	groupe.Visible = true
	fondre(0, ENTREE)
	task.delay(Annonce.Duree, function()
		if numero == ici then
			fondre(1, SORTIE)
			task.wait(SORTIE + 0.1)
			if numero == ici then
				groupe.Visible = false
			end
		end
	end)
end

return Annonce
