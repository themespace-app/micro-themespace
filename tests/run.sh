#!/bin/sh
# Tries the plugin in the real micro, in a home of its own, which a tmux shows: tests/run.sh [micro]
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
home=$(mktemp -d)
export HOME="$home" XDG_CONFIG_HOME="$home/.config" XDG_DATA_HOME="$home/.local/share" XDG_STATE_HOME="$home/.local/state" XDG_CACHE_HOME="$home/.cache"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME/themespace"
hub="$home/hub"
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
trap 'tmux kill-server 2>/dev/null || true; sleep 0.3; rm -rf "$home" || true' EXIT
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
find_theme() { tmux send-keys C-f; sleep 0.2; tmux send-keys -l "$1"; sleep 0.2; tmux send-keys Enter; sleep 0.2; }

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
echo "All passed, in micro $("$app" -version | head -n 1)."
