-- What the plugin does without the ThemeSpace hub, answering as the hub would: the themes
-- it carries, and one of them written as micro's own color scheme. micro reads it before
-- `themespace.lua`, which shares its names: `beside` and `worn_here` are from there.
local config = import("micro/config")
local os = import("os")

local data = config.NewRTFiletype()

alone = { scheme = "themespace" }

local state = os.Getenv("XDG_STATE_HOME")
state = (state ~= "" and state or os.Getenv("HOME") .. "/.local/state") .. "/themespace"
-- The favorites' IDs on the first line, and then the themes from online that were starred,
-- imported or put on: the row that came, the names of its colors, and `m` if it's in Mine.
local library_at = state .. "/micro-library.tsv"

-- The parts of a line between its tabs.
local function parts_of(line)
  local parts = {}
  for part in (line .. "\t"):gmatch("([^\t]*)\t") do
    parts[#parts + 1] = part
  end
  return parts
end

local function words_of(text)
  local words = {}
  for word in (text or ""):gmatch("%S+") do
    words[#words + 1] = word
  end
  return words
end

-- The themes that come with the plugin, with the names of their colors, and of the
-- collections.
local carried_names, carried_themes, collections
local function carried()
  if carried_names then
    return carried_names, carried_themes
  end
  if #config.ListRuntimeFiles(data) == 0 then
    config.AddRuntimeFilesFromDirectory("themespace", data, "data", "*")
  end
  carried_themes, collections = {}, {}
  for line in config.ReadRuntimeFile(data, "themes"):gmatch("[^\n]+") do
    local parts = parts_of(line)
    if not carried_names then
      carried_names = words_of(parts[1])
      for name in (parts[2] or ""):gmatch("[^|]+") do
        collections[#collections + 1] = name
      end
    else
      local theme = { id = parts[1], name = parts[2], light = parts[3], dark = parts[4], names = carried_names, official = true, inside = {} }
      for name in (parts[6] or ""):gmatch("[^|]+") do
        theme.inside[name] = true
      end
      carried_themes[#carried_themes + 1] = theme
    end
  end
  return carried_names, carried_themes
end

-- A name without control characters or broken letters, and of 60 letters at most.
local function clean(name)
  local letters = {}
  for letter in name:gmatch("[^\128-\191][\128-\191]*") do
    local first = letter:byte()
    if #letters < 60 and #letter == (first < 128 and 1 or first < 224 and 2 or first < 240 and 3 or 4) then
      letters[#letters + 1] = (letter:find("^%c") or letter:find("^\194[\128-\159]")) and " " or letter
    end
  end
  return table.concat(letters)
end

-- The theme on a line from online. Anyone can share one, so nothing unless it's plainly one.
local function theme_of(names, line)
  local parts = parts_of(line)
  local id, name = parts[1], parts[2]
  if not name or not id:find("^%w[%w-]*$") or #id > 64 then
    return nil
  end
  local has = {}
  for _, one in ipairs(names) do
    has[one] = true
  end
  for _, one in ipairs((carried())) do
    if not has[one] then
      return nil
    end
  end
  local light, dark = parts[3] or "", parts[4] or ""
  for _, half in ipairs({ light, dark }) do
    if half ~= "" and (#half ~= #names * 6 or half:find("%X")) then
      return nil
    end
  end
  if light == "" and dark == "" then
    return nil
  end
  return { id = id:lower(), name = clean(name), light = light, dark = dark, names = names, online = true }
end

-- What someone starred, and what they have from online.
local function library()
  local all = { favorites = {}, themes = {} }
  local file = io.open(library_at)
  local first = true
  for line in (file and file:read("*a") or ""):gmatch("([^\n]*)\n") do
    if first then
      first, all.favorites = false, words_of(line)
    else
      local parts = parts_of(line)
      local theme = theme_of(words_of(parts[5]), line)
      if theme then
        theme.mine = parts[6] == "m" or nil
        all.themes[#all.themes + 1] = theme
      end
    end
  end
  if file then
    file:close()
  end
  return all
end

-- Keeps it, but for themes that aren't starred, imported or on any more.
local function save(all)
  local needed = { [worn_here() or ""] = true }
  for _, id in ipairs(all.favorites) do
    needed[id] = true
  end
  local lines = { table.concat(all.favorites, " ") }
  for _, theme in ipairs(all.themes) do
    if theme.mine or needed[theme.id] then
      lines[#lines + 1] = table.concat({ theme.id, theme.name, theme.light, theme.dark, table.concat(theme.names, " "), theme.mine and "m" or "" }, "\t")
    end
  end
  os.MkdirAll(state, 493)
  local file, why = io.open(library_at, "w")
  if not file then
    return why
  end
  file:write(table.concat(lines, "\n") .. "\n")
  file:close()
end

-- Puts a theme from online first in `all`, or changes the one that's there.
local function hold(all, theme)
  for i, one in ipairs(all.themes) do
    if one.id == theme.id then
      table.remove(all.themes, i)
      break
    end
  end
  if theme.online then
    table.insert(all.themes, 1, theme)
  end
end

-- Keeps a theme from online that's on now, or is in Mine or not. It says what went wrong.
function alone.hold(theme)
  local all = library()
  hold(all, theme)
  return save(all)
end

-- Makes a theme a favorite, or not one any more. It says what went wrong.
function alone.star(theme, starred)
  local all = library()
  for i = #all.favorites, 1, -1 do
    if all.favorites[i] == theme.id then
      table.remove(all.favorites, i)
    end
  end
  if starred then
    table.insert(all.favorites, 1, theme.id)
  end
  hold(all, theme)
  return save(all)
end

-- Every theme, those from online first, and the collections' names.
function alone.list()
  local _, ours = carried()
  local all = library()
  local starred, themes = {}, {}
  for _, id in ipairs(all.favorites) do
    starred[id] = true
  end
  for _, some in ipairs({ all.themes, ours }) do
    for _, theme in ipairs(some) do
      theme.has = theme.light == "" and "dark" or theme.dark == "" and "light" or "both"
      theme.starred = starred[theme.id]
      themes[#themes + 1] = theme
    end
  end
  return themes, collections
end

-- Gives `done` what people published with these words, or the newest, or nothing and why it
-- couldn't be asked. It sends only the words.
function alone.online(words, done)
  local server = os.Getenv("THEMESPACE_SERVER")
  server = server ~= "" and server or "https://themespace.app"
  beside({ "curl", "-fsSL", "--max-time", "15", "--max-filesize", "4000000", "--proto", "=https,http", "--get", "--data-urlencode", "q=" .. words, server .. "/api/plugins/micro/themes" }, function(text, code)
    if code == 127 then
      return done(nil, "Searching online needs curl.")
    end
    local _, ours = carried()
    local known = {}
    for _, theme in ipairs(ours) do
      known[theme.id] = theme
    end
    local names, themes = nil, {}
    for line in (code == 0 and text or ""):gmatch("[^\r\n]+") do
      if not names then
        names = words_of(parts_of(line)[1])
      else
        local theme = theme_of(names, line)
        if theme then
          theme.has = theme.light == "" and "dark" or theme.dark == "" and "light" or "both"
          themes[#themes + 1] = known[theme.id] or theme
        end
      end
    end
    if not names then
      return done(nil, "Couldn't reach ThemeSpace.")
    end
    done(themes)
  end)
end

-- The codes in what someone pasted: codes, or links that end in one.
local function codes(text)
  local found = {}
  for word in text:gmatch("[^%s,]+") do
    local code = word:gsub("[?#].*$", ""):gsub("/+$", ""):match("[^/]*$"):gsub("%-", ""):upper()
    if #code < 5 or #code > 8 or code:find("%W") then
      return {}
    end
    found[#found + 1] = code
  end
  return found
end

-- Gets the themes that codes or links name, puts them in Mine and gives them to `done`. Nothing
-- if one of them can't be had, and why.
function alone.import(text, done)
  local asked, found = codes(text), {}
  if #asked == 0 then
    return done(nil, "That isn't a theme's code or link.")
  end
  local function get(i)
    local code = asked[i]
    if code then
      return alone.online(code, function(themes, why)
        local theme = themes and themes[1]
        if not theme or not theme.official and theme.id:gsub("%-", ""):upper() ~= code then
          return done(nil, why or ("No theme you can open has the code %s."):format(code))
        end
        found[#found + 1] = theme
        get(i + 1)
      end)
    end
    for _, theme in ipairs(found) do
      theme.mine = theme.online
      local why = theme.online and alone.hold(theme)
      if why then
        return done(nil, why)
      end
    end
    done(found)
  end
  get(1)
end

-- Its color scheme, dark if it has that, since micro can't tell light from dark.
function alone.text(theme)
  local half = theme.dark ~= "" and theme.dark or theme.light
  local places = { name = theme.name, mode = theme.dark ~= "" and "dark" or "light" }
  for i, name in ipairs(theme.names) do
    places[name] = half:sub(i * 6 - 5, i * 6)
  end
  -- A color can't be called that, whatever came from online.
  places.name = theme.name
  return (config.ReadRuntimeFile(data, "theme"):gsub("{{([%w_]+)}}", places))
end
