set -gx EDITOR nano
set -gx VISUAL nano

# --- zoxide ---------------------------------------------------------------
# On some hosts (macOS) conf.d/zoxide.fish already defines the full zoxide
# function set, so only initialise where zoxide is unwired.
if status is-interactive
    command -sq zoxide; and not functions -q __zoxide_z
    and zoxide init fish --cmd cd | source
end

# --- Docker / Podman socket ----------------------------------------------
# Linux uses the per-user systemd runtime dir; macOS has no such path, so
# leave it unset there rather than exporting a path that can't exist.
# Prefer rootless Podman when it is available (podman binary or socket);
# otherwise only point Docker at a socket that actually exists.
if test (uname) = Linux
    set -l podman_sock "/run/user/"(id -u)"/podman/podman.sock"
    if command -sq podman; or test -S $podman_sock
        set -gx CONTAINER_HOST "unix://$podman_sock"
        set -gx DOCKER_HOST "unix://$podman_sock"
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

# --- local binaries ------------------------------------------------------
# `fleet` and friends live here. Prepended so a locally built binary wins over
# anything a package manager installed under the same name.
set -l local_bin "$HOME/.local/bin"
if test -d $local_bin; and not contains $local_bin $PATH
    set -gx PATH $local_bin $PATH
end

# --- mise -----------------------------------------------------------------
set mise_shims "$HOME/.local/share/mise/shims"
if test -d $mise_shims
    if not contains $mise_shims $PATH
        set -gx PATH $mise_shims $PATH
    end
end

# Guarded: conf.d/mise.fish (macOS) already hooks mise on its own.
if command -sq mise; and not functions -q __mise_env_eval
    mise activate fish | source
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
