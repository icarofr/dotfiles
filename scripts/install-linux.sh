#!/bin/sh
# Zero-dependency Linux dotfiles installer for the icarofr dotfiles repo.
#
# Creates the canonical ~/.config symlinks shared by every Linux fleet host.
# Host-local runtime files (fish_variables, fish/local.fish, conf.d/fzf.fish,
# nushell/history.*, containers/, systemd/, beszel/, gh/, mise/, ...) are
# never touched. Parent directories that are symlinks (for example from a
# previous `stow` tree-fold) are unfolded safely so the repo is never written
# through.
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
REPO_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd -P)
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

# POSIX sh has no portable `local`, so every helper uses its own variable
# prefix to avoid clobbering the caller's variables.

is_inside_repo() {
    iir_path=$1
    case "$iir_path" in
        "$REPO_ROOT"|"$REPO_ROOT"/*) return 0 ;;
        *) return 1 ;;
    esac
}

# assert_safe_dst DST
# Hard invariant before any rm/mv/ln on DST: its parent must be a real
# directory (not a symlink) and its resolved parent must not be inside the repo.
assert_safe_dst() {
    asd_dst=$1
    asd_parent=$(dirname -- "$asd_dst")

    if [ -L "$asd_parent" ]; then
        echo "install-linux: refusing to modify $asd_dst: parent is a symlink ($asd_parent)" >&2
        exit 1
    fi

    if [ ! -d "$asd_parent" ]; then
        echo "install-linux: refusing to modify $asd_dst: parent is not a directory ($asd_parent)" >&2
        exit 1
    fi

    asd_real_parent=$(readlink -f -- "$asd_parent")
    if is_inside_repo "$asd_real_parent"; then
        echo "install-linux: refusing to modify $asd_dst: real parent $asd_real_parent is inside repo $REPO_ROOT" >&2
        exit 1
    fi
}

# parent_chain_has_symlink DST
# Returns 0 if any ancestor from DST_ROOT down to DST's parent is a symlink.
parent_chain_has_symlink() {
    pch_dst=$1
    pch_parent=$(dirname -- "$pch_dst")

    if [ -L "$DST_ROOT" ]; then
        return 0
    fi

    case "$pch_parent" in
        "$DST_ROOT") return 1 ;;
        "$DST_ROOT"/*) ;;
        *) return 0 ;;
    esac

    pch_rel=${pch_parent#"$DST_ROOT"}
    pch_cur=$DST_ROOT
    pch_oldifs=$IFS
    IFS=/
    for pch_comp in $pch_rel; do
        [ -n "$pch_comp" ] || continue
        pch_cur="$pch_cur/$pch_comp"
        if [ -L "$pch_cur" ]; then
            IFS=$pch_oldifs
            return 0
        fi
    done
    IFS=$pch_oldifs
    return 1
}

# unfold_symlink_dir DIR
# Replace a symlinked parent directory with a real directory. Symlinks into the
# repo are simply removed (the repo files stay untouched); external symlinks are
# moved to a .bak.<UTC> backup first.
unfold_symlink_dir() {
    usd_dir=$1
    usd_target=$(readlink -f -- "$usd_dir" 2>/dev/null || true)

    if [ "$DRY_RUN" -eq 1 ]; then
        echo "WOULD UNFOLD symlink dir: $usd_dir -> ${usd_target:-<broken>}"
        return 0
    fi

    assert_safe_dst "$usd_dir"

    if is_inside_repo "$usd_target"; then
        rm -f -- "$usd_dir"
        echo "UNFOLD $usd_dir (removed symlink into repo)"
    else
        usd_backup="${usd_dir}.bak.${TS}"
        usd_n=1
        while [ -e "$usd_backup" ] || [ -L "$usd_backup" ]; do
            usd_backup="${usd_dir}.bak.${TS}.${usd_n}"
            usd_n=$((usd_n + 1))
        done
        mv -- "$usd_dir" "$usd_backup"
        echo "BACKUP symlink dir $usd_dir -> $usd_backup"
        echo "UNFOLD $usd_dir (replaced external symlink with real dir)"
    fi

    mkdir -p -- "$usd_dir"
}

# ensure_parent_chain DST
# Unfold any symlinked ancestor under DST_ROOT, then create the real parent
# directory. In dry-run mode it only reports what would be unfolded.
ensure_parent_chain() {
    epc_dst=$1
    epc_parent=$(dirname -- "$epc_dst")

    case "$epc_parent" in
        "$DST_ROOT"|"$DST_ROOT"/*) ;;
        *)
            echo "install-linux: refusing destination outside $DST_ROOT: $epc_dst" >&2
            exit 1
            ;;
    esac

    if [ -L "$DST_ROOT" ]; then
        unfold_symlink_dir "$DST_ROOT"
    fi

    if [ "$DRY_RUN" -eq 0 ]; then
        mkdir -p -- "$DST_ROOT"
    fi

    epc_rel=${epc_parent#"$DST_ROOT"}
    if [ -n "$epc_rel" ]; then
        epc_oldifs=$IFS
        IFS=/
        epc_cur=$DST_ROOT
        for epc_comp in $epc_rel; do
            [ -n "$epc_comp" ] || continue
            epc_cur="$epc_cur/$epc_comp"
            if [ -L "$epc_cur" ]; then
                unfold_symlink_dir "$epc_cur"
            elif [ "$DRY_RUN" -eq 0 ] && [ ! -e "$epc_cur" ]; then
                mkdir -p -- "$epc_cur"
            fi
        done
        IFS=$epc_oldifs
    fi

    if [ "$DRY_RUN" -eq 0 ]; then
        mkdir -p -- "$epc_parent"
    fi
}

# link_path SRC DST
#   - already canonical symlink        -> OK, skip
#   - regular file identical to SRC    -> replace cleanly, no backup
#   - diverged file/dir/wrong symlink  -> back up to DST.bak.<UTC>, then link
link_path() {
    lp_src=$1
    lp_dst=$2

    if [ ! -e "$lp_src" ] && [ ! -L "$lp_src" ]; then
        echo "install-linux: missing repo source: $lp_src" >&2
        exit 1
    fi

    ensure_parent_chain "$lp_dst"
    lp_src_canon=$(readlink -f -- "$lp_src")

    if [ "$DRY_RUN" -eq 1 ]; then
        if parent_chain_has_symlink "$lp_dst"; then
            echo "WOULD LINK: $lp_dst -> $lp_src_canon"
            return 0
        fi

        if [ -L "$lp_dst" ] && [ "$(readlink -f -- "$lp_dst" 2>/dev/null || true)" = "$lp_src_canon" ]; then
            echo "OK (dry-run) $lp_dst -> $lp_src_canon"
        elif [ -f "$lp_src" ] && [ -f "$lp_dst" ] && [ ! -L "$lp_dst" ] && cmp -s -- "$lp_src" "$lp_dst"; then
            echo "WOULD REPLACE identical file with symlink: $lp_dst"
        elif [ -e "$lp_dst" ] || [ -L "$lp_dst" ]; then
            echo "WOULD BACKUP and link: $lp_dst -> $lp_src_canon"
        else
            echo "WOULD LINK: $lp_dst -> $lp_src_canon"
        fi
        return 0
    fi

    if [ -L "$lp_dst" ] && [ "$(readlink -f -- "$lp_dst" 2>/dev/null || true)" = "$lp_src_canon" ]; then
        echo "OK $lp_dst -> $lp_src_canon"
        return 0
    fi

    if [ -f "$lp_src" ] && [ -f "$lp_dst" ] && [ ! -L "$lp_dst" ] && [ ! -d "$lp_dst" ] && cmp -s -- "$lp_src" "$lp_dst"; then
        assert_safe_dst "$lp_dst"
        rm -f -- "$lp_dst"
        ln -s -- "$lp_src_canon" "$lp_dst"
        echo "LINK $lp_dst -> $lp_src_canon (replaced identical file)"
        return 0
    fi

    if [ -e "$lp_dst" ] || [ -L "$lp_dst" ]; then
        assert_safe_dst "$lp_dst"
        lp_backup="${lp_dst}.bak.${TS}"
        lp_n=1
        while [ -e "$lp_backup" ] || [ -L "$lp_backup" ]; do
            lp_backup="${lp_dst}.bak.${TS}.${lp_n}"
            lp_n=$((lp_n + 1))
        done
        mv -- "$lp_dst" "$lp_backup"
        echo "BACKUP $lp_dst -> $lp_backup"
    fi

    # Use plain `ln -s` (not `ln -sfn`) so an existing real directory can never
    # be linked inside; any existing destination was moved above.
    assert_safe_dst "$lp_dst"
    ln -s -- "$lp_src_canon" "$lp_dst"
    echo "LINK $lp_dst -> $lp_src_canon"
}

# prune_stale_links
# Remove dangling symlinks under DST_ROOT that point inside REPO_ROOT (for
# example a leftover ~/.config/starship/starship.toml after that config was
# pruned from the repo), then rmdir the now-empty top-level config directory.
prune_stale_links() {
    if [ ! -d "$DST_ROOT" ] || [ -L "$DST_ROOT" ]; then
        return 0
    fi

    psl_list=$(mktemp "${TMPDIR:-/tmp}/install-linux-prune.XXXXXX")
    find "$DST_ROOT" -type l -print > "$psl_list" 2>/dev/null || true

    while IFS= read -r psl_link; do
        [ -n "$psl_link" ] || continue
        [ -L "$psl_link" ] || continue
        [ ! -e "$psl_link" ] || continue

        psl_target=$(readlink -- "$psl_link" 2>/dev/null || true)
        [ -n "$psl_target" ] || continue
        case "$psl_target" in
            /*) ;;
            *) psl_target=$(dirname -- "$psl_link")/$psl_target ;;
        esac
        psl_canon=$(readlink -m -- "$psl_target" 2>/dev/null || true)
        [ -n "$psl_canon" ] || continue

        if ! is_inside_repo "$psl_canon"; then
            continue
        fi

        if [ "$DRY_RUN" -eq 1 ]; then
            echo "WOULD PRUNE stale symlink: $psl_link -> $psl_canon"
            continue
        fi

        assert_safe_dst "$psl_link"
        rm -f -- "$psl_link"
        echo "PRUNE stale symlink $psl_link -> $psl_canon"

        psl_parent=$(dirname -- "$psl_link")
        case "$psl_parent" in
            "$DST_ROOT"/*)
                psl_rel=${psl_parent#"$DST_ROOT"/}
                case "$psl_rel" in
                    */*) ;;
                    *)
                        if [ -d "$psl_parent" ] && [ ! -L "$psl_parent" ]; then
                            rmdir -- "$psl_parent" 2>/dev/null || true
                        fi
                        ;;
                esac
                ;;
        esac
    done < "$psl_list"

    rm -f -- "$psl_list"
}

# Drop managed symlinks whose repo source no longer exists.
prune_stale_links

# Core configs
link_path "$CONFIG_ROOT/fastfetch/config.jsonc" "$DST_ROOT/fastfetch/config.jsonc"
link_path "$CONFIG_ROOT/fastfetch/fleet.jsonc" "$DST_ROOT/fastfetch/fleet.jsonc"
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
