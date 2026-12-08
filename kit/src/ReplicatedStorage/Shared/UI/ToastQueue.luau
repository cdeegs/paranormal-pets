--!strict
-- Shared/UI/ToastQueue: at most `max` toasts on screen (Game Bible 31: <= 3), the rest wait in order; a toast with
-- the same text as one already showing or waiting is dropped (no "Saved! Saved! Saved!"). Pure; the Toasts controller
-- does the Instances. Spec: tests/ToastQueue.spec.
export type Item = { text: string, kind: string }
export type State = { visible: { Item }, queue: { Item }, max: number, maxQueued: number }
export type PushResult = "show" | "queued" | "dropped"

local ToastQueue = {}

function ToastQueue.new(max: number, maxQueued: number): State
	return { visible = {}, queue = {}, max = max, maxQueued = maxQueued }
end

local function contains(list: { Item }, text: string): boolean
	for _, item in list do
		if item.text == text then
			return true
		end
	end
	return false
end

function ToastQueue.push(state: State, item: Item): PushResult
	if contains(state.visible, item.text) or contains(state.queue, item.text) then
		return "dropped"
	end
	if #state.visible < state.max then
		table.insert(state.visible, item)
		return "show"
	end
	table.insert(state.queue, item)
	while #state.queue > state.maxQueued do
		table.remove(state.queue, 1)
	end
	return "queued"
end

-- A visible toast finished. Returns the next item to show now, if any.
function ToastQueue.finish(state: State, item: Item): Item?
	local index = table.find(state.visible, item)
	if index then
		table.remove(state.visible, index)
	end
	local nextItem = table.remove(state.queue, 1)
	if nextItem then
		table.insert(state.visible, nextItem)
	end
	return nextItem
end

return ToastQueue
