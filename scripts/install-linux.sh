#!/bin/sh
# Zero-dependency Linux dotfiles installer for the icarofr dotfiles repo.
#
# Creates the canonical ~/.config symlinks shared by every Linux fleet host.
# Host-local runtime files (fish_variables, fish/local.fish, conf.d/fzf.fish,
# nushell/history.*, containers/, systemd/, beszel/, gh/, mise/, ...) are
# never touched.
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
CONFIG_ROOT="$REPO_ROOT/.config"
DST_ROOT="${HOME}/.config"
DRY_RUN=0

usage() {
    cat <<'EOF'
Usage: scripts/install-linux.sh [--dry-run]

Create or update the managed ~/.config symlinks on a Linux host.
  --dry-run, -n   Show what would change without modifying anything.
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --dry-run|-n) DRY_RUN=1 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "install-linux: unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
    shift
done

TS=$(date -u +%Y%m%dT%H%M%SZ)

# link_path SRC DST
#   - already canonical symlink        -> OK, skip
#   - regular file identical to SRC    -> replace cleanly, no backup
#   - diverged file/dir/wrong symlink  -> back up to DST.bak.<UTC>, then link
link_path() {
    src=$1
    dst=$2

    if [ ! -e "$src" ] && [ ! -L "$src" ]; then
        echo "install-linux: missing repo source: $src" >&2
        exit 1
    fi

    src_canon=$(readlink -f "$src")

    if [ "$DRY_RUN" -eq 1 ]; then
        if [ -L "$dst" ] && [ "$(readlink -f "$dst" 2>/dev/null || true)" = "$src_canon" ]; then
            echo "OK (dry-run) $dst -> $src_canon"
        elif [ -f "$src" ] && [ -f "$dst" ] && [ ! -L "$dst" ] && cmp -s "$src" "$dst"; then
            echo "WOULD REPLACE identical file with symlink: $dst"
        elif [ -e "$dst" ] || [ -L "$dst" ]; then
            echo "WOULD BACKUP and link: $dst -> $src_canon"
        else
            echo "WOULD LINK: $dst -> $src_canon"
        fi
        return 0
    fi

    dst_dir=$(dirname -- "$dst")
    mkdir -p -- "$dst_dir"

    if [ -L "$dst" ] && [ "$(readlink -f "$dst" 2>/dev/null || true)" = "$src_canon" ]; then
        echo "OK $dst -> $src_canon"
        return 0
    fi

    if [ -f "$src" ] && [ -f "$dst" ] && [ ! -L "$dst" ] && [ ! -d "$dst" ] && cmp -s "$src" "$dst"; then
        rm -f -- "$dst"
        ln -s -- "$src_canon" "$dst"
        echo "LINK $dst -> $src_canon (replaced identical file)"
        return 0
    fi

    if [ -e "$dst" ] || [ -L "$dst" ]; then
        backup="${dst}.bak.${TS}"
        n=1
        while [ -e "$backup" ] || [ -L "$backup" ]; do
            backup="${dst}.bak.${TS}.${n}"
            n=$((n + 1))
        done
        mv -- "$dst" "$backup"
        echo "BACKUP $dst -> $backup"
    fi

    # Use plain `ln -s` (not `ln -sfn`) so an existing real directory can never
    # be linked inside; any existing destination was moved above.
    ln -s -- "$src_canon" "$dst"
    echo "LINK $dst -> $src_canon"
}

# Core configs
link_path "$CONFIG_ROOT/fastfetch/config.jsonc" "$DST_ROOT/fastfetch/config.jsonc"
link_path "$CONFIG_ROOT/fish/config.fish" "$DST_ROOT/fish/config.fish"
link_path "$CONFIG_ROOT/fish/conf.d/theme.fish" "$DST_ROOT/fish/conf.d/theme.fish"
link_path "$CONFIG_ROOT/fish/fish_plugins" "$DST_ROOT/fish/fish_plugins"

# Fish functions: link each file individually so host-local functions and
# fisher plugins in ~/.config/fish/functions are preserved.
for f in "$CONFIG_ROOT"/fish/functions/*.fish; do
    [ -e "$f" ] || continue
    name=$(basename -- "$f")
    link_path "$f" "$DST_ROOT/fish/functions/$name"
done

# Helix
link_path "$CONFIG_ROOT/helix/config.toml" "$DST_ROOT/helix/config.toml"
link_path "$CONFIG_ROOT/helix/languages.toml" "$DST_ROOT/helix/languages.toml"

# Starship
link_path "$CONFIG_ROOT/starship/starship.toml" "$DST_ROOT/starship/starship.toml"

# Zellij
link_path "$CONFIG_ROOT/zellij/config.kdl" "$DST_ROOT/zellij/config.kdl"
link_path "$CONFIG_ROOT/zellij/layouts/compact_top.kdl" "$DST_ROOT/zellij/layouts/compact_top.kdl"

# Nushell: link files and directories individually so local history.sqlite3 /
# history.txt in ~/.config/nushell are never touched.
link_path "$CONFIG_ROOT/nushell/config.nu" "$DST_ROOT/nushell/config.nu"
link_path "$CONFIG_ROOT/nushell/env.nu" "$DST_ROOT/nushell/env.nu"
link_path "$CONFIG_ROOT/nushell/modules" "$DST_ROOT/nushell/modules"
link_path "$CONFIG_ROOT/nushell/vendor" "$DST_ROOT/nushell/vendor"

if [ "$DRY_RUN" -eq 1 ]; then
    echo "install-linux: dry-run complete (no changes made)"
else
    echo "install-linux: done"
fi
