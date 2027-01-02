#!/bin/sh
# Tries the plugin in the real micro, in a home of its own, which a tmux shows: tests/run.sh [micro]
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
home=$(mktemp -d)
export HOME="$home" XDG_CONFIG_HOME="$home/.config" XDG_DATA_HOME="$home/.local/share" XDG_STATE_HOME="$home/.local/state" XDG_CACHE_HOME="$home/.cache"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME/themespace"
hub="$home/hub"
# Nothing here can reach the real website.
export http_proxy=http://127.0.0.1:1 https_proxy=http://127.0.0.1:1 no_proxy=127.0.0.1 THEMESPACE_SERVER=http://127.0.0.1:1
site=""
step() { echo "- $1"; }
fail() { tmux capture-pane -p -S -60 >&2 || true; echo "FAILED: $1" >&2; exit 1; }
same() { [ "$1" = "$2" ] || fail "\"$1\" is not \"$2\""; }
# Up to 5 seconds, for what an app does in its own time.
until_so() {
  what=$1; shift
  for _ in $(seq 50); do if "$@"; then return; fi; sleep 0.1; done
  fail "$what"
}
app=$(readlink -f "$(command -v "${1:-micro}")")
unset TMUX
export TERM=xterm-256color COLORTERM=truecolor TMUX_TMPDIR="$home"
trap '[ -z "$site" ] || kill "$site"; tmux kill-server 2>/dev/null || true; sleep 0.3; rm -rf "$home" || true' EXIT
tmux -f /dev/null new-session -d -x 110 -y 36 "sleep 1000"
tmux set -g remain-on-exit on; tmux set -g escape-time 10; tmux set -ga terminal-features ",*:RGB"
shows() { tmux capture-pane -p | grep -qF "$1"; }
hides() { ! shows "$1"; }
# A color as the terminal is told, behind the text or in it.
colored() { tmux capture-pane -pe | grep -qE "[34]8;2;$1"; }
uncolored() { ! colored "$1"; }
export MICRO_TRUECOLOR=1
settings="$XDG_CONFIG_HOME/micro/settings.json"
mkdir -p "$XDG_CONFIG_HOME/micro/plug" "$XDG_CONFIG_HOME/micro/colorschemes"
ln -s "$here" "$XDG_CONFIG_HOME/micro/plug/themespace"
printf 'color-link default "#abcdef,#123456"\n' >"$XDG_CONFIG_HOME/micro/colorschemes/mine.micro"
printf '{\n    "colorscheme": "mine",\n    "tabsize": 3\n}\n' >"$settings"
echo "Some text" >"$home/a.txt"
start() { tmux respawn-pane -k "exec '$app' '$home/a.txt'"; until_so "micro didn't start" shows "Some text"; sleep 0.3; }
command() { tmux send-keys C-e; sleep 0.3; tmux send-keys -l "$1"; tmux send-keys Enter; }
menu() { command themespace; until_so "no list" shows "Enter puts it on"; }
find_theme() { tmux send-keys -l -- "$1"; until_so "not typed: $1" shows "› $1"; until_so "not found: $1" found "$1"; }
# In a row of its own, and not only where it was typed.
found() { tmux capture-pane -p | grep -v "›" | grep -qF -- " $1"; }

step "nothing changes until a pick"
cp "$settings" "$home/before"
start
until_so "theirs isn't on" colored "18;52;86"
menu
shows "mine  (installed)" || fail "one that was installed isn't there"
[ -z "${LOOK:-}" ] || tmux capture-pane -pe >"$LOOK"
tmux send-keys C-q; until_so "still open" hides "Enter puts it on"
cmp "$settings" "$home/before" || fail "listing changed something"

step "a pick puts it on"
menu; find_theme Dracula; tmux send-keys Enter
until_so "not put on" colored "40;42;54"
grep -q '"tabsize": 3' "$settings" || fail "their settings are gone"

step "it stays when micro starts again"
start; until_so "not kept" colored "40;42;54"
menu; shows "● Dracula" || fail "it isn't marked"
tmux send-keys C-q; until_so "still open" hides "Enter puts it on"

step "one that micro had, by name, and the way back"
command "themespace own:monokai"; until_so "not put on" uncolored "40;42;54"
grep -q '"colorscheme": "monokai"' "$settings" || fail "not kept"
command "themespace own"; until_so "not back" colored "18;52;86"
cmp "$settings" "$home/before" || { cat "$settings"; fail "their settings aren't as they were"; }

step "with the hub, it's the hub's"
command "themespace nord"; until_so "not put on" colored "46;52;64"
cat >"$hub" <<'END'
#!/bin/sh
[ "$3" = micro ] || exit 1
[ "$4" = --lines ] && printf 'x\tx\tZed\nx\tFrom the hub\tdark\t#010203\t#ffffff\t#ff00ff\n'
[ "$4" = x ] && printf 'color-link default "#ffffff,#010203"\n' >"$XDG_CONFIG_HOME/micro/colorschemes/hubs.micro" && printf '{"colorscheme": "hubs"}\n' >"$XDG_CONFIG_HOME/micro/settings.json"
exit 0
END
chmod +x "$hub"; echo "$hub" >"$XDG_DATA_HOME/themespace/program"
mkdir -p "$XDG_CONFIG_HOME/micro/colorschemes"; cp "$here/data/theme.micro" "$XDG_CONFIG_HOME/micro/colorschemes/themespace-hub.micro"
menu
shows "Also changes Zed" || fail "it doesn't say what else changes"
hides Comfy || fail "the plugin's own themes are there too"
hides themespace-hub || fail "the hub's own file is there"
find_theme "From the hub"; tmux send-keys Enter
until_so "not put on" colored "1;2;3"
[ ! -e "$XDG_STATE_HOME/themespace/micro" ] || fail "the old pick is kept"

step "a hub without micro, none, and one that fails"
printf '#!/bin/sh\nexit 3\n' >"$hub"; command "themespace dracula"; until_so "not put on" colored "40;42;54"
rm "$hub"; command "themespace nord"; until_so "not put on" colored "46;52;64"
printf '#!/bin/sh\necho "It broke."; exit 1\n' >"$hub"; chmod +x "$hub"
command themespace; until_so "it says nothing" shows "ThemeSpace: It broke."
rm "$hub" "$XDG_DATA_HOME/themespace/program"

# The open one is the one in brackets.
on_tab() { [ "$(tab_now)" = "$1" ]; }
tab_now() { tmux capture-pane -p | sed -n 's/.*\[\(All\|Favorites\|Mine\|Official\|Community\|Collections\)\].*/\1/p'; }
left_tab() { ! on_tab "$1"; }
open_tab() {
  for _ in 1 2 3 4 5 6; do
    was=$(tab_now)
    if [ "$was" = "$1" ]; then return; fi
    tmux send-keys Tab; until_so "it stays on $was" left_tab "$was"
  done
  fail "no tab $1"
}
leave() { tmux send-keys C-q; until_so "still open" hides "Esc closes"; }
import() { tmux send-keys C-o; until_so "no question" shows "Import, a theme's code or link:"; tmux send-keys -l -- "$1"; tmux send-keys Enter; }
picture() { [ -z "${SHOTS:-}" ] || tmux capture-pane -pe >"$SHOTS/$1"; }
asked() { [ "$(wc -l <"$home/asked")" = "$1" ]; }

step "each tab"
python3 "$here/tests/site.py" "$home" "$here/data/themes.tsv" >"$home/port" & site=$!
until_so "no website" [ -s "$home/port" ]
: >"$home/asked"
export THEMESPACE_SERVER="http://127.0.0.1:$(cat "$home/port")"
tmux set-environment -g THEMESPACE_SERVER "$THEMESPACE_SERVER"
printf 'color-link default "#abcdef,#123456"\n' >"$XDG_CONFIG_HOME/micro/colorschemes/mine.micro"
printf '{"colorscheme": "mine"}\n' >"$settings"; cp "$settings" "$home/before"
rm "$XDG_CONFIG_HOME/micro/colorschemes/hubs.micro"
start; menu; on_tab All || fail "All isn't open"
filled() { # is this text drawn filled? tmux writes a color code only where it changes, maybe lines earlier
  tmux capture-pane -pe | python3 -c '
import re, sys
before, found, _ = sys.stdin.read().partition(sys.argv[1])
on = False
for code in re.findall(r"\x1b\[([0-9;]*)m", before):
    on = code == "7" or (on and code not in ("", "0", "27"))
sys.exit(not (found and on))' "$1"
}
filled "[All]" || fail "the open tab isn't filled"
filled "Favorites" && fail "a tab that isn't open is filled"
shows "· 687 of 687" || fail "no count"
picture all
open_tab Favorites; until_so "it says nothing" shows "Press Ctrl-f on a theme"
open_tab Mine; until_so "theirs isn't there" shows "mine  (installed)"; hides "built in" || fail "micro's own are there"
open_tab Official; until_so "not ThemeSpace's" shows "· 661 of 687"
open_tab Collections; until_so "no collections" shows "Gruvbox  (9 themes)"
picture collections
tmux send-keys -l "atel"; until_so "not found" hides "Gruvbox"; tmux send-keys Enter; until_so "it doesn't open" shows "Atelier Cave"
shows "· 10 of 687" || fail "not its themes"
picture collection
tmux send-keys Escape; until_so "no way back" shows "Gruvbox  (9 themes)"
tmux send-keys BTab; until_so "no way back" on_tab Community; tmux send-keys BTab; until_so "no way back" on_tab Official
tmux send-keys Escape; until_so "still open" hides "Esc closes"
shows "Some text" || fail "the file isn't as it was"

step "only Community asks, and nothing bad comes out of it"
menu; find_theme Dracula; tmux send-keys C-f; until_so "not starred" shows "Dracula ★"; leave
asked 0 || fail "it asked when nobody did"
command "themespace community"; until_so "nothing came" shows "Moss"
picture community
for bad in "A path" "A command" "Two words" "No hex" "Short" "Nothing in it"; do hides "$bad" || fail "it took: $bad"; done
shows "· 2 online" || fail "not those two"
shows "Sly\"'\$(touch" || fail "its name isn't as it's written"
tmux send-keys -l "moss & co"; until_so "no search" shows "· 1 online"
tail -n 1 "$home/asked" | grep -qxE "/api/plugins/micro/themes\?q=moss(%20|\+)%26(%20|\+)co" || fail "it sent something else"
tmux send-keys Escape; until_so "not all again" shows "· 2 online"
asked 2 || fail "it asked for half a word, or again for the same"

step "one from online, starred and worn"
tmux send-keys Down; sleep 0.1; tmux send-keys C-f; until_so "not starred" shows " ★"
tmux send-keys Enter; until_so "not put on" colored "16;17;18"
[ ! -e "$home/broken-out" ] || fail "it broke out"

step "imports by code and by link"
menu; import "K7M2-QX9A, https://themespace.app/themes/kqmx-htzr?x=1"
until_so "not in Mine" on_tab Mine; until_so "not there" shows "Fern"; shows "Moss" || fail "only one is there"
import "nord"; until_so "it says nothing" shows "That isn't a theme's code or link."
import "BBBBB"; until_so "it says nothing" shows "No theme you can open has the code BBBBB."
leave
command "themespace favorite nord"; until_so "it says nothing" shows "Nord is a favorite"
command "themespace import kqmxhtzr"; until_so "it says nothing" shows "Fern in Mine now"

step "without internet, they're all still there"
export THEMESPACE_SERVER=http://127.0.0.1:1; tmux set-environment -g THEMESPACE_SERVER "$THEMESPACE_SERVER"
start; until_so "not kept" colored "16;17;18"
menu; shows "● Sly" || fail "it isn't marked"
open_tab Favorites; until_so "not starred" shows "· 3 of 690"; shows "Dracula ★" || fail "a favorite is gone"
open_tab Mine; until_so "not in Mine" shows "· 3 of 690"
find_theme Fern; tmux send-keys C-x; until_so "not taken out" shows "· 0 of 689"; tmux send-keys Escape; until_so "it's still typed" shows "type to find"
open_tab Community; until_so "it doesn't say so" shows "Couldn't reach ThemeSpace. Enter tries again"
tmux send-keys Enter; until_so "it doesn't try" shows "Looking on ThemeSpace…"; until_so "it's stuck" shows "Couldn't reach ThemeSpace. Enter tries again"
leave; menu; find_theme Moss; tmux send-keys Enter; until_so "not put on" colored "11;26;18"
start; until_so "not kept" colored "11;26;18"
menu; find_theme "My own settings"; tmux send-keys Enter; until_so "not back" colored "18;52;86"
grep -q '"colorscheme": "mine"' "$settings" || fail "their settings aren't as they were"

step "with the hub, tabs, stars, import and Community are the hub's"
cat >"$hub" <<'END'
#!/bin/sh
echo "$*" >>"$HOME/told"
worn='x\tx\tZed\tTwo of them|None\n'
case $4 in
  --lines) printf "$worn"'x\tFrom the hub\tdark\t#010203\t#ffffff\t#ff00ff\to\tTwo of them\ny\tTheir own\tdark\t#010203\t#ffffff\t#ff00ff\tmf\tTwo of them\n' ;;
  --online) sleep 2; printf "$worn"'--lines\tAn option\tdark\t#010203\t#ffffff\t#ff00ff\t\t\nk7m2qx9a\tMoss\tdark\t#010203\t#ffffff\t#ff00ff\t\t\n' ;;
  --import) printf "$worn"'kqmxhtzr\tFern\tdark\t#010203\t#ffffff\t#ff00ff\tm\t\n' ;;
esac
END
chmod +x "$hub"; echo "$hub" >"$XDG_DATA_HOME/themespace/program"
told() { grep -qxF -- "pick --app micro $1" "$home/told"; }
menu; shows "● " || fail "it isn't marked"; shows "· 28 of 28" || fail "not the hub's and micro's"
open_tab Favorites; until_so "not its favorites" shows "Their own ★"; shows "· 1 of 28" || fail "others are there"
open_tab Mine; until_so "not its own" shows "· 2 of 28"
open_tab Official; until_so "not its official ones" shows "· 1 of 28"
open_tab Collections; until_so "not its collections" shows "Two of them  (2 themes)"
tmux send-keys BTab; until_so "it says nothing" shows "Looking on ThemeSpace…"; sleep 0.6
# Keys still work while it looks.
tmux send-keys BTab; until_so "it's stuck" on_tab Official; hides "Moss" || fail "it didn't wait"
tmux send-keys Tab; until_so "nothing came" shows "Moss"; hides "An option" || fail "an ID can be an option"
tmux send-keys -l -- "-moss"; until_so "the words are an option" told "--online --lines -- -moss"; until_so "nothing came" shows "Moss"
tmux send-keys C-f; until_so "not starred" shows "Moss ★"; told "--star -- k7m2qx9a" || fail "the hub wasn't told"
import "-x kqmx-htzr"; until_so "not there" shows "Fern"; on_tab Mine || fail "not in Mine"
told "--import --lines -- -x kqmx-htzr" || fail "the hub wasn't told"
tmux send-keys Enter; until_so "not picked" told "kqmxhtzr"

step "only the hub's file, with a new hub and an old one"
rm "$XDG_CONFIG_HOME/micro/plug/themespace"; mkdir "$XDG_CONFIG_HOME/micro/plug/themespace"; cp "$here/themespace.lua" "$XDG_CONFIG_HOME/micro/plug/themespace/"
start; menu; shows "From the hub" || fail "not the hub's"; open_tab Collections; leave
cat >"$hub" <<'END'
#!/bin/sh
echo "$*" >>"$HOME/told"
[ "$4" = --lines ] && printf 'x\tx\tZed\nx\tFrom the hub\tdark\t#010203\t#ffffff\t#ff00ff\n'
exit 0
END
menu; shows "● " || fail "it isn't marked"
for gone in Favorites Mine Official Community Collections Ctrl-o; do hides "$gone" || fail "$gone is there, and that hub doesn't have it"; done
tmux send-keys Tab C-f C-o; sleep 0.3; shows "From the hub" || fail "it's stuck"; tmux send-keys Enter; until_so "not picked" told "x"
printf '#!/bin/sh\nexit 3\n' >"$hub"; command themespace; until_so "it says nothing" shows "micro isn't in the hub any more."
echo "All passed, in micro $("$app" -version | head -n 1)."
