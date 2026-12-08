--!strict
-- Shared/ReceiptRing: the per-profile ring of recent PurchaseIds that makes ProcessReceipt idempotent
-- (a PurchaseId already in the SAVED ring is granted again never). Pure. Spec: tests/ReceiptRing.spec.
local ReceiptRing = {}

function ReceiptRing.has(list: { string }?, purchaseId: string): boolean
	return list ~= nil and table.find(list, purchaseId) ~= nil
end

-- Adds the id (once) and drops the oldest past `max`.
function ReceiptRing.remember(list: { string }, purchaseId: string, max: number)
	if not table.find(list, purchaseId) then
		table.insert(list, purchaseId)
	end
	while #list > max do
		table.remove(list, 1)
	end
end

return ReceiptRing
