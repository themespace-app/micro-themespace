-- What the plugin does without the ThemeSpace hub, answering as the hub would: the themes
-- it carries, and one of them written as micro's own color scheme. micro reads it before
-- `themespace.lua`, which shares its names.
local config = import("micro/config")
local os = import("os")

local data = config.NewRTFiletype()

alone = { scheme = "themespace" }

local function read()
  if #config.ListRuntimeFiles(data) == 0 then
    config.AddRuntimeFilesFromDirectory("themespace", data, "data", "*")
  end
  local names, themes = nil, {}
  for line in config.ReadRuntimeFile(data, "themes"):gmatch("[^\n]+") do
    if not names then
      names = {}
      for name in line:match("^[^\t]*"):gmatch("%S+") do
        names[#names + 1] = name
      end
    else
      local id, name, light, dark = line:match("^([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)")
      themes[#themes + 1] = { id = id, name = name, light = light, dark = dark }
    end
  end
  return names, themes
end

-- Every theme, the one that's on first.
function alone.lines(on)
  local _, themes = read()
  local first, rest = {}, {}
  for _, theme in ipairs(themes) do
    local has = theme.light == "" and "dark" or theme.dark == "" and "light" or "both"
    local list = theme.id == on and first or rest
    list[#list + 1] = { id = theme.id, name = theme.name, has = has }
  end
  for _, theme in ipairs(rest) do
    first[#first + 1] = theme
  end
  return first
end

-- Its color scheme, dark if it has that, since micro can't tell light from dark.
function alone.text(id)
  local names, themes = read()
  for _, theme in ipairs(themes) do
    if theme.id == id then
      local half = theme.dark ~= "" and theme.dark or theme.light
      local places = { name = theme.name, mode = theme.dark ~= "" and "dark" or "light" }
      for i, name in ipairs(names) do
        places[name] = half:sub(i * 6 - 5, i * 6)
      end
      return (config.ReadRuntimeFile(data, "theme"):gsub("{{([%w_]+)}}", places))
    end
  end
end
