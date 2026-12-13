--!nocheck
-- Pre-publish check, last step (Server datamodel): every error since boot fails; warnings are listed.
local LogService = game:GetService("LogService")
local errs, warns = {}, {}
for _, m in LogService:GetLogHistory() do
	if m.messageType == Enum.MessageType.MessageError and not string.find(m.message, "StudioAccessToApisNotAllowed", 1, true) then
		table.insert(errs, string.sub(m.message, 1, 240))
	elseif m.messageType == Enum.MessageType.MessageWarning then
		warns[string.sub(m.message, 1, 120)] = (warns[string.sub(m.message, 1, 120)] or 0) + 1
	end
end
local w = {}
for k, n in warns do table.insert(w, n .. "x " .. k) end
return (if #errs == 0 then "PASS no errors" else "FAIL " .. #errs .. " errors:\n" .. table.concat(errs, "\n")) .. "\nwarnings:\n" .. table.concat(w, "\n")
