--!strict
-- Shared/Config/Flags: live kill switches (Game Bible 5, 54). Data only. `Defaults` is the state with no live
-- override; FlagService stores only overrides (DataStore, pushed to every server over MessagingService) and mirrors
-- every flag to clients as the ReplicatedStorage attribute `Flag_<Name>` (display only: servers decide).
-- Ship risky or unfinished work behind a flag set to false. From race-ducks Config/Flags.
local Flags = {
	Defaults = {
		Purchases = true, -- master switch for new Robux prompts (paid receipts are ALWAYS granted)
		Shop = true, -- the in-game shop panel and its buttons
		Analytics = true, -- turn off to stop all analytics calls (budget emergencies)
		AdminPanel = true, -- AdminService commands (admins only either way)
		SoftShutdown = true, -- holding-server soft shutdown on close
	} :: { [string]: boolean },

	DataStoreName = "LiveFlags",
	DataStoreKey = "Overrides",
	MessagingTopic = "LiveFlags",
	RefreshSeconds = 60, -- re-read overrides this often even without a message (MessagingService is best effort)
	OffMessage = "That's switched off for a moment. Try again soon!",
}

return Flags
