--!strict
-- ReceiptRing.spec: the PurchaseId ring that makes ProcessReceipt idempotent.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ReceiptRing = require(ReplicatedStorage.Shared.ReceiptRing)
local T = require(script.Parent.T)

return function(t: T.Context)
	local ring: { string } = {}
	t.ok(not ReceiptRing.has(ring, "a"), "empty ring")
	t.ok(not ReceiptRing.has(nil, "a"), "nil ring (old save) is empty")
	ReceiptRing.remember(ring, "a", 3)
	ReceiptRing.remember(ring, "a", 3)
	t.eq(#ring, 1, "remembering twice keeps one")
	ReceiptRing.remember(ring, "b", 3)
	ReceiptRing.remember(ring, "c", 3)
	ReceiptRing.remember(ring, "d", 3)
	t.eq(#ring, 3, "capped at max")
	t.ok(not ReceiptRing.has(ring, "a"), "oldest dropped")
	t.ok(ReceiptRing.has(ring, "d"), "newest kept")
end
