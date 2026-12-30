# The window of the DMG, for dmgbuild. The values in `defines` come from make.sh.
files = [defines["app"]]
symlinks = {"Applications": "/Applications"}
filesystem = "HFS+"
format = "UDZO"
background = defines["background"]
default_view = "icon-view"
window_rect = ((200, 140), (640, 420))
show_toolbar = show_sidebar = show_status_bar = show_pathbar = show_tab_view = False
arrange_by = None
icon_size = 128
text_size = 13
label_pos = "bottom"
icon_locations = {"Blame.app": (140, 204), "Applications": (500, 204)}
