-- ============================================================================
-- Rng: Deterministic seedable PRNG (xorshift32) for reproducible simulation
-- ============================================================================
local Rng = {}
Rng.__index = Rng

function Rng.New(seed)
    local s = math.floor(tonumber(seed) or 1234567) % 0x100000000
    if s == 0 then s = 0x6d2b79f5 end
    return setmetatable({ state = s }, Rng)
end

function Rng:NextU32()
    local x = self.state
    x = x ~ ((x << 13) & 0xffffffff)
    x = x ~ (x >> 17)
    x = x ~ ((x << 5) & 0xffffffff)
    x = x & 0xffffffff
    if x == 0 then x = 0x9e3779b9 end
    self.state = x
    return x
end

function Rng:Next()
    return self:NextU32() / 4294967296.0
end

function Rng:Range(a, b)
    return a + (b - a) * self:Next()
end

function Rng:Int(a, b)
    if b <= a then return a end
    return a + (self:NextU32() % (b - a + 1))
end

function Rng:Pick(list)
    if not list or #list == 0 then return nil end
    return list[self:Int(1, #list)]
end

return Rng
