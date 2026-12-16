#!/usr/bin/env bash

set -e

MARKER="$HOME/.local/state/yad-setup"
if [[ -f "$MARKER" ]]; then
  exit 0
fi

#----------Kiosk lockdown----------#

function restore_keys() {
  gsettings reset org.gnome.desktop.wm.keybindings close
  gsettings reset org.gnome.desktop.session idle-delay
  gsettings reset org.gnome.mutter overlay-key
  gsettings reset org.gnome.desktop.wm.keybindings panel-run-dialog
  gsettings reset org.gnome.desktop.wm.keybindings switch-applications
  gsettings reset org.gnome.desktop.wm.keybindings switch-to-workspace-left
  gsettings reset org.gnome.desktop.wm.keybindings switch-to-workspace-right
}
# Give the shortcuts back however the script ends, even if it fails
trap restore_keys EXIT

gsettings set org.gnome.desktop.wm.keybindings close "[]"
gsettings set org.gnome.desktop.session idle-delay 0
gsettings set org.gnome.mutter overlay-key ''
gsettings set org.gnome.desktop.wm.keybindings panel-run-dialog "[]"
gsettings set org.gnome.desktop.wm.keybindings switch-applications "[]"
gsettings set org.gnome.desktop.wm.keybindings switch-to-workspace-left "[]"
gsettings set org.gnome.desktop.wm.keybindings switch-to-workspace-right "[]"

#----------Establish internet connectivity----------#

if ! ping -c 1 -W 2 1.1.1.1 >/dev/null 2>&1; then
  yad --title="Network Required" \
      --text="<span font='18' weight='bold'>Internet Connection Required</span>\n\n<span font='15'>Please connect to the internet to continue setting up your system.</span>" \
      --text-align=center --borders=20 --on-top --no-buttons --no-escape --undecorated &
  PROMPT_PID=$!
  while ! ping -c 1 -W 2 1.1.1.1 >/dev/null 2>&1; do
    sleep 1
  done
fi

#----------Start progress bar----------#

CSS='
#yad-progress-widget text { font-size: 13pt; margin-bottom: 14px; opacity: 0.8; }
#yad-progress-widget trough, #yad-progress-widget progress { min-height: 12px; border-radius: 6px; }
#yad-progress-widget progress { background: #9141ac; }
'

# yad can't centre content, so size the margins from the screen, using GTK 3 like yad does
read -r W H < <(python3 -c 'import gi; gi.require_version("Gdk", "3.0"); from gi.repository import Gdk; d = Gdk.Display.get_default(); g = (d.get_primary_monitor() or d.get_monitor(0)).get_geometry(); print(g.width, g.height)') || true
if [[ -n "$H" ]]; then
  BAR=$((W * 55 / 100 > 900 ? 900 : W * 55 / 100))
  SIDE=$(((W - BAR) / 2))
  CSS+="
#yad-dialog-label { margin: $((H / 2 - 100))px ${SIDE}px 32px; }
#yad-progress-widget { margin: 0 ${SIDE}px; }
"
else
  echo "yad-setup could not read the screen size, dialog not centred" >&2
fi

# Open a pipe to yad as file descriptor 3, so progress updates can be sent with >&3
exec 3> >(exec yad --progress \
  --title="System Setup" \
  --text="<span font='30' weight='bold'>Setting things up…</span>\n\n<span font='15'>Please wait while applications and settings are installed.</span>" \
  --text-align=center \
  --css="$CSS" \
  --fullscreen \
  --no-buttons \
  --no-escape)
PROGRESS_PID=$!

# Close the network prompt just after the progress window appears, so the desktop never shows in between
if [[ -n "${PROMPT_PID:-}" ]]; then
  (sleep 0.5; kill "$PROMPT_PID" 2>/dev/null || true) &
fi

#----------Install flatpaks----------#

# Each entry is "flatpak-id|name shown while it installs"
FLATPAKS=(
"be.alexandervanhee.gradia|Gradia"
"com.github.PintaProject.Pinta|Pinta"
"com.github.tchx84.Flatseal|Flatseal"
"com.mattjakeman.ExtensionManager|Extension Manager"
"com.spotify.Client|Spotify"
"com.vscodium.codium|VSCodium"
"io.github.flattool.Warehouse|Warehouse"
"io.gitlab.adhami3310.Impression|Impression"
"io.missioncenter.MissionCenter|Mission Center"
"md.obsidian.Obsidian|Obsidian"
"org.gnome.baobab|Disk Usage Analyser"
"org.gnome.Calculator|Calculator"
"org.gnome.Calendar|Calendar"
"org.gnome.Contacts|Contacts"
"org.gnome.Decibels|Audio Player"
"org.gnome.FileRoller|Archive Manager"
"org.gnome.Firmware|Firmware"
"org.gnome.Logs|Logs"
"org.gnome.Loupe|Image Viewer"
"org.gnome.NautilusPreviewer|File Previewer"
"org.gnome.Showtime|Video Player"
"org.gnome.Snapshot|Camera"
"org.gnome.TextEditor|Text Editor"
"org.gnome.Weather|Weather"
"org.gtk.Gtk3theme.adw-gtk3|adw-gtk3 Theme"
"org.gtk.Gtk3theme.adw-gtk3-dark|adw-gtk3 Dark Theme"
"org.mozilla.firefox|Firefox"
"page.tesk.Refine|Refine"
)

for i in "${!FLATPAKS[@]}"; do
  IFS='|' read -r app name <<< "${FLATPAKS[i]}"
  printf '%d\n# Installing %s…\n' "$((i * 90 / ${#FLATPAKS[@]}))" "${name:-$app}" >&3
  # One app failing to install shouldn't stop the rest of the setup
  flatpak install --system -y --or-update flathub "$app" >/dev/null 2>&1 || true
done

#----------Initialise chezmoi----------#

printf '90\n# Applying configurations and developer tools…\n' >&3
chezmoi init --apply https://github.com/jroxendale/dotfiles.git >/dev/null 2>&1 || true

#----------Finish setup----------#

printf '100\n# Setup complete.\n' >&3
sleep 5
touch "$MARKER"

CSS='
#yad-timeout-indicator { margin-bottom: 24px; }
#yad-timeout-indicator trough, #yad-timeout-indicator progress { min-height: 6px; border-radius: 3px; }
#yad-timeout-indicator progress { background: #9141ac; }
buttonbox button { font-size: 13pt; padding: 8px 28px; margin: 0 6px; }
'
if [[ -n "$H" ]]; then
  CSS+="
#yad-dialog-label { margin-top: $((H / 2 - 160))px; }
#yad-timeout-indicator { margin-left: ${SIDE}px; margin-right: ${SIDE}px; }
buttonbox { margin-bottom: $((H / 2 - 180))px; }
"
fi

# Close the progress window just after the final screen appears, so the desktop never shows in between
(sleep 0.5; kill "$PROGRESS_PID" 2>/dev/null || true) &

# yad's exit code is the button pressed, so don't let set -e treat it as a failure
set +e

yad --title="System Setup" \
    --text="<span font='30' weight='bold'>You're all set</span>\n\n<span font='15'>Your personalised OS is ready.</span>\n\n<span font='13'>A session restart is required to activate all extensions.\n\nLogging out automatically in 10 seconds.</span>" \
    --text-align=center \
    --css="$CSS" \
    --button="Log Out:0" --button="Reboot:1" --button="Shut Down:2" \
    --buttons-layout=center \
    --timeout=10 --timeout-indicator=bottom \
    --fullscreen

USER_CHOICE=$?

set -e

exec 3>&-

case $USER_CHOICE in
    1) systemctl reboot ;;
    2) systemctl poweroff ;;
    *) loginctl terminate-user "$USER" ;;
esac
