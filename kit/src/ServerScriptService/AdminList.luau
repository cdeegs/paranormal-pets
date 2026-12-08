--!strict
-- ServerScriptService/AdminList: who may use AdminService commands on LIVE servers. Server-only (never put this in
-- ReplicatedStorage: clients can read everything there). Studio play sessions are always admin for testing.
-- Only Julian edits this list.
return {
	UserIds = {
		-- [123456789] = "Julian",
	} :: { [number]: string },
	-- The place owner (game.CreatorId, when the game is owned by a user) is always an admin.
	OwnerIsAdmin = true,
}
