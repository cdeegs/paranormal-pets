--!strict
-- PurchaseController: Robux buttons by attribute (kit extension of the name contract):
--   Product="<Key>" (Config/Products.Items) -> asks the server (RequestPurchase); the server checks flags/policy and
--                                             prompts. The grant happens only in the server's ProcessReceipt.
--   Pass="<Key>" (Config/Products.Passes)  -> PromptGamePassPurchase; the server verifies ownership with Roblox.
-- The button's `Label` shows the LIVE price from MarketplaceService:GetProductInfoAsync (regional/optimized pricing,
-- Game Bible 48d), the Config price only as a fallback, "Soon" while the Id is 0 (live), "Owned" for owned passes.
-- Celebration (toast + sound) only on PurchaseGranted, which the server sends after the save is confirmed.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local ButtonFx = require(script.Parent.ButtonFx)
local Toasts = require(script.Parent.Toasts)
local SoundController = require(script.Parent.SoundController)

local DEBOUNCE_SECONDS = 1

local PurchaseController = {}

local priceCache: { [number]: number } = {}
local bound: { [GuiButton]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function setLabel(button: GuiButton, text: string)
	local label = button:FindFirstChild("Label")
	if label ~= nil and label:IsA("TextLabel") then
		(label :: TextLabel).Text = text
	end
end

local function livePrice(id: number, infoType: Enum.InfoType, fallback: number): number
	local cached = priceCache[id]
	if cached then
		return cached
	end
	local ok, info = pcall(function(): { [string]: any }
		return MarketplaceService:GetProductInfoAsync(id, infoType)
	end)
	local price: unknown = if ok and type(info) == "table" then info.PriceInRobux else nil
	if type(price) == "number" then
		priceCache[id] = price
		return price
	end
	return fallback
end

local function showPassState(button: GuiButton, key: string, def: Products.Pass)
	local player = Players.LocalPlayer
	local owned: unknown = player:GetAttribute("Pass_" .. key)
	if owned == true then
		setLabel(button, "Owned")
		ButtonFx.setBlocked(button, true)
	elseif def.Id == 0 then
		setLabel(button, "Soon")
	else
		task.spawn(function()
			setLabel(button, Format.commas(livePrice(def.Id, Enum.InfoType.GamePass, def.Price)))
		end)
	end
end

local function bind(inst: Instance)
	if not inst:IsA("GuiButton") then
		return
	end
	local button = inst :: GuiButton
	local productKey: unknown = button:GetAttribute("Product")
	local passKey: unknown = button:GetAttribute("Pass")
	if bound[button] or (type(productKey) ~= "string" and type(passKey) ~= "string") then
		return
	end
	bound[button] = true
	local busy = false
	local function debounce(): boolean
		if busy then
			return false
		end
		busy = true
		task.delay(DEBOUNCE_SECONDS, function()
			busy = false
		end)
		return true
	end

	if type(productKey) == "string" then
		local def = Products.Items[productKey]
		if def == nil then
			warn(`[Purchase] {button:GetFullName()} has Product="{productKey}", which is not in Config/Products.Items`)
			return
		end
		if def.Id == 0 then
			setLabel(button, if RunService:IsStudio() then "Test" else "Soon")
		else
			task.spawn(function()
				setLabel(button, Format.commas(livePrice(def.Id, Enum.InfoType.Product, def.Price)))
			end)
		end
		button.Activated:Connect(function()
			if button.Active and debounce() then
				Net.Client.fire("RequestPurchase", productKey)
			end
		end)
	elseif type(passKey) == "string" then
		local def = Products.Passes[passKey]
		if def == nil then
			warn(`[Purchase] {button:GetFullName()} has Pass="{passKey}", which is not in Config/Products.Passes`)
			return
		end
		showPassState(button, passKey, def)
		Players.LocalPlayer:GetAttributeChangedSignal("Pass_" .. passKey):Connect(function()
			showPassState(button, passKey, def)
		end)
		button.Activated:Connect(function()
			if button.Active and def.Id ~= 0 and debounce() then
				MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, def.Id)
			end
		end)
	end
end

function PurchaseController.Init(_self: any) end

function PurchaseController.Start(_self: any)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, inst in playerGui:GetDescendants() do
		bind(inst)
	end
	playerGui.DescendantAdded:Connect(bind)
	Net.Client.on("PurchaseGranted", function(_key: string, name: string)
		Toasts.show(`{name} unlocked!`, "Reward")
		SoundController.play("Purchase")
	end)
end

return PurchaseController
