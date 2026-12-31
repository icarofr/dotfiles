#!/bin/sh
# Zero-dependency verifier for the Linux fleet dotfiles setup.
#
# Checks that every managed ~/.config symlink exists, is a symlink and resolves
# to the matching file/dir in this repo. Also syntax-checks the Linux scripts
# with `sh -n` and all fish files with `fish --no-execute` when fish is present.
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
CONFIG_ROOT="$REPO_ROOT/.config"
DST_ROOT="${HOME}/.config"
failures=0

fail() {
    echo "FAIL $1" >&2
    failures=$((failures + 1))
}

check_link() {
    src=$1
    dst=$2

    if [ ! -e "$src" ] && [ ! -L "$src" ]; then
        fail "missing repo source: $src"
        return 0
    fi

    src_canon=$(readlink -f "$src")

    if [ ! -L "$dst" ]; then
        if [ -e "$dst" ]; then
            fail "not a symlink: $dst (expected -> $src_canon)"
        else
            fail "missing symlink: $dst (expected -> $src_canon)"
        fi
        return 0
    fi

    dst_canon=$(readlink -f "$dst" 2>/dev/null || true)
    if [ "$dst_canon" != "$src_canon" ]; then
        fail "wrong symlink target: $dst -> ${dst_canon:-<broken>} (expected $src_canon)"
    else
        echo "OK $dst -> $src_canon"
    fi
}

# Core configs
check_link "$CONFIG_ROOT/fastfetch/config.jsonc" "$DST_ROOT/fastfetch/config.jsonc"
check_link "$CONFIG_ROOT/fish/config.fish" "$DST_ROOT/fish/config.fish"
check_link "$CONFIG_ROOT/fish/conf.d/theme.fish" "$DST_ROOT/fish/conf.d/theme.fish"
check_link "$CONFIG_ROOT/fish/fish_plugins" "$DST_ROOT/fish/fish_plugins"

for f in "$CONFIG_ROOT"/fish/functions/*.fish; do
    [ -e "$f" ] || continue
    name=$(basename -- "$f")
    check_link "$f" "$DST_ROOT/fish/functions/$name"
done

# Helix
check_link "$CONFIG_ROOT/helix/config.toml" "$DST_ROOT/helix/config.toml"
check_link "$CONFIG_ROOT/helix/languages.toml" "$DST_ROOT/helix/languages.toml"

# Starship
check_link "$CONFIG_ROOT/starship/starship.toml" "$DST_ROOT/starship/starship.toml"

# Zellij
check_link "$CONFIG_ROOT/zellij/config.kdl" "$DST_ROOT/zellij/config.kdl"
check_link "$CONFIG_ROOT/zellij/layouts/compact_top.kdl" "$DST_ROOT/zellij/layouts/compact_top.kdl"

# Nushell
check_link "$CONFIG_ROOT/nushell/config.nu" "$DST_ROOT/nushell/config.nu"
check_link "$CONFIG_ROOT/nushell/env.nu" "$DST_ROOT/nushell/env.nu"
check_link "$CONFIG_ROOT/nushell/modules" "$DST_ROOT/nushell/modules"
check_link "$CONFIG_ROOT/nushell/vendor" "$DST_ROOT/nushell/vendor"

# POSIX shell syntax checks
for script in "$SCRIPT_DIR/install-linux.sh" "$SCRIPT_DIR/verify-linux.sh"; do
    if [ ! -f "$script" ]; then
        fail "missing script: $script"
    elif sh -n "$script"; then
        echo "OK sh -n $script"
    else
        fail "sh -n $script"
    fi
done

# Fish syntax checks (only when fish is available)
check_fish_file() {
    f=$1
    if fish --no-execute "$f"; then
        echo "OK fish --no-execute $f"
    else
        fail "fish --no-execute $f"
    fi
}

if command -v fish >/dev/null 2>&1; then
    [ -e "$CONFIG_ROOT/fish/config.fish" ] && check_fish_file "$CONFIG_ROOT/fish/config.fish"
    for f in "$CONFIG_ROOT"/fish/conf.d/*.fish; do
        [ -e "$f" ] || continue
        check_fish_file "$f"
    done
    for f in "$CONFIG_ROOT"/fish/functions/*.fish; do
        [ -e "$f" ] || continue
        check_fish_file "$f"
    done
else
    echo "SKIP fish syntax checks (fish not installed)"
fi

if [ "$failures" -ne 0 ]; then
    echo "verify-linux: $failures check(s) failed" >&2
    exit 1
fi

echo "verify-linux: all checks passed"
