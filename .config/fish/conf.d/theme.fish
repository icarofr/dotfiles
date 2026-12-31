# Catppuccin Macchiato syntax/highlighting colours for fish.
#
# Sourced from dotfiles so every host shares one palette. Keys use truecolor
# hex (fish's set_color understands them) so the shell matches the terminal palette;
# the pager keeps ANSI names because they read well on the darkened background.
#
# Macchiato rather than Mocha: its base hue (232) is the wallpaper's hue, where
# Mocha's (240) is slightly violet.

set --global fish_color_normal        cad3f5
set --global fish_color_command       8aadf4
set --global fish_color_param         a5adcb
set --global fish_color_keyword       c6a0f6
set --global fish_color_quote         a6da95
set --global fish_color_redirection   8bd5ca --bold
set --global fish_color_end           8bd5ca
set --global fish_color_error         ed8796
set --global fish_color_operator      7dc4e4
set --global fish_color_escape        8bd5ca
set --global fish_color_comment       6e738d --italics
set --global fish_color_autosuggestion 6e738d
set --global fish_color_cwd           a5adcb
set --global fish_color_cwd_root      ed8796
set --global fish_color_valid_path    --underline
set --global fish_color_selection     --background=5b6078 --bold
set --global fish_color_search_match  --background=5b6078
set --global fish_color_history_current --bold
set --global fish_color_host          a5adcb
set --global fish_color_host_remote   c6a0f6
set --global fish_color_status        ed8796
set --global fish_color_user          a5adcb
set --global fish_color_cancel        ed8796 --reverse

# Pager
set --global fish_pager_color_completion          cad3f5
set --global fish_pager_color_description         6e738d --italics
set --global fish_pager_color_prefix              8aadf4 --bold --underline
set --global fish_pager_color_progress            6e738d --background=24273a
set --global fish_pager_color_selected_background --background=363a4f
