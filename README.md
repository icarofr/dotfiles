# dotfiles

Minimal shared dotfiles for the Linux fleet. Source of truth lives under
`.config/`.

## Fleet model

All four Linux fleet hosts — `backstage-btm`, `la-machine`,
`supersonic-records` and `le-klub` — share the exact same Linux dotfiles and
the exact same `~/.config/` symlinks, installed by `scripts/install-linux.sh`.
macOS (`petit-bain`) is intentionally allowed to diverge and remain bespoke.

## Fresh Linux bootstrap

The installer is zero-dependency POSIX `sh` — it needs neither `stow` nor
`nushell`. It resolves the repo root from its own location, so it works whether
the repo is cloned at `~/Code/dotfiles`, `~/projects/dotfiles` or anywhere else.

```sh
git clone https://github.com/icarofr/dotfiles.git ~/Code/dotfiles
cd ~/Code/dotfiles
./scripts/install-linux.sh
./scripts/verify-linux.sh
```

Preview without changing anything:

```sh
./scripts/install-linux.sh --dry-run
```

The installer is idempotent. Already-correct symlinks are reported as `OK`;
an identical regular file is replaced cleanly with the symlink (no `.bak`);
a diverged file, directory or wrong symlink is backed up to
`<path>.bak.<UTC-timestamp>` before linking. Host-local runtime files are
never touched.

Dangling symlinks under `~/.config/` that point inside this repo (for example
from a config that was removed from the repo) are pruned cleanly, and an
empty top-level config directory left behind is removed if empty. `--dry-run`
reports these as `WOULD PRUNE` without changing anything.

If an existing parent directory under `~/.config/` is itself a symlink (for
example a `stow` tree-fold into the repo), it is unfolded safely before
linking — symlinks into the repo are removed without touching the repo, and
external parent symlinks are backed up first.

## Managed symlinks

| Managed path under `~/.config/` | Points to repo file/dir |
| --- | --- |
| `fastfetch/config.jsonc` | `.config/fastfetch/config.jsonc` |
| `fastfetch/fleet.jsonc` | `.config/fastfetch/fleet.jsonc` |
| `fish/config.fish` | `.config/fish/config.fish` |
| `fish/conf.d/theme.fish` | `.config/fish/conf.d/theme.fish` |
| `fish/fish_plugins` | `.config/fish/fish_plugins` |
| `fish/functions/<name>.fish` (each file: `catf`, `fetch`, `fish_prompt`, `la`, `ll`, `lla`, `ls`, `neofetch`, `tree`) | `.config/fish/functions/<name>.fish` |
| `helix/config.toml` | `.config/helix/config.toml` |
| `helix/languages.toml` | `.config/helix/languages.toml` |
| `zellij/config.kdl` | `.config/zellij/config.kdl` |
| `zellij/layouts/compact_top.kdl` | `.config/zellij/layouts/compact_top.kdl` |
| `nushell/config.nu` | `.config/nushell/config.nu` |
| `nushell/env.nu` | `.config/nushell/env.nu` |
| `nushell/modules` | `.config/nushell/modules` (directory) |
| `nushell/vendor` | `.config/nushell/vendor` (directory) |

Hardware keyboard Vial backups live under `.config/keyboards/silakka54/` and
are intentionally not symlinked.

## Untouched host-local files

These are deliberately not managed by `install-linux.sh` and are preserved
across installs and re-runs:

- `~/.config/fish/fish_variables`
- `~/.config/fish/local.fish` (optional untracked host-local fish override)
- `~/.config/fish/conf.d/fzf.fish` and any other host-local `conf.d` file
- `~/.config/fish/functions/` files not present in this repo (fisher plugins,
  local functions)
- `~/.config/nushell/history.sqlite3`, `~/.config/nushell/history.txt`
- `~/.config/containers/`, `~/.config/systemd/`, `~/.config/beszel/`,
  `~/.config/gh/`, `~/.config/mise/` and other host-local config directories

`fish/config.fish` sources `~/.config/fish/local.fish` at the very end when it
exists, so per-host overrides stay out of the repo.

## Verification

```sh
./scripts/verify-linux.sh
```

`verify-linux.sh` is the single verifier. It checks every managed symlink
exists, is a symlink and resolves (`readlink -f`) to the matching repo path,
runs `sh -n` on both Linux scripts, and — when `fish` is installed — runs
`fish --no-execute` on every `.fish` file under `.config/fish/`.

To verify only the repo contents on a fresh checkout (no `~/.config` links):

```sh
./scripts/verify-linux.sh --repo-only
```
