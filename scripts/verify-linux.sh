#!/bin/sh
# Zero-dependency verifier for the Linux fleet dotfiles setup.
#
# Checks that every managed ~/.config symlink exists, is a symlink and resolves
# to the matching file/dir in this repo. Also syntax-checks the Linux scripts
# with `sh -n` and all fish files with `fish --no-execute` when fish is present.
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
REPO_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd -P)
CONFIG_ROOT="$REPO_ROOT/.config"
DST_ROOT="${HOME}/.config"
REPO_ONLY=0
failures=0

usage() {
    cat <<'EOF'
Usage: scripts/verify-linux.sh [--repo-only]

Verify the Linux fleet dotfiles setup.
  --repo-only, -r   Skip ~/.config symlink checks; only check repo scripts/config.
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --repo-only|-r) REPO_ONLY=1 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "verify-linux: unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
    shift
done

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

    src_canon=$(readlink -f -- "$src")

    if [ ! -L "$dst" ]; then
        if [ -e "$dst" ]; then
            fail "not a symlink: $dst (expected -> $src_canon)"
        else
            fail "missing symlink: $dst (expected -> $src_canon)"
        fi
        return 0
    fi

    dst_canon=$(readlink -f -- "$dst" 2>/dev/null || true)
    if [ "$dst_canon" != "$src_canon" ]; then
        fail "wrong symlink target: $dst -> ${dst_canon:-<broken>} (expected $src_canon)"
    else
        echo "OK $dst -> $src_canon"
    fi
}

if [ "$REPO_ONLY" -eq 0 ]; then
    # Core configs
    check_link "$CONFIG_ROOT/fastfetch/config.jsonc" "$DST_ROOT/fastfetch/config.jsonc"
    check_link "$CONFIG_ROOT/fastfetch/fleet.jsonc" "$DST_ROOT/fastfetch/fleet.jsonc"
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

    # Zellij
    check_link "$CONFIG_ROOT/zellij/config.kdl" "$DST_ROOT/zellij/config.kdl"
    check_link "$CONFIG_ROOT/zellij/layouts/compact_top.kdl" "$DST_ROOT/zellij/layouts/compact_top.kdl"

    # Nushell
    check_link "$CONFIG_ROOT/nushell/config.nu" "$DST_ROOT/nushell/config.nu"
    check_link "$CONFIG_ROOT/nushell/env.nu" "$DST_ROOT/nushell/env.nu"
    check_link "$CONFIG_ROOT/nushell/modules" "$DST_ROOT/nushell/modules"
    check_link "$CONFIG_ROOT/nushell/vendor" "$DST_ROOT/nushell/vendor"
else
    echo "SKIP symlink checks (--repo-only)"
fi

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
    fish_list=$(mktemp "${TMPDIR:-/tmp}/verify-linux-fish.XXXXXX")
    trap 'rm -f -- "$fish_list"' 0 1 2 15
    find "$CONFIG_ROOT/fish" -type f -name '*.fish' | sort > "$fish_list"
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        check_fish_file "$f"
    done < "$fish_list"
else
    echo "SKIP fish syntax checks (fish not installed)"
fi

if [ "$failures" -ne 0 ]; then
    echo "verify-linux: $failures check(s) failed" >&2
    exit 1
fi

echo "verify-linux: all checks passed"
