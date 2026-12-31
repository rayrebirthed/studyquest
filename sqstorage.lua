local S = { VERSION = 5 }

local function ser(v)
    if type(v) == "string" then return string.format("%q", v) end
    if type(v) ~= "table" then return tostring(v) end
    local out = {}
    for k, x in pairs(v) do out[#out+1] = "[" .. ser(k) .. "]=" .. ser(x) end
    return "{" .. table.concat(out, ",\n") .. "}"
end

function S.defaults()
    return { version = S.VERSION, next_id = 1, tasks = {}, game = {}, rpg = {}, settings = { h24 = true, carry = true } }
end

local function read(path)
    local chunk = loadfile(path)
    if not chunk then return end
    setfenv(chunk, {})
    local ok, data = pcall(chunk)
    if ok and type(data) == "table" and type(data.tasks) == "table" then return data end
end

local function exists(path)
    local f = io.open(path)
    if f then f:close() return true end
end

-- future format changes go here
local function migrate(d)
    for k, v in pairs(S.defaults()) do if d[k] == nil then d[k] = v end end
    d.version = S.VERSION
    return d
end

-- returns data, warning, read_only
function S.load(path)
    local d = read(path)
    if d then
        if (d.version or 1) > S.VERSION then return d, "Save is from a newer version; changes won't be saved.", true end
        return migrate(d)
    end
    local damaged = exists(path)
    if damaged then os.rename(path, path .. ".damaged-" .. os.time()) end
    d = read(path .. ".bak")
    if d then return migrate(d), "Save was missing or damaged; restored the backup." end
    return S.defaults(), damaged and "Save was damaged and set aside; starting fresh." or nil
end

function S.write(path, data, sync)
    local tmp = path .. ".tmp"
    local f, err = io.open(tmp, "w")
    if not f then return false, err end
    local ok, werr = f:write("return ", ser(data), "\n")
    if ok then ok, werr = f:flush() end
    if ok and sync then sync(f) end
    f:close()
    if not ok then os.remove(tmp) return false, werr end
    return os.rename(tmp, path)
end

return S
