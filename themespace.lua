-- ThemeSpace in micro. `themespace` on its command line (Ctrl-e) lists the themes. If the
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
local themes, list, last = {}, nil, nil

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

-- What the hub says. Nothing if it went wrong, and false if there's none or it doesn't
-- have micro.
local function call(args)
  local program = (text_of(folder("XDG_DATA_HOME", "/.local/share") .. "/themespace/program") or ""):gsub("%s+$", "")
  local _, gone = os.Stat(program)
  if program == "" or gone ~= nil then
    return false
  end
  local text, failed = shell.ExecCommand(program, "pick", "--app", "micro", unpack(args))
  if failed == nil then
    return text
  elseif failed:Error() == "exit status 3" then
    return false
  end
  say((text:gsub("%s+$", "")))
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

local function from_hub()
  local text = call({ "--lines" })
  if not text then
    return text
  end
  local worn = nil
  themes = {}
  for line in text:gmatch("[^\n]+") do
    local parts = {}
    for part in (line .. "\t"):gmatch("([^\t]*)\t") do
      parts[#parts + 1] = part
    end
    if worn == nil then
      worn = { light = parts[1], dark = parts[2], others = parts[3] }
    else
      themes[#themes + 1] = { id = parts[1], name = parts[2], has = parts[3] }
    end
  end
  return worn
end

-- Color schemes micro has already: those someone installed first, and the ones it came
-- with last. A pick of one is only for micro.
local function with_installed(on)
  local mine, built_in, seen = {}, {}, {}
  local all = config.ListRuntimeFiles(config.RTColorscheme)
  for i = 1, #all do
    local name = all[i]
    -- Ours, and the hub's.
    if name ~= "themespace" and name ~= "themespace-hub" and not seen[name] then
      seen[name] = true
      local _, gone = os.Stat(config.ConfigDir .. "/colorschemes/" .. name .. ".micro")
      local list = gone == nil and mine or built_in
      list[#list + 1] = { id = "own:" .. name, name = name, note = gone == nil and "installed" or "built in" }
    end
  end
  local first, rest = {}, {}
  for _, some in ipairs({ mine, themes, built_in }) do
    for _, theme in ipairs(some) do
      local to = theme.id == on and first or rest
      to[#to + 1] = theme
    end
  end
  for _, theme in ipairs(rest) do
    first[#first + 1] = theme
  end
  if kept_pick() then
    first[#first + 1] = { id = "own", name = "My own settings" }
  end
  themes = first
end

local function read()
  local worn = from_hub()
  if worn == false then
    if not alone then
      say("micro isn't in the hub any more.")
      return nil
    end
    local on = kept_pick()
    themes = alone.lines(on)
    worn = { light = on, dark = on, others = "" }
  end
  if worn then
    local on = kept_pick()
    with_installed(on and on:find("^own:") and on or worn.dark)
  end
  return worn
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

local function put_on(bp, id)
  if id == "own" then
    local _, theirs = kept_pick()
    keep(nil)
    set(bp, theirs or "default")
    return
  end
  local own = id:match("^own:(.*)")
  if own then
    if keep(id) then
      set(bp, own)
    end
    return
  end
  local said = call({ id })
  if said then
    -- The hub's is on now, and stays.
    keep(nil)
    changed()
  elseif said == false and alone then
    local text = alone.text(id)
    if not text then
      return say("there's no theme called \"" .. id .. "\".")
    end
    os.MkdirAll(config.ConfigDir .. "/colorschemes", 493)
    local file, why = io.open(config.ConfigDir .. "/colorschemes/" .. alone.scheme .. ".micro", "w")
    if not file then
      return say(why)
    end
    file:write(text)
    file:close()
    if keep(id) then
      set(bp, alone.scheme)
    end
  end
end

local function close()
  local pane = list
  list = nil
  if pane then
    pane:ForceQuit()
  end
end

local function open(bp, args)
  if #args > 0 then
    put_on(bp, args[1])
    return
  end
  local worn = read()
  if not worn then
    return
  end
  local lines = {}
  local own = kept_pick()
  local on = own and own:find("^own:") and own or worn.dark or worn.light
  for i, theme in ipairs(themes) do
    local note = theme.note or theme.has and theme.has ~= "both" and "only " .. theme.has
    lines[i] = (theme.id == on and "● " or "  ") .. theme.name .. (note and "  (" .. note .. ")" or "")
  end
  local shown = buffer.NewBuffer(table.concat(lines, "\n"), "ThemeSpace")
  shown.Type.Scratch = true
  shown.Type.Readonly = true
  shown:SetOptionNative("ruler", false)
  shown:SetOptionNative("statusformatr", "")
  shown:SetOptionNative("statusformatl", "Enter puts it on, Ctrl-f finds, Ctrl-q closes" .. (worn.others ~= "" and ". Also changes " .. worn.others or ""))
  list = bp:HSplitBuf(shown)
end

function preInsertNewline(bp)
  if list == nil or bp ~= list then
    return true
  end
  local theme = themes[bp.Cursor.Y + 1]
  close()
  if theme then
    put_on(micro.CurPane(), theme.id)
  end
  return false
end

function preQuit(bp)
  if list ~= nil and bp == list then
    list = nil
  end
  return true
end

function init()
  config.MakeCommand("themespace", open, config.NoComplete)
  watch()
end
