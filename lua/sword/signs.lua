-- lua/sword/signs.lua
local M = {}

function M.toggle_sign(word)
  if word == "++" then
    return "--"
  end
  if word == "--" then
    return "++"
  end

  local neg = word:sub(1, 1) == "-"
  local body = neg and word:sub(2) or word

  local core, suffix
  if body:match "^0[xX]%x+" then
    core, suffix = body:match "^(0[xX]%x+)(.*)$"
  elseif body:match "^0[bB][01]+" then
    core, suffix = body:match "^(0[bB][01]+)(.*)$"
  elseif body:match "^0[oO]%d+" then
    core, suffix = body:match "^(0[oO]%d+)(.*)$"
  elseif body:match "^%d+%.?%d*" then
    core, suffix = body:match "^(%d+%.?%d*)(.*)$"
  else
    return nil
  end

  suffix = suffix or ""

  -- Never sign zero.
  local is_zero = core == "0" or core == "0.0" or core == "0x0" or core == "0b0" or core == "0o0"
  if is_zero then
    return core .. suffix
  end

  if neg then
    return core .. suffix
  end
  return "-" .. core .. suffix
end

return M
