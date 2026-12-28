<a href="https://themespace.app"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/micro-dark.svg"><img src="docs/readme/micro-light.svg" width="100%" alt="ThemeSpace for micro: pick themes inside micro"></picture></a>

<p>
  <a href="LICENSE"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/license-dark.svg"><img src="docs/readme/license-light.svg" height="22" alt="license: MIT"></picture></a>
  <a href="https://themespace.app/explore"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/themes-dark.svg"><img src="docs/readme/themes-light.svg" height="22" alt="themes: 447"></picture></a>
</p>

Press `Ctrl` `E` in micro, type `themespace`, press Enter. Pick a theme with Enter, and it's on at once.

- **447 themes come with it**, and the ones micro already has are in the same list.
- **It stays the next time micro starts**, as micro's own `colorscheme` setting.
- **"My own settings"**, last in the list, goes back to what you had.
- **By name too:** `themespace dracula`.

It works offline, contacts nobody, and needs nothing else installed.

## Install it

```sh
git clone https://github.com/themespace-app/micro-themespace ~/.config/micro/plug/themespace
```

The folder has to be called `themespace`. micro shows a theme's exact colors if your terminal has
true color and `MICRO_TRUECOLOR=1` is set.

## With the ThemeSpace hub

If the [hub](https://github.com/themespace-app/hub) has micro, a theme picked here is for every app
in micro's group, and the list says which. The hub adds this itself, so you don't need to install it too.

## Working on it

`tests/run.sh` tries it in the real micro, in a home of its own. The themes are written by
[core](https://github.com/themespace-app/core): `scripts/themes.sh` writes them again, from the
commit in `core.txt`. The hub ships `themespace.lua` as it is here.

[MIT](LICENSE)
