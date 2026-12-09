-- Nitex Essentials: profile export/import strings.
-- Own text format (no loadstring, no code execution), identical on Retail and Forever.
-- Grammar: table = "{" (value "=" value ";")* "}", string = '"' with \ddd escapes '"',
-- number, T (true), F (false). Output is pure ASCII without "|" so editboxes stay safe.
local _, NE = ...

local type, pairs, tostring, tonumber, error, pcall = type, pairs, tostring, tonumber, error, pcall
local format, byte, char, sub, find, match, gsub = string.format, string.byte, string.char, string.sub, string.find, string.match, string.gsub
local concat = table.concat

local PREFIX = "!NE1!"
local MAX_DEPTH = 32
local MAX_LENGTH = 1000000

local function EscapeChar(c)
	return format("\\%03d", byte(c))
end

local function Serialize(v, buf, depth)
	local t = type(v)
	if t == "table" then
		if depth > MAX_DEPTH then error("too deep") end
		buf[#buf + 1] = "{"
		for k, val in pairs(v) do
			local kt, vt = type(k), type(val)
			if (kt == "string" or kt == "number") and (vt == "table" or vt == "string" or vt == "number" or vt == "boolean") then
				Serialize(k, buf, depth + 1)
				buf[#buf + 1] = "="
				Serialize(val, buf, depth + 1)
				buf[#buf + 1] = ";"
			end
		end
		buf[#buf + 1] = "}"
	elseif t == "string" then
		buf[#buf + 1] = '"' .. gsub(v, '[%c%s"\\|\128-\255]', EscapeChar) .. '"'
	elseif t == "number" then
		if v ~= v or v == 1 / 0 or v == -1 / 0 then
			buf[#buf + 1] = "0"
		else
			local s = tostring(v)
			if tonumber(s) ~= v then s = format("%.17g", v) end
			buf[#buf + 1] = s
		end
	elseif t == "boolean" then
		buf[#buf + 1] = v and "T" or "F"
	end
end

local Parse
Parse = function(s, i, depth)
	local c = byte(s, i)
	if c == 123 then -- {
		if depth > MAX_DEPTH then error("too deep") end
		local t = {}
		i = i + 1
		while true do
			c = byte(s, i)
			if c == 125 then return t, i + 1 end -- }
			if not c then error("unexpected end") end
			local k, v
			k, i = Parse(s, i, depth + 1)
			local kt = type(k)
			if kt ~= "string" and kt ~= "number" then error("bad key") end
			if byte(s, i) ~= 61 then error("expected =") end
			v, i = Parse(s, i + 1, depth + 1)
			if byte(s, i) ~= 59 then error("expected ;") end
			t[k] = v
			i = i + 1
		end
	elseif c == 34 then -- "
		local parts, j = {}, i + 1
		while true do
			local a = find(s, '["\\]', j)
			if not a then error("unterminated string") end
			parts[#parts + 1] = sub(s, j, a - 1)
			if byte(s, a) == 34 then
				return concat(parts), a + 1
			end
			local code = match(s, "^%d%d%d", a + 1)
			if not code then error("bad escape") end
			parts[#parts + 1] = char(tonumber(code))
			j = a + 4
		end
	elseif c == 84 then
		return true, i + 1
	elseif c == 70 then
		return false, i + 1
	end
	local num = match(s, "^%-?%d[%d%.]*[eE]?[%+%-]?%d*", i)
	local n = num and tonumber(num)
	if not n then error("bad value") end
	return n, i + #num
end

function NE:ExportProfile(name)
	name = name or self.profileName
	local data = self:GetProfileData(name)
	if not data then return nil end
	local buf = { PREFIX }
	Serialize({ v = 1, name = name, data = data }, buf, 0)
	return concat(buf)
end

-- Returns true, { name = string, data = table } or false, error.
function NE:DecodeProfileString(str)
	if type(str) ~= "string" then return false, "Nothing to import." end
	str = gsub(str, "%s+", "")
	if str == "" then return false, "Nothing to import." end
	if #str > MAX_LENGTH then return false, "The string is too long." end
	if sub(str, 1, #PREFIX) ~= PREFIX then return false, "This is not a Nitex Essentials profile string." end
	local ok, t, pos = pcall(Parse, str, #PREFIX + 1, 0)
	if not ok or type(t) ~= "table" or pos ~= #str + 1 or type(t.data) ~= "table" then
		return false, "The profile string is damaged or incomplete."
	end
	local name = type(t.name) == "string" and t.name or "Imported"
	return true, { name = name, data = t.data }
end
