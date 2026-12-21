-- Each row is four 28-bit words. Only changed rows need repacking for saves.
local Mask = { cols = 112, rows = 68 }
local W, H = Mask.cols, Mask.rows

function Mask.New(dl)
    local self = { words = {}, runs = {}, count = 0, saved = {} }
    local old = dl.scratchMask
    for y = 1, H do
        local line = type(old) == "table" and old[y]
        local row = {}
        self.words[y] = row
        for k = 1, 4 do
            local word = type(line) == "string" and tonumber(line:sub(k * 7 - 6, k * 7), 16) or 0
            row[k] = word
            while word ~= 0 do
                self.count = self.count + 1
                word = word & (word - 1)
            end
        end
        Mask.CacheRow(self, y)
    end
    if not dl.scratchClaimed then
        dl.scratchMask = self.saved
        dl.scratchProgress = self.count / (W * H)
    end
    return self
end

-- Merge intact foil into horizontal strips for one textured fill.
function Mask.CacheRow(self, y)
    local row, runs = self.words[y], {}
    self.saved[y] = string.format("%07x%07x%07x%07x", table.unpack(row))
    local start
    for x = 0, W do
        local intact = x < W and (row[x // 28 + 1] & (1 << (x % 28))) == 0
        if intact and not start then start = x end
        if not intact and start then
            runs[#runs + 1], runs[#runs + 2] = start, x - start
            start = nil
        end
    end
    self.runs[y] = runs
end

function Mask.Stroke(self, x0, y0, x1, y1, radius)
    local ax, ay = x0 * W, y0 * H
    local bx, by = x1 * W, y1 * H
    local dx, dy = bx - ax, by - ay
    local length2 = dx * dx + dy * dy
    local r = W * math.min(radius or 0.069, 0.14)
    local before = self.count
    -- Distance to the entire segment, even when two input samples are a screen apart.
    for y = math.max(1, math.floor(math.min(ay, by) - r)), math.min(H, math.ceil(math.max(ay, by) + r)) do
        local row, changed = self.words[y], false
        for x = math.max(0, math.floor(math.min(ax, bx) - r)), math.min(W - 1, math.ceil(math.max(ax, bx) + r)) do
            local k, bit = x // 28 + 1, 1 << (x % 28)
            if (row[k] & bit) == 0 then
                local u, v = x + 0.5 - ax, y - 0.5 - ay
                local t = length2 == 0 and 0 or math.max(0, math.min(1, (u * dx + v * dy) / length2))
                if (u - t * dx)^2 + (v - t * dy)^2 <= r * r then
                    row[k], changed = row[k] | bit, true
                    self.count = self.count + 1
                end
            end
        end
        if changed then Mask.CacheRow(self, y) end
    end
    return self.count / (W * H), self.count > before
end

return Mask
