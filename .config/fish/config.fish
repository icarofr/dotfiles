set -gx EDITOR nano
set -gx VISUAL nano

# --- Docker / Podman socket ----------------------------------------------
# Linux uses the per-user systemd runtime dir; macOS has no such path, so
# leave it unset there rather than exporting a path that can't exist.
# Prefer rootless Podman when it is available (podman binary or socket), but
# only redirect DOCKER_HOST to Podman when its socket exists or real docker is
# absent, so a host with rootful docker keeps working.
if test (uname) = Linux
    set -l podman_sock "/run/user/"(id -u)"/podman/podman.sock"
    if command -sq podman; or test -S $podman_sock
        set -gx CONTAINER_HOST "unix://$podman_sock"
        if test -S $podman_sock; or not command -sq docker
            set -gx DOCKER_HOST "unix://$podman_sock"
        end
        if status is-interactive; and not command -sq docker
            alias docker podman
        end
    else if test -S "/run/user/"(id -u)"/docker.sock"
        set -gx DOCKER_HOST unix:///run/user/(id -u)/docker.sock
    end
end

# --- Homebrew -------------------------------------------------------------
# Probe both Linuxbrew (Linux) and Homebrew (macOS) prefixes; first hit wins.
for brew_bin in \
    $HOME/.linuxbrew/bin/brew \
    $HOME/.linuxbrew/Homebrew/bin/brew \
    /home/linuxbrew/.linuxbrew/bin/brew \
    /home/linuxbrew/.linuxbrew/Homebrew/bin/brew \
    /opt/homebrew/bin/brew \
    /usr/local/bin/brew
    if test -x $brew_bin
        eval ($brew_bin shellenv fish)
        break
    end
end

# --- mise -----------------------------------------------------------------
set -l mise_shims "$HOME/.local/share/mise/shims"
if test -d $mise_shims
    fish_add_path -gP -m $mise_shims
end

# --- local binaries ------------------------------------------------------
# `fleet` and friends live here, and mise itself may be installed here. Prepend
# before the mise probe so a ~/.local/bin/mise is found in clean login shells.
set -l local_bin "$HOME/.local/bin"
if test -d $local_bin
    fish_add_path -gP -m $local_bin
end

# Guarded: conf.d/mise.fish (macOS) already hooks mise on its own.
if command -sq mise; and not functions -q __mise_env_eval
    mise activate fish | source
end

# Keep ~/.local/bin first after mise activation, ahead of the mise shims.
if test -d $local_bin
    fish_add_path -gP -m $local_bin
end

# --- zoxide ---------------------------------------------------------------
# On some hosts (macOS) conf.d/zoxide.fish already defines the full zoxide
# function set, so only initialise where zoxide is unwired. Runs after the
# Homebrew/mise/local-bin PATH setup so Linuxbrew's zoxide is found.
if status is-interactive
    command -sq zoxide; and not functions -q __zoxide_z
    and zoxide init fish --cmd cd | source
end

# --- aliases --------------------------------------------------------------
if status is-interactive
    command -sq fastfetch; and begin
        alias fetch fastfetch
        alias neofetch fastfetch
    end
end

# --- host-local overrides ------------------------------------------------
# Optional, untracked per-host file. Ignored when absent.
if test -f "$HOME/.config/fish/local.fish"
    source "$HOME/.config/fish/local.fish"
end
