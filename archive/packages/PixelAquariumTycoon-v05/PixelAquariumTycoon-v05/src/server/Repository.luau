-- Single-writer lease with revision checks and idempotent commits.
-- All callers must hold the session's busy flag while this yields.
local W=require(game:GetService("ReplicatedStorage").Aquarium.World)
local Repository={};Repository.__index=Repository
function Repository.new(store,token,now,lease)
    return setmetatable({store=store,token=token,now=now,lease=lease or 120,serial=0},Repository)
end
function Repository:acquire(userId)
    local now=self.now();local key="player:"..userId
    local ok,result=pcall(function()
        return self.store:UpdateAsync(key,function(old)
            if old then
                if type(old)~="table" or not W.validate(old) then error("Invalid or unsupported profile; refusing overwrite") end
                if old.lease and (type(old.lease)~="table" or type(old.lease.token)~="string" or not W.finite(old.lease.expires)) then error("Invalid lease") end
                if old.lease and old.lease.token~=self.token and old.lease.expires>now then return nil end
            end
            local p=old and W.copy(old) or W.new(now)
            local summary=W.offline(p,now)
            p.offlineSummary=summary;p.lease={token=self.token,expires=now+self.lease}
            p.revision=(p.revision or 0)+1;p.commit="acquire:"..self.token
            return p
        end)
    end)
    if not ok then return nil,"load_failed" end
    if not result or not result.lease or result.lease.token~=self.token then return nil,"locked" end
    self.key=key;self.revision=result.revision;self.expires=result.lease.expires
    return result
end
function Repository:save(profile,release)
    if not self.key then return nil,"not_loaded" end
    if not self.pending then
        if self.now()>=self.expires then return nil,"lease_expired" end
        if not W.validate(profile) then return nil,"invalid_profile" end
        self.serial=self.serial+1
        local p=W.copy(profile)
        p.lastSeen=math.max(p.lastSeen,self.now());p.revision=self.revision+1
        p.commit=self.token..":"..self.serial
        if release then p.lease=nil else p.lease={token=self.token,expires=self.now()+self.lease} end
        self.pending={profile=p,base=self.revision,release=release}
    end
    local pending=self.pending
    local ok,result=pcall(function()
        return self.store:UpdateAsync(self.key,function(old)
            -- Ambiguous previous network result: commit was already written.
            if old and old.commit==pending.profile.commit then return old end
            if not old or not old.lease or old.lease.token~=self.token or old.revision~=pending.base or old.lease.expires<=self.now() then return nil end
            return W.copy(pending.profile)
        end)
    end)
    if not ok then return nil,"save_failed" end
    if not result or result.commit~=pending.profile.commit then return nil,"lease_lost" end
    self.pending=nil;self.revision=result.revision;self.expires=result.lease and result.lease.expires or 0
    return result
end
return Repository
