<a href="https://themespace.app"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/micro-dark.svg"><img src="docs/readme/micro-light.svg" width="100%" alt="ThemeSpace for micro: pick themes inside micro"></picture></a>

<p>
  <a href="LICENSE"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/license-dark.svg"><img src="docs/readme/license-light.svg" height="22" alt="license: MIT"></picture></a>
  <a href="https://themespace.app/explore"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/themes-dark.svg"><img src="docs/readme/themes-light.svg" height="22" alt="themes: 661"></picture></a>
</p>

Press `Ctrl` `E` in micro, type `themespace`, press Enter. Pick a theme with Enter, and it's on at once.

- **661 themes come with it**, and the ones micro already has are in the same list. Type to find one.
- **Tabs** for your favorites, your own, ThemeSpace's, what people share, and collections. `Tab` goes
  through them, and `Ctrl` `F` makes a theme a favorite.
- **More online.** Community has what people publish on [themespace.app](https://themespace.app/explore).
  `Ctrl` `O` imports a theme by its code or link. What you pick or star there stays, also without internet.
- **It stays the next time micro starts**, as micro's own `colorscheme` setting.
- **"My own settings"**, last in the list, goes back to what you had.
- **Without the list too:** `themespace dracula`, `themespace favorite dracula`, `themespace import` with
  a code, and `themespace community` to open it there.

It works offline. Only Community and importing contact ThemeSpace. They send what you typed, and need curl.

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
