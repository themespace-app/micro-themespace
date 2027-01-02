-- ThemeSpace in micro. `themespace` on its command line (Ctrl-e) lists the themes, and with a
-- tab's name it opens there. `themespace dracula`, `themespace favorite dracula` and `themespace
-- import` with codes or links do without the list. If the
-- ThemeSpace hub has micro, a pick is for every app in its group. If not, it's for micro, and
-- nothing else is needed. The hub installs this file alone. `alone.lua` is what works without it.
VERSION = "1.0.0"

local micro = import("micro")
local buffer = import("micro/buffer")
local config = import("micro/config")
local shell = import("micro/shell")
local os = import("os")
local time = import("time")

local settings = config.ConfigDir .. "/settings.json"
local last = nil
-- The open list, if there's one: its pane, and what's in it.
local list = nil
local community = "Community"
local empty = {
  Favorites = "Press Ctrl-f on a theme, and it's here next time",
  Mine = "Press Ctrl-o to import a theme, and it's here",
  [community] = "Nobody has shared one yet",
}

local function folder(name, usual)
  local path = os.Getenv(name)
  return path ~= "" and path or os.Getenv("HOME") .. usual
end
-- What was picked here, and the color scheme micro had before it.
local kept = folder("XDG_STATE_HOME", "/.local/state") .. "/themespace/micro"

local function text_of(path)
  local file = io.open(path)
  local text = file and file:read("*a")
  if file then
    file:close()
  end
  return text
end

local function say(text)
  micro.InfoBar():Error("ThemeSpace: " .. text)
end

-- Runs a program while micro goes on, and gives `done` what it wrote and what it ended with.
function beside(args, done)
  -- micro only says what it wrote, so a shell adds the rest.
  local all = { "-c", '"$@"; code=$?; echo; echo "ended $code"', "sh" }
  for _, arg in ipairs(args) do
    all[#all + 1] = arg
  end
  shell.JobSpawn("sh", all, nil, nil, function(text)
    local wrote, code = text:match("^(.*)\nended (%d+)\n$")
    done(wrote or "", tonumber(code))
  end)
end

local function program()
  local path = (text_of(folder("XDG_DATA_HOME", "/.local/share") .. "/themespace/program") or ""):gsub("%s+$", "")
  local _, gone = os.Stat(path)
  return path ~= "" and gone == nil and path or nil
end

-- Asks the hub while micro goes on. `done` gets what it says, or nothing if it went wrong, and
-- why, or false if there's none or it doesn't have micro.
local function hub(args, done)
  local path = program()
  if not path then
    return done(false)
  end
  local all = { path, "pick", "--app", "micro" }
  for _, arg in ipairs(args) do
    all[#all + 1] = arg
  end
  beside(all, function(text, code)
    if code == 0 then
      done(text)
    elseif code == 3 then
      done(false)
    else
      done(nil, (text:gsub("%s+$", "")))
    end
  end)
end

local function scheme()
  return (text_of(settings) or ""):match('"colorscheme"%s*:%s*"([^"]+)"') or "default"
end

local function kept_pick()
  local id, theirs = (text_of(kept) or ""):match("^([^\n]*)\n([^\n]*)")
  -- Someone chose another since.
  if id and scheme() == (id:match("^own:(.*)") or alone and alone.scheme) then
    return id, theirs
  end
end

-- For `alone.lua`, which keeps the one that's on.
function worn_here()
  return (kept_pick())
end

local function keep(id)
  if not id then
    os.Remove(kept)
    return true
  end
  local _, theirs = kept_pick()
  theirs = theirs or scheme()
  os.MkdirAll((kept:gsub("/[^/]*$", "")), 493)
  local file, why = io.open(kept, "w")
  if not file then
    say(why)
    return false
  end
  file:write(id .. "\n" .. theirs .. "\n")
  file:close()
  return true
end

-- The themes in what the hub says, after what's worn. An older one gives less about each.
local function themes_in(text)
  local worn, themes
  for line in text:gmatch("[^\n]+") do
    local parts = {}
    for part in (line .. "\t"):gmatch("([^\t]*)\t") do
      parts[#parts + 1] = part
    end
    if not worn then
      worn, themes = { light = parts[1], dark = parts[2], others = parts[3] or "" }, {}
      for name in (parts[4] or ""):gmatch("[^|]+") do
        worn.collections = worn.collections or {}
        table.insert(worn.collections, name)
      end
    else
      local what = parts[7] or ""
      local theme = { id = parts[1], name = parts[2] or "", has = parts[3], official = what:find("o") ~= nil, mine = what:find("m") ~= nil, starred = what:find("f") ~= nil, inside = {} }
      for name in (parts[8] or ""):gmatch("[^|]+") do
        theme.inside[name] = true
      end
      worn.knows = worn.knows or parts[7] ~= nil
      themes[#themes + 1] = theme
    end
  end
  return themes or {}, worn
end

-- Color schemes micro has already: those someone installed, and the ones it came with. A pick
-- of one is only for micro.
local function installed()
  local found, seen = {}, {}
  local all = config.ListRuntimeFiles(config.RTColorscheme)
  for i = 1, #all do
    local name = all[i]
    -- Ours, and the hub's.
    if name ~= "themespace" and name ~= "themespace-hub" and not seen[name] then
      seen[name] = true
      local _, gone = os.Stat(config.ConfigDir .. "/colorschemes/" .. name .. ".micro")
      found[#found + 1] = { id = "own:" .. name, name = name, own = name, note = gone == nil and "installed" or "built in" }
    end
  end
  return found
end

-- What the list does with the hub, each telling `done` how it went.
local with_hub = {}
local function themes_of(done)
  return function(text, why)
    if not text then
      return done(nil, why or "micro isn't in the hub any more.")
    end
    local themes = {}
    for _, theme in ipairs((themes_in(text))) do
      -- Its ID is part of a command when it's picked.
      if theme.id:find("^%w[%w-]*$") then
        themes[#themes + 1] = theme
      end
    end
    done(themes)
  end
end
-- The dashes are there as words someone typed can start with one too.
function with_hub.online(words, done)
  hub({ "--online", "--lines", "--", words }, themes_of(done))
end
function with_hub.import(words, done)
  hub({ "--import", "--lines", "--", words }, themes_of(done))
end
function with_hub.star(theme, _, done)
  hub({ "--star", "--", theme.id }, function(text, why)
    done(not text and (why or "micro isn't in the hub any more.") or nil)
  end)
end

-- And without it.
local without_hub = {}
function without_hub.online(words, done)
  alone.online(words, done)
end
function without_hub.import(words, done)
  alone.import(words, done)
end
function without_hub.star(theme, starred, done)
  done(alone.star(theme, starred))
end
function without_hub.remove(theme)
  theme.mine = nil
  return alone.hold(theme)
end

-- Everything for a list: the themes, what's worn, and what to do with them. This waits for the
-- hub, as it has the keys someone types next.
local function read()
  local themes, worn
  local act, path = with_hub, program()
  if path then
    local text, failed = shell.ExecCommand(path, "pick", "--app", "micro", "--lines")
    if failed == nil then
      themes, worn = themes_in(text)
      worn = worn or { others = "" }
    elseif failed:Error() ~= "exit status 3" then
      return say((text:gsub("%s+$", "")))
    end
  end
  local own = kept_pick()
  if not themes then
    if not alone then
      return say("micro isn't in the hub any more.")
    end
    act = without_hub
    themes, worn = alone.list()
    worn = { light = own, dark = own, others = "", collections = worn, knows = true }
  end
  local on = own and own:find("^own:") and own or nil
  -- What's on, the favorites and their own come first, and stay put while it's open.
  local groups = { {}, {}, {}, {}, {} }
  for _, some in ipairs({ themes, installed() }) do
    for _, theme in ipairs(some) do
      if on then
        theme.on = theme.id == on
      else
        theme.on = not theme.own and (theme.id == worn.dark or theme.id == worn.light)
      end
      local group = theme.on and 1 or theme.starred and 2 or (theme.mine or theme.note == "installed") and 3 or theme.own and 5 or 4
      table.insert(groups[group], theme)
    end
  end
  local all = { act = act, themes = {}, by_id = {}, others = worn.others, knows = worn.knows, collections = worn.collections }
  for _, group in ipairs(groups) do
    for _, theme in ipairs(group) do
      all.themes[#all.themes + 1] = theme
      all.by_id[theme.id] = theme
    end
  end
  all.has_pick = own ~= nil
  return all
end

local function stamp(path)
  local about, failed = os.Stat(path)
  return failed == nil and about:ModTime():UnixNano() or 0
end

-- It only knows the colors that were there when it started, and shows its default for
-- any other. So it's told of new ones.
local function learn(name)
  local all = config.ListRuntimeFiles(config.RTColorscheme)
  for i = 1, #all do
    if all[i] == name then
      return true
    end
  end
  local _, gone = os.Stat(config.ConfigDir .. "/colorschemes/" .. name .. ".micro")
  if gone ~= nil then
    return false
  end
  config.AddRuntimeFile("themespace", config.RTColorscheme, "../../colorschemes/" .. name .. ".micro")
  return true
end

local function wear(name)
  if learn(name) then
    config.SetGlobalOption("colorscheme", "default")
    config.SetGlobalOption("colorscheme", name)
  end
end

-- An open one wears a new theme by itself: another one in its settings, or the same one
-- in other colors.
local function changed()
  local name = scheme()
  local now = name .. stamp(config.ConfigDir .. "/colorschemes/" .. name .. ".micro")
  if last ~= nil and now ~= last then
    wear(name)
  end
  last = now
end

local function watch()
  changed()
  micro.After(time.ParseDuration("1s"), watch)
end

-- `set` is micro's own command, which also writes it to the settings.
local function set(bp, name)
  if learn(name) then
    bp:HandleCommand("set colorscheme " .. name)
    last = nil
    wear(name)
    changed()
  end
end

-- Puts on a theme from a list, or nothing of ours.
local function put_on(bp, theme)
  if theme.forget then
    local _, theirs = kept_pick()
    keep(nil)
    return set(bp, theirs or "default")
  elseif theme.own then
    if keep(theme.id) then
      set(bp, theme.own)
    end
    return
  end
  hub({ theme.id }, function(said, why)
    if said then
      -- The hub's is on now, and stays.
      keep(nil)
      return changed()
    elseif said == nil then
      return say(why)
    elseif not alone then
      return say("micro isn't in the hub any more.")
    elseif not theme.names then
      -- The hub had it, and is gone since.
      return say("there's no theme called \"" .. theme.id .. "\".")
    end
    os.MkdirAll(config.ConfigDir .. "/colorschemes", 493)
    local file, failed = io.open(config.ConfigDir .. "/colorschemes/" .. alone.scheme .. ".micro", "w")
    if not file then
      return say(failed)
    end
    file:write(alone.text(theme))
    file:close()
    if keep(theme.id) then
      set(bp, alone.scheme)
      failed = theme.online and alone.hold(theme)
      if failed then
        say(failed)
      end
    end
  end)
end

local function close()
  local pane = list and list.pane
  list = nil
  if pane then
    pane:ForceQuit()
  end
end

-- What the open tab has, and what to say if that's nothing.
local function listed()
  local tab, find = list.tabs[list.tab], list.find:lower()
  local function found(name)
    return name:lower():find(find, 1, true) ~= nil
  end
  local rows = {}
  if tab == "Collections" and not list.inside then
    for _, name in ipairs(list.collections) do
      if found(name) then
        rows[#rows + 1] = { inside = name, name = name }
      end
    end
    return rows, "No collection by that name"
  elseif tab == community then
    local got = list.online[list.find] or {}
    if not got.themes then
      return {}, got.why and got.why .. " Enter tries again" or "Looking on ThemeSpace…"
    end
    return got.themes, find ~= "" and "Nobody shared one by that name" or nil
  end
  for _, theme in ipairs(list.themes) do
    local fits = tab == "All" or tab == "Favorites" and theme.starred or tab == "Mine" and (theme.mine or theme.note == "installed") or tab == "Official" and theme.official or list.inside and theme.inside and theme.inside[list.inside]
    if fits and found(theme.name) then
      rows[#rows + 1] = theme
    end
  end
  if tab == "All" and list.has_pick and found("My own settings") then
    rows[#rows + 1] = { forget = true, name = "My own settings" }
  end
  return rows, find ~= "" and "No theme by that name" or nil
end

-- The rows with the tabs and what's typed, before the themes.
local head = 3

-- Draws it again, and goes to `theme`, or to the first row without one.
local function draw(theme)
  local rows, none = listed()
  list.rows = rows
  local bar = {}
  for i, name in ipairs(list.tabs) do
    bar[i] = i == list.tab and "[" .. name .. "]" or " " .. name .. " "
  end
  local tab = list.tabs[list.tab]
  local names = tab == "Collections" and not list.inside
  local count = 0
  for _, row in ipairs(rows) do
    count = count + (row.forget and 0 or 1)
  end
  local hint = list.inside and "find in " .. list.inside or "type to find"
  local lines = {
    table.concat(bar, " "),
    "› " .. (list.find ~= "" and list.find or hint) .. " · " .. count .. (names and "" or tab == community and " online" or " of " .. #list.themes) .. (list.others ~= "" and " · Also changes " .. list.others or ""),
    "",
  }
  local at = 1
  for i, row in ipairs(rows) do
    local note = row.note or row.has and row.has ~= "both" and "only " .. row.has
    if row.inside and not row.id then
      local inside = 0
      for _, one in ipairs(list.themes) do
        inside = inside + (one.inside and one.inside[row.name] and 1 or 0)
      end
      note = inside .. (inside == 1 and " theme" or " themes")
    end
    at = row == theme and i or at
    lines[#lines + 1] = (row.on and "● " or "  ") .. row.name:gsub("%c", " ") .. (row.starred and " ★" or "") .. (note and "  (" .. note .. ")" or "")
  end
  if #rows == 0 then
    lines[#lines + 1] = "  " .. (none or empty[list.tabs[list.tab]] or "Nothing here")
  end
  local shown = list.pane.Buf
  shown.Type.Readonly = false
  shown.EventHandler:Replace(shown:Start(), shown:End(), table.concat(lines, "\n"))
  shown.Type.Readonly = true
  local pane = list.pane
  pane.Cursor:ResetSelection()
  pane.Cursor:GotoLoc(buffer.Loc(0, head + at - 1))
  if at == 1 then
    -- With the tabs in sight.
    pane:GetView().StartLine.Line = 0
  end
  pane:Relocate()
  local keys = { names and "Enter opens it" or "Enter puts it on" }
  if #list.tabs > 1 then
    keys[#keys + 1] = "Tab: next"
  end
  if list.knows then
    keys[#keys + 1] = not names and "Ctrl-f ★" or nil
    keys[#keys + 1] = "Ctrl-o imports"
    keys[#keys + 1] = tab == "Mine" and list.act.remove and "Ctrl-x removes" or nil
  end
  keys[#keys + 1] = "Esc closes"
  -- The tab's name too, as the tabs are out of sight further down.
  shown:SetOptionNative("statusformatl", tab .. " · " .. table.concat(keys, " · "))
end

local function current()
  return list.rows[list.pane.Cursor.Y - head + 1]
end

-- Asks what people published once nobody has typed for a moment, and once for the same words
-- unless that failed. So passing by sends nothing, and neither does half a word.
local function look()
  list.typed = list.typed + 1
  local this, typed, words = list, list.typed, list.find
  if list.tabs[list.tab] ~= community or list.online[words] and list.online[words].themes then
    return
  end
  list.online[words] = nil
  micro.After(time.ParseDuration("400ms"), function()
    if list ~= this or this.typed ~= typed then
      return
    end
    this.act.online(words, function(got, why)
      local asked = { why = why, themes = got and {} }
      this.online[words] = asked
      for _, theme in ipairs(got or {}) do
        -- One that's in the list already is that one, and Official has ThemeSpace's own.
        theme = this.by_id[theme.id] or theme
        this.by_id[theme.id] = theme
        if not theme.official then
          table.insert(asked.themes, theme)
        end
      end
      if list == this and this.tabs[this.tab] == community and this.find == words then
        draw()
      end
    end)
  end)
end

local function go(to)
  list.tab, list.inside = to, nil
  look()
  draw()
end

local function find(words)
  list.find = words
  look()
  draw()
end

-- Puts a theme that was just found in the list, with what it has now.
local function known(theme)
  for _, one in ipairs(list.themes) do
    if one == theme then
      return
    end
  end
  list.by_id[theme.id] = theme
  table.insert(list.themes, 1, theme)
end

local function star(theme, starred)
  local this = list
  this.act.star(theme, starred, function(why)
    if why then
      return say(why)
    end
    theme.starred = starred
    if list == this then
      known(theme)
      draw(current())
    end
  end)
end

-- `all` is an open list, or what one would have.
local function import(all, words)
  micro.InfoBar():Message("ThemeSpace: Importing…")
  all.act.import(words, function(got, why)
    if not got or not got[1] then
      return say(why or "there's nothing to import.")
    end
    local names, last = {}, nil
    for i, theme in ipairs(got) do
      last = all.by_id[theme.id] or theme
      last.mine = not last.official
      names[i] = last.name:gsub("%c", " ")
      if list == all then
        known(last)
      end
    end
    micro.InfoBar():Message("ThemeSpace: " .. table.concat(names, ", ") .. (last.official and " comes with ThemeSpace" or " in Mine now"))
    if list == all then
      list.find = ""
      for i, name in ipairs(list.tabs) do
        -- What comes with ThemeSpace isn't in Mine.
        if name == (last.official and "Official" or "Mine") then
          go(i)
        end
      end
      draw(last)
    end
  end)
end

local function open(bp, args)
  -- It can be asked for again from the list itself.
  if list then
    close()
    bp = micro.CurPane()
  end
  local all = read()
  if not all then
    return
  end
  local tabs, wanted = { "All" }, 1
  for _, one in ipairs({ { "Favorites", all.knows }, { "Mine", all.knows }, { "Official", all.knows }, { community, all.knows }, { "Collections", all.collections } }) do
    if one[2] then
      tabs[#tabs + 1] = one[1]
    end
  end
  local word, rest = #args > 0 and args[1] or nil, {}
  for i = 2, #args do
    rest[#rest + 1] = args[i]
  end
  for i, name in ipairs(tabs) do
    if word and name:lower() == word:lower() then
      wanted, word = i, nil
    end
  end
  if word == "import" and all.knows then
    return import(all, table.concat(rest, " "))
  elseif word == "own" then
    return put_on(bp, { forget = true })
  elseif word then
    local id = word == "favorite" and all.knows and (rest[1] or "") or word
    local theme = all.by_id[id]
    if not theme and id:find("^%w[%w-]*$") and not alone then
      -- The hub may know it by its code.
      theme = { id = id }
    end
    if not theme then
      return say("there's no theme called \"" .. id .. "\".")
    elseif word ~= "favorite" or not all.knows then
      return put_on(bp, theme)
    elseif theme.own then
      return say("only ThemeSpace's themes can be favorites.")
    end
    return all.act.star(theme, not theme.starred, function(why)
      if why then
        return say(why)
      end
      micro.InfoBar():Message("ThemeSpace: " .. theme.name .. (theme.starred and " isn't a favorite any more" or " is a favorite"))
    end)
  end
  local shown = buffer.NewBuffer("", "ThemeSpace")
  shown.Type.Scratch = true
  shown.Type.Readonly = true
  for name, value in pairs({ filetype = "themespace", ruler = false, softwrap = false, autosave = false, statusformatr = "" }) do
    shown:SetOptionNative(name, value)
  end
  all.tabs, all.tab, all.find, all.online, all.typed = tabs, wanted, "", {}, 0
  all.pane = bp:HSplitBuf(shown)
  list = all
  go(wanted)
end

-- What keys do in the list. In any other pane they do what they always do.
local function in_list(run)
  return function(bp, ...)
    if list == nil or bp ~= list.pane then
      return true
    end
    if run then
      run(...)
    end
    return false
  end
end

preRune = in_list(function(letter)
  find(list.find .. letter)
end)
preBackspace = in_list(function()
  find((list.find:gsub("[^\128-\191][\128-\191]*$", "")))
end)
preInsertNewline = in_list(function()
  local row = current()
  if row and row.inside and not row.id then
    list.inside, list.find = row.inside, ""
    draw()
  elseif row then
    close()
    put_on(micro.CurPane(), row)
  elseif #list.rows == 0 then
    look()
    draw()
  end
end)
preInsertTab = in_list(function()
  go(list.tab % #list.tabs + 1)
end)
preOutdentLine = in_list(function()
  go((list.tab - 2) % #list.tabs + 1)
end)
preEscape = in_list(function()
  if list.find ~= "" then
    find("")
  elseif list.inside then
    go(list.tab)
  else
    close()
  end
end)
preFind = in_list(function()
  local row = current()
  if row and row.own then
    say("only ThemeSpace's themes can be favorites.")
  elseif row and row.id and list.knows then
    star(row, not row.starred)
  end
end)
preOpenFile = in_list(function()
  if not list.knows then
    return
  end
  local this = list
  micro.InfoBar():Prompt("Import, a theme's code or link: ", "", "ThemeSpace", nil, function(words, canceled)
    if not canceled and words:find("%S") then
      import(this, words)
    end
  end)
end)
preCutLine = in_list(function()
  local row = current()
  if row and row.mine and list.act.remove then
    local why = list.act.remove(row)
    if why then
      return say(why)
    end
    for i = #list.themes, 1, -1 do
      if list.themes[i] == row and not row.on and not row.starred then
        table.remove(list.themes, i)
      end
    end
    draw()
  end
end)
-- The same keys would do these too, and a change can't be undone into the list before.
preAutocomplete, preCycleAutocompleteBack, preIndentSelection, preOutdentSelection = in_list(), in_list(), in_list(), in_list()
preCut, preUndo, preRedo = in_list(), in_list(), in_list()

function preQuit(bp)
  if list ~= nil and bp == list.pane then
    list = nil
  end
  return true
end

function init()
  config.MakeCommand("themespace", open, config.NoComplete)
  -- So the open tab is filled, and what's on stands out.
  config.AddRuntimeFileFromMemory(config.RTSyntax, "themespace", [[
filetype: themespace

detect:
    filename: "^themespace list$"

rules:
    - reverse: "^\\[[A-Z][a-z]+\\]| \\[[A-Z][a-z]+\\]"
    - special: "^● | ★$| ★  "
]])
  watch()
end
