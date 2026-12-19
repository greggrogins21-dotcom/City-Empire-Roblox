--!strict

local ProfileLease = {}
ProfileLease.Duration = 600
ProfileLease.Margin = 15

local function finite(value: any): boolean
	return type(value) == "number" and value > -math.huge and value < math.huge
end

function ProfileLease.new(serverId: string, token: string, now: number)
	return { ServerId = serverId, Token = token, Time = now, ExpiresAt = now + ProfileLease.Duration }
end

function ProfileLease.canAcquire(lock: any, token: string, now: number): boolean
	if lock == nil then
		return true
	end
	if type(lock) ~= "table" or type(lock.ServerId) ~= "string" then
		return false
	end
	if lock.Token == nil then
		-- Legacy servers renewed Time but did not store a lease token or expiry.
		return finite(lock.Time) and lock.Time + ProfileLease.Duration <= now
	end
	return type(lock.Token) == "string" and finite(lock.ExpiresAt)
		and (lock.Token == token or lock.ExpiresAt <= now)
end

function ProfileLease.owns(lock: any, token: string, now: number): boolean
	return type(lock) == "table" and lock.Token == token
		and finite(lock.ExpiresAt) and lock.ExpiresAt > now
end

return ProfileLease
