--!strict
-- ToastQueue.spec: max 3 visible (Game Bible 31), order kept, duplicates dropped, queue bounded.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ToastQueue = require(ReplicatedStorage.Shared.UI.ToastQueue)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local T = require(script.Parent.T)

return function(t: T.Context)
	t.eq(Theme.Motion.Toast.Max, 3, "tokens: max 3 toasts")
	local q = ToastQueue.new(3, 2)
	local a = { text = "a", kind = "Info" }
	t.eq(ToastQueue.push(q, a), "show", "1st shows")
	t.eq(ToastQueue.push(q, { text = "b", kind = "Info" }), "show", "2nd shows")
	t.eq(ToastQueue.push(q, { text = "c", kind = "Info" }), "show", "3rd shows")
	t.eq(ToastQueue.push(q, { text = "d", kind = "Info" }), "queued", "4th waits")
	t.eq(ToastQueue.push(q, { text = "a", kind = "Good" }), "dropped", "same text as a visible toast is dropped")
	t.eq(ToastQueue.push(q, { text = "d", kind = "Info" }), "dropped", "same text as a waiting toast is dropped")
	ToastQueue.push(q, { text = "e", kind = "Info" })
	ToastQueue.push(q, { text = "f", kind = "Info" })
	t.eq(#q.queue, 2, "queue bounded (oldest dropped)")
	local nextItem = ToastQueue.finish(q, a)
	t.eq(nextItem and nextItem.text, "e", "finishing one shows the next waiting")
	t.eq(#q.visible, 3, "still 3 visible")
end
