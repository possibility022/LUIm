-- C_EncodingUtil for the tests: real Base64 and CBOR, as far as Lua tables without cycles need it. The compression only puts a mark in front.
-- Like the client it raises errors for what it cannot read. Used by addon.lua.
local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local floor, char, byte = math.floor, string.char, string.byte
local MARK = "deflate:"
local MAX_DEPTH = 100

local values = {}
for i = 1, #LETTERS do values[LETTERS:sub(i, i)] = i - 1 end

local api = {}

function api.EncodeBase64(text)
	local out = {}
	for i = 1, #text, 3 do
		local a, b, c = byte(text, i, i + 2)
		local bits = a * 65536 + (b or 0) * 256 + (c or 0)
		local group = ""
		for shift = 3, 0, -1 do
			local index = floor(bits / 64 ^ shift) % 64
			group = group .. LETTERS:sub(index + 1, index + 1)
		end
		out[#out + 1] = not b and group:sub(1, 2) .. "==" or not c and group:sub(1, 3) .. "=" or group
	end
	return table.concat(out)
end

function api.DecodeBase64(text)
	assert(#text % 4 == 0, "DecodeBase64: incomplete")
	local out = {}
	for group in text:gmatch("....") do
		local bits, pad = 0, select(2, group:gsub("=", ""))
		for i = 1, 4 do
			local letter = group:sub(i, i)
			bits = bits * 64 + (letter == "=" and 0 or assert(values[letter], "DecodeBase64: invalid symbol"))
		end
		out[#out + 1] = char(floor(bits / 65536), floor(bits / 256) % 256, bits % 256):sub(1, 3 - pad)
	end
	return table.concat(out)
end

function api.CompressString(text) return MARK .. text end
function api.DecompressString(text)
	assert(text:sub(1, #MARK) == MARK, "DecompressString: decompression error")
	return text:sub(#MARK + 1)
end

local function Head(kind, count)
	if count < 24 then return char(kind * 32 + count) end
	if count < 256 then return char(kind * 32 + 24, count) end
	if count < 65536 then return char(kind * 32 + 25, floor(count / 256), count % 256) end
	return char(kind * 32 + 26, floor(count / 16777216), floor(count / 65536) % 256, floor(count / 256) % 256, count % 256)
end

-- A number as eight bytes, and back.
local function Double(value)
	local sign = (value < 0 or 1 / value < 0) and 128 or 0
	if value ~= value then return char(127, 248, 0, 0, 0, 0, 0, 0) end
	value = math.abs(value)
	if value == math.huge then return char(sign + 127, 240, 0, 0, 0, 0, 0, 0) end
	if value == 0 then return char(sign, 0, 0, 0, 0, 0, 0, 0) end
	local mantissa, exponent = math.frexp(value)
	exponent, mantissa = exponent + 1022, (mantissa * 2 - 1) * 2 ^ 52
	local bytes = {}
	for i = 6, 1, -1 do
		bytes[i] = char(mantissa % 256)
		mantissa = floor(mantissa / 256)
	end
	return char(sign + floor(exponent / 16), exponent % 16 * 16 + mantissa) .. table.concat(bytes)
end
local function ReadDouble(text)
	local a, b = byte(text, 1, 2)
	local exponent, mantissa = a % 128 * 16 + floor(b / 16), b % 16
	for i = 3, 8 do mantissa = mantissa * 256 + byte(text, i) end
	local value
	if exponent == 2047 then value = mantissa == 0 and math.huge or 0 / 0
	elseif exponent == 0 then value = 0
	else value = (1 + mantissa / 2 ^ 52) * 2 ^ (exponent - 1023) end
	return a >= 128 and -value or value
end

local function Write(value, out, depth)
	assert(depth <= MAX_DEPTH, "SerializeCBOR: too deep")
	local kind = type(value)
	if kind == "nil" then out[#out + 1] = char(246)
	elseif kind == "boolean" then out[#out + 1] = char(value and 245 or 244)
	elseif kind == "string" then out[#out + 1] = Head(3, #value) .. value
	elseif kind == "number" then
		if value % 1 == 0 and math.abs(value) < 2 ^ 32 then
			out[#out + 1] = value >= 0 and Head(0, value) or Head(1, -1 - value)
		else
			out[#out + 1] = char(251) .. Double(value)
		end
	elseif kind == "table" then
		local count = 0
		for _ in pairs(value) do count = count + 1 end
		if count == #value then
			out[#out + 1] = Head(4, count)
			for i = 1, count do Write(value[i], out, depth + 1) end
		else
			out[#out + 1] = Head(5, count)
			for key, entry in pairs(value) do
				Write(key, out, depth + 1)
				Write(entry, out, depth + 1)
			end
		end
	else
		error("SerializeCBOR: unsupported value")
	end
end

function api.SerializeCBOR(value)
	local out = {}
	Write(value, out, 0)
	return table.concat(out)
end

function api.DeserializeCBOR(text)
	local at = 1
	local function Take(count)
		assert(at + count - 1 <= #text, "DeserializeCBOR: unexpected end")
		at = at + count
		return text:sub(at - count, at - 1)
	end
	local function Read(depth)
		assert(depth <= MAX_DEPTH, "DeserializeCBOR: too deep")
		local first = byte(Take(1))
		local kind, count = floor(first / 32), first % 32
		if first == 251 then return ReadDouble(Take(8)) end
		if kind == 7 then
			assert(count >= 20 and count <= 23, "DeserializeCBOR: unsupported simple value")
			if count >= 22 then return nil end
			return count == 21
		end
		if count >= 24 then
			assert(count <= 26, "DeserializeCBOR: unsupported length")
			local bytes = Take(2 ^ (count - 24))
			count = 0
			for i = 1, #bytes do count = count * 256 + byte(bytes, i) end
		end
		if kind == 0 then return count end
		if kind == 1 then return -1 - count end
		if kind == 2 or kind == 3 then return Take(count) end
		assert(kind == 4 or kind == 5, "DeserializeCBOR: unsupported kind")
		local result = {}
		for i = 1, count do
			local key = i
			if kind == 5 then key = Read(depth + 1) end
			local value = Read(depth + 1)
			if key ~= nil and key == key then result[key] = value end
		end
		return result
	end
	local value = Read(0)
	assert(at == #text + 1, "DeserializeCBOR: something is left")
	return value
end

return api
