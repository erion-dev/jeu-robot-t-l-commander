--[[
	Un appareil lent est reconnu (Appareil) : des effets en moins après quelques secondes de saccades, jamais pour un simple chargement,
	et le réglage du joueur passe avant tout.
	  lune run dev/tests/appareil.test.luau
]]

local ecran = require("./lib/ecran")
local rien = function() end

ecran.horloge = 100
ecran.services.RunService = { RenderStepped = { Connect = rien } }
ecran.services.UserInputService = { TouchEnabled = false, MouseEnabled = true }
local Appareil = ecran.charger("src/client/Controllers/Appareil.luau")
local changements = 0
Appareil.suivre(function(x)
	assert(x == Appareil.leger())
	changements += 1
end)
Appareil.demarrer()

local function jouer(secondes: number, images: number)
	local dt = 1 / images
	for _ = 1, secondes * images do
		ecran.horloge += dt
		Appareil.mesurer(dt)
	end
end

assert(not Appareil.leger(), "un ordinateur part avec tous les effets")
jouer(11, 15)
assert(not Appareil.leger(), "les premières secondes ne comptent pas")
jouer(60, 60)
assert(not Appareil.leger(), "à 60 images par seconde, rien ne change")
jouer(4, 20)
jouer(20, 60)
assert(not Appareil.leger(), "quelques secondes de saccades ne suffisent pas")
Appareil.mesurer(3)
jouer(10, 15)
assert(not Appareil.leger(), "après un gros chargement, on attend")
jouer(20, 20)
assert(Appareil.leger() and changements == 1, "un appareil lent est allégé")
jouer(60, 60)
assert(Appareil.leger() and changements == 1, "il ne change pas d'avis sans arrêt")
Appareil.choisir(3)
assert(not Appareil.leger(), "« Tous » : le joueur a choisi")
Appareil.choisir(2)
assert(Appareil.leger(), "« Moins » : le joueur a choisi")
Appareil.choisir(1)
assert(Appareil.leger(), "« Auto » : ce qu'on a mesuré")
print("appareil : OK")
