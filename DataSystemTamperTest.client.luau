local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataSystem = require(ReplicatedStorage:WaitForChild("DataSystem"))
local Client = DataSystem.client

Client.init()

-- 1. Attempt to mutate the returned profile table directly on the client
local cached = Client.getProfile()
local originalCash = cached.Cash
cached.Cash = 999999999

-- 2. Attempt to inject a bogus profile snapshot locally on the client
Client.setProfile({
	Cash = 123456,
	StormPoints = 9999,
})

local afterLocalTamper = Client.getProfile()
assert(type(afterLocalTamper.Cash) == "number", "Expected Cash to remain a number")
assert(afterLocalTamper.Settings.CameraShake == true, "Expected default settings to stay reconciled")

-- 3. Restore back to originalCash via a clean snapshot to confirm listeners still work
Client.setProfile({
	Cash = originalCash,
	StormPoints = 0,
})

assert(Client.getProfile().Cash == originalCash, "Expected profile Cash to return to baseline after snapshot sync")
print("[DataSystem Tamper Test]: Local client snapshot behavior verified")
