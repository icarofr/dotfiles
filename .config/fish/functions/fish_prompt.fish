# Prompt: Catppuccin Macchiato, single line, no plugins.
#
#   petit-bain ~/p/dotfiles main >
#
# Every element carries colour on purpose: an earlier revision used the palette's
# neutrals (overlay0/subtext0) for the host and cwd, which made the prompt read
# grey even though the terminal palette was fine. The host is teal locally and
# brightens to mauve over SSH, so a remote shell is obvious at a glance. Colours
# are truecolor hex, which fish's set_color understands natively - no theme
# plugin, no dependency on the built-in fish_prompt.

function fish_prompt --description 'Catppuccin Macchiato one-line prompt'
    # Capture the previous command's status first: every `set`/`string` below
    # overwrites $status, so reading it later would always see success.
    set -l last_status $status

    # Catppuccin Macchiato. Base hue 232 matches the wallpaper; Mocha's 240 is a
    # touch too violet.
    set -l teal      8bd5ca
    set -l lavender  b7bdf8
    set -l sapphire  7dc4e4
    set -l blue      8aadf4
    set -l red       ed8796
    set -l mauve     c6a0f6
    set -l yellow    eed49f

    set -l parts

    # Host: teal when local, mauve when the session came in over SSH.
    if set -q SSH_CONNECTION
        set -a parts (set_color $mauve)(hostname -s)
    else
        set -a parts (set_color $teal)(hostname -s)
    end

    # Working directory, shortened the way fish abbreviates it (~/p/dotfiles).
    set -a parts (set_color $lavender)(prompt_pwd)

    # Branch plus a single dirty marker, from one git call. Skipped entirely
    # outside a repo, which is the common case in $HOME.
    set -l git (command git status --porcelain=v2 --branch 2>/dev/null)
    if set -q git[1]
        set -l branch (string match -r '^# branch\.head (.+)$' -- $git)
        if set -q branch[2]
            # Detached HEAD reports "(detached)" rather than a name.
            set -a parts (set_color $blue)$branch[2]
        end
        # Any tracked change or untracked file counts as dirty. Line 1 onward
        # after the '# branch.*' header block.
        for line in $git
            switch (string sub -l 1 -- $line)
                case '#' ''
                    continue
                case '*'
                    set -a parts (set_color $yellow)'*'
                    break
            end
        end
    end

    # Arrow: sapphire normally, red if the previous command failed. Branch on the
    # hex value directly -- `$$arrow` would dereference "red" as a variable
    # name and yield nothing.
    set -l arrow $sapphire
    test $last_status -ne 0; and set arrow $red
    set -a parts (set_color $arrow)'><>'

    printf '%s ' (string join ' ' $parts)
    set_color normal
end
