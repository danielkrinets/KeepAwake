# dmgbuild settings: the classic "drag the app to Applications" window.
import os.path

app = defines["app"]
here = defines["here"]

format = "UDZO"
files = [app]
symlinks = {"Applications": "/Applications"}
icon = os.path.join(app, "Contents/Resources/AppIcon.icns")
background = os.path.join(here, "background.png")  # background@2x.png is picked up too
window_rect = ((200, 160), (600, 400))
default_view = "icon-view"
show_toolbar = show_sidebar = show_status_bar = show_tab_view = show_pathbar = False
icon_size = 112
text_size = 13
icon_locations = {"KeepAwake.app": (160, 215), "Applications": (440, 215)}
