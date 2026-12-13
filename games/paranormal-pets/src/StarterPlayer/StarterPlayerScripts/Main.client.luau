--!strict
-- Paranormal Pets overlay of kit Main.client: same file, game controllers in ORDER instead of TableKit/SimKit.
-- StarterPlayer/StarterPlayerScripts/Main.client: the ONLY client script. Boots every controller in ORDER through
-- Shared/Boot (require each in pcall, warn about modules missing from ORDER, Init all, then Start all, each in pcall).
-- Waits for the authored screens first: StarterGui is copied into PlayerGui only when the character first spawns,
-- which took > 10 s on busy race-ducks servers (#124-#126), and controllers look screens up by name.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

ReplicatedStorage:WaitForChild("Shared") -- controllers index ReplicatedStorage.Shared directly after this

local Boot = require(ReplicatedStorage.Shared.Boot)
local UIConfig = require(ReplicatedStorage.Shared.Config.UI)

-- Data and sound first (UI reads them), then scaling, button feedback, screens, toasts, number juice, popup manners,
-- purchases. Genre controllers go after PurchaseController.
local ORDER = {
	"DataController",
	"SoundController",
	"UIController",
	"ButtonFx",
	"Screens",
	"Toasts",
	"CountUp",
	"FlyToCounter",
	"PopupGate",
	"PurchaseController",
	"ShopController", -- the generic Shop screen: tabs, product rows from Config/Products, kit-registered tabs
	-- Paranormal Pets controllers (TableKit and SimKit are not used by this game)
	"Pets/LoadingController", -- the cover screen first: nothing may pop in
	"Pets/IntroController", -- first-join intro cutscene as the first cover lifts (Config/Intro)
	"Pets/SkinController", -- the voxel UI kit on every screen, sign and prompt (Config/UISkin)
	"Pets/DogController",
	"Pets/CameraController",
	"Pets/CarryController",
	"Pets/NoiseController",
	"Pets/ExpeditionController",
	"Pets/GhostController",
	"Pets/ResultsController",
	"Pets/FormsController",
	"Pets/GlitchController", -- the GL1TCH event: screen flicker, portal glow, countdown
	"Pets/AudioController", -- music and sound effects (ids in Config/Audio)
	"Pets/EscapeController", -- the rare-grab alarm and the "boat leaves at dawn" escape
	"Pets/RingmasterController", -- the carnival Ringmaster's spotlight (Config/Lamplighter.Ringmaster.Spotlight)
	"Pets/HuntedController", -- a soft red heartbeat on screen while a monster is after you (Config/Hunted)
	"Pets/MonsterCardController", -- who the monster is and his one rule, when a night starts (Config/Hunted.Card)
	"Pets/TutorialController", -- the first-night checklist with the exact buttons (Config/Tutorial)
	"Pets/LightConeController", -- the Lamplighter's light: his vision cone as a beam from his lamp ("stay out of his light")
	"Pets/WeekController", -- the Moon Week: "Night 3 of 5" chip and the Full Moon banner
	"Pets/SeaEelController", -- the ghost eel: the warning ring and the leap
	"Pets/WaterController", -- the pixel sea: drifts the two water textures
	"Pets/SettingsController", -- the Settings panel (Reduce Flashing, Music and Sounds sliders)
	"Pets/SoundMixController", -- every Sound in the Music or Sfx group, set from the sliders
	"Pets/BoatController", -- steering the bank boat
	"Pets/LampController", -- spins the lighthouse lamp
	"Pets/PartyController", -- squad signs over the portals
	"Pets/VineController", -- the greenhouse's vine walls shrink from a lantern's light
	"Pets/TideController", -- the lighthouse tide water, tide clock, storm and lamp-beam warning
	"Pets/RidesController", -- turns the carnival's rides smoothly on your screen
	"Pets/PetTraitController", -- the map's pet trait: the worry line, floating balloons
	"Pets/StoryController", -- the monsters talk: speech bubbles over the Lamplighter and the Ringmaster (Config/Story.Barks)
	"Pets/OldWickController", -- Old Wick, the ghost dog by the lobby spawn who tells new dogs how to play
	"Pets/LobbySignsController", -- PLAY! over the next portal, locks over locked ones (Config/UISkin.LobbySigns)
	"Pets/MemoriesController", -- Wick's memories page on the Pet Book, and the story's ending (Config/Story.Memories / Ending)
	"Pets/GuideController", -- first-night arrow, combo chip, Scout vision
	"Pets/OnboardingController", -- new players: unlock cards, just-in-time tips, the first catch
	"Pets/DoghouseController", -- the lobby Doghouse: perks and map stars
	"Pets/ComebackController", -- the lobby Gifts button: daily gifts, Pet of the Week (Config/Comeback)
	"Pets/PackController", -- the lobby Friends button: invite, join a friend, the Pack bonus
	"Pets/SquadController", -- lobby squads: the invite card and the squad chip (Config/Squad)
	"Pets/FxController", -- loot sparkle, Golden Bone glow
	"Pets/MarkerController", -- bank coin while carrying, loot name tag, carry chip
	"Pets/HudLayoutController", -- phones: packs the HUD buttons into rails, one centre line (Config/HudLayout)
	"Pets/CageController", -- spook cages: spinning dial, unlock bar, lock sounds
	"Pets/JuiceController", -- flying coins, pool punch and camera shake on bank and grab
	"Pets/AnimController", -- dog, creature and Lamplighter animation
	"Pets/HollowController", -- Pawprint Hollow: your rescued pets wander your lobby plot (Config/Hollow)
	"Pets/AdminController", -- Studio-only skin bar for testing
}

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local started = os.clock()
local hud = playerGui:WaitForChild("HUD", UIConfig.AuthoredWaitSeconds)
while hud == nil and os.clock() - started < 120 do
	warn(`[Boot] client: waiting for PlayerGui.HUD ({math.floor(os.clock() - started)} s): character not spawned yet?`)
	hud = playerGui:WaitForChild("HUD", UIConfig.AuthoredWaitSeconds)
end
if hud == nil then
	warn("[Boot] client: PlayerGui.HUD never arrived. Author a ScreenGui named HUD in StarterGui (Enabled, ResetOnSpawn = false).")
end

Boot.run(script.Parent:WaitForChild("Controllers"), ORDER, "client", 10)
