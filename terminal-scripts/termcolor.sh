#!/bin/bash

# Terminal Color Script (Ptyxis)
# Author: ZRW
# Description: Change the terminal background and text color, with preview and reset
#
# Usage:
#   termcolor                    Interactive menu
#   termcolor list               Show the presets
#   termcolor preset NAME        Save a preset, e.g. termcolor preset ocean
#   termcolor set BG TEXT        Save your own colors, e.g. termcolor set '#1e1e2e' '#cdd6f4'
#   termcolor preview BG TEXT    Try colors in this tab only
#   termcolor opacity 85         Make the background see-through (20-100, 100 is solid)
#   termcolor clear              Undo a preview in this tab
#   termcolor reset              Go back to the theme you had before termcolor
#
# Colors are hex codes (#1e1e2e, 1e1e2e or #fff) or simple names like black and white.

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

print_header()  { echo -e "${CYAN}=== $1 ===${NC}"; }
print_status()  { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error()   { echo -e "${RED}[ERROR]${NC} $1" >&2; }

PALETTE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/org.gnome.Ptyxis/palettes"
STATE_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/termcolor/original-palette"

# name|background|text  (add your own lines here)
PRESETS=(
    "black|#000000|#ffffff"
    "midnight|#1e1e2e|#cdd6f4"
    "ocean|#0b2239|#d6e8f5"
    "forest|#12241a|#d5e8d4"
    "charcoal|#1c1c1f|#ffffff"
    "matrix|#000000|#33ff66"
    "amber|#1a1200|#ffb000"
    "plum|#2b1a33|#f0dff5"
    "paper|#fdf6e3|#3b4a50"
    "white|#ffffff|#1d1d20"
)

# Turn user input into #rrggbb
normalize_color() {
    local c="${1,,}"
    case "$c" in
        black) c=000000 ;;   white) c=ffffff ;;   red) c=cc2222 ;;
        green) c=33ff66 ;;   blue) c=0b2a5b ;;    yellow) c=ffe066 ;;
        orange) c=ffa040 ;;  purple) c=2b1a33 ;;  pink) c=ffb3d1 ;;
        gray|grey) c=2e2e32 ;; navy) c=0b1a33 ;;  cream) c=fdf6e3 ;;
    esac
    c="${c#\#}"
    [[ "$c" =~ ^[0-9a-f]{3}$ ]] && c="${c:0:1}${c:0:1}${c:1:1}${c:1:1}${c:2:1}${c:2:1}"
    if [[ ! "$c" =~ ^[0-9a-f]{6}$ ]]; then
        print_error "'$1' is not a color. Use a hex code like #1e1e2e, or a name like black."
        return 1
    fi
    echo "#$c"
}

# Relative luminance x 10000 (WCAG)
luminance() {
    local h="${1#\#}"
    LC_ALL=C awk -v r=$((16#${h:0:2})) -v g=$((16#${h:2:2})) -v b=$((16#${h:4:2})) '
        function f(c) { c /= 255; return c <= 0.03928 ? c/12.92 : ((c+0.055)/1.055)^2.4 }
        BEGIN { printf "%d", 10000 * (0.2126*f(r) + 0.7152*f(g) + 0.0722*f(b)) }'
}

warn_if_unreadable() {
    local a b t
    a=$(luminance "$1"); b=$(luminance "$2")
    if (( a < b )); then t=$a; a=$b; b=$t; fi
    if (( (a + 500) * 10 < (b + 500) * 45 )); then
        print_warning "These two colors are close together, so text may be hard to read."
    fi
}

preview_colors() { printf '\033]11;%s\007\033]10;%s\007\033]12;%s\007' "$1" "$2" "$2"; }
clear_preview()  { printf '\033]111\007\033]110\007\033]112\007'; }

find_profile() {
    if ! command -v gsettings >/dev/null || ! gsettings list-schemas | grep -qx org.gnome.Ptyxis; then
        print_error "Ptyxis settings not found. Only 'preview' and 'clear' work in other terminals."
        return 1
    fi
    local uuid="${PTYXIS_PROFILE:-$(gsettings get org.gnome.Ptyxis default-profile-uuid | tr -d "'")}"
    if [ -z "$uuid" ]; then
        print_error "No Ptyxis profile found. Open Ptyxis once and try again."
        return 1
    fi
    PROFILE="org.gnome.Ptyxis.Profile:/org/gnome/Ptyxis/Profiles/$uuid/"
}

current_palette() { gsettings get "$PROFILE" palette | sed "s/^'//; s/'\$//"; }

write_face() {
    local bg="$1" fg="$2" i colors
    # Pick command output colors that suit a light or dark background
    if (( $(luminance "$bg") > 1800 )); then
        colors=(1d1d20 c01c28 1b7a4b 8a5a00 12488b a347ba 147a88 6f6f6f 5d5d5d d0312d 1a8048 946200 1f6fc4 a347ba 147a88 3d3d3d)
    else
        colors=(241f31 ed333b 2ec27e f5c211 51a1ff c061cb 0ab9dc c0bfbc 8b8893 ff6b6b 57e389 f8e45c 7ab8ff dc8add 4fd2fd f6f5f4)
    fi
    echo "Background=$bg"
    echo "Foreground=$fg"
    echo "TitlebarBackground=$bg"
    echo "TitlebarForeground=$fg"
    echo "Cursor=$fg"
    for i in "${!colors[@]}"; do echo "Color$i=#${colors[$i]}"; done
}

save_colors() {
    local bg="$1" fg="$2" old id file tmp
    find_profile || return 1
    old=$(current_palette)
    id="termcolor-${bg#\#}-${fg#\#}"
    file="$PALETTE_DIR/$id.palette"

    # Remember the theme from before termcolor, for 'reset'
    if [[ "$old" != termcolor-* ]]; then
        mkdir -p "$(dirname "$STATE_FILE")" && echo "$old" > "$STATE_FILE" || return 1
    fi

    mkdir -p "$PALETTE_DIR" || return 1
    # Build the file elsewhere, then move it in whole: Ptyxis reads new files instantly
    tmp=$(mktemp "$(dirname "$PALETTE_DIR")/termcolor.XXXXXX") || return 1
    {
        echo "[Palette]"; echo "Name=Termcolor $bg $fg"
        echo; echo "[Light]"; write_face "$bg" "$fg"
        echo; echo "[Dark]";  write_face "$bg" "$fg"
    } > "$tmp" && mv -f "$tmp" "$file" || { rm -f "$tmp"; print_error "Could not write $file"; return 1; }

    sleep 1   # give Ptyxis a moment to notice the new theme file
    gsettings set "$PROFILE" palette "$id" || { print_error "Could not save the setting"; return 1; }
    [ -t 1 ] && clear_preview
    print_success "Saved: background $bg, text $fg"
}

reset_colors() {
    find_profile || return 1
    [ -t 1 ] && clear_preview
    gsettings reset "$PROFILE" opacity
    if [[ "$(current_palette)" != termcolor-* ]]; then
        print_status "You're not using termcolor colors, so only the opacity was reset."
        return 0
    fi
    if [ -s "$STATE_FILE" ]; then
        gsettings set "$PROFILE" palette "$(cat "$STATE_FILE")" || return 1
    else
        gsettings reset "$PROFILE" palette || return 1
    fi
    print_success "Back to your previous theme: $(current_palette)"
}

set_opacity() {
    local n="${1%\%}"
    if [[ ! "$n" =~ ^[0-9]{1,3}$ ]] || (( 10#$n < 20 || 10#$n > 100 )); then
        print_error "Opacity must be a number from 20 to 100 (100 is solid)."
        return 1
    fi
    n=$((10#$n))
    find_profile || return 1
    gsettings set "$PROFILE" opacity "$(printf '%d.%02d' $((n / 100)) $((n % 100)))" || return 1
    print_success "Opacity set to $n%"
}

find_preset() {
    local p name
    for p in "${PRESETS[@]}"; do
        IFS='|' read -r name BG FG <<< "$p"
        [ "$name" = "${1,,}" ] && return 0
    done
    print_error "No preset called '$1'. Run 'termcolor list' to see them."
    return 1
}

swatch() {
    local b="${1#\#}" f="${2#\#}"
    printf '\033[48;2;%d;%d;%dm\033[38;2;%d;%d;%dm  Sample text  \033[0m' \
        $((16#${b:0:2})) $((16#${b:2:2})) $((16#${b:4:2})) \
        $((16#${f:0:2})) $((16#${f:2:2})) $((16#${f:4:2}))
}

list_presets() {
    local i name bg fg
    for i in "${!PRESETS[@]}"; do
        IFS='|' read -r name bg fg <<< "${PRESETS[$i]}"
        printf '%2d. %-10s ' "$((i + 1))" "$name"
        swatch "$bg" "$fg"
        echo "  background $bg, text $fg"
    done
}

preview_and_ask() {
    local answer
    preview_colors "$1" "$2"
    warn_if_unreadable "$1" "$2"
    echo "This is a preview of background $1 with text $2."
    read -r -p "Keep these colors? (y/n): " answer || answer=n
    if [[ "${answer,,}" == y* ]]; then
        save_colors "$1" "$2" || clear_preview
    else
        clear_preview
        print_status "Nothing changed."
    fi
}

main_menu() {
    local choice n=${#PRESETS[@]} bg fg name
    trap 'clear_preview; echo; exit 130' INT TERM
    while true; do
        clear
        print_header "ZRW's Terminal Colors"
        list_presets
        echo ""
        echo -e " ${GREEN}c.${NC} Choose my own colors"
        echo -e " ${GREEN}o.${NC} Change background opacity"
        echo -e " ${GREEN}r.${NC} Reset to my previous theme"
        echo -e " ${GREEN}q.${NC} Exit"
        echo ""
        read -r -p "Choose an option: " choice || exit 0
        echo ""
        case "${choice,,}" in
            c)
                read -r -p "Background color (e.g. #1e1e2e or black): " bg
                read -r -p "Text color (e.g. #cdd6f4 or white): " fg
                bg=$(normalize_color "$bg") && fg=$(normalize_color "$fg") && preview_and_ask "$bg" "$fg"
                ;;
            o)
                read -r -p "Opacity, 20-100 (100 is solid): " choice
                set_opacity "$choice"
                ;;
            r) reset_colors ;;
            q) exit 0 ;;
            *)
                if [[ "$choice" =~ ^[1-9][0-9]?$ ]] && (( choice <= n )); then
                    IFS='|' read -r name bg fg <<< "${PRESETS[$((choice - 1))]}"
                    preview_and_ask "$bg" "$fg"
                else
                    print_error "Please choose 1-$n, c, o, r or q."
                fi
                ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || exit 0
    done
}

usage() { sed -n '7,17p' "$(readlink -f "${BASH_SOURCE[0]}")" | sed 's/^# \{0,1\}//'; }

need_two_colors() {
    if [ $# -ne 2 ]; then
        print_error "Give a background and a text color. Put quotes around codes that start with #."
        exit 1
    fi
    BG=$(normalize_color "$1") && FG=$(normalize_color "$2") || exit 1
    warn_if_unreadable "$BG" "$FG"
}

case "${1:-}" in
    "")      main_menu ;;
    list)    list_presets ;;
    preset)  find_preset "${2:-}" && save_colors "$BG" "$FG" ;;
    set)     shift; need_two_colors "$@"; save_colors "$BG" "$FG" ;;
    preview) shift; need_two_colors "$@"; preview_colors "$BG" "$FG" ;;
    opacity) set_opacity "${2:-}" ;;
    clear)   clear_preview ;;
    reset)   reset_colors ;;
    -h|--help|help) usage ;;
    *)       usage; exit 1 ;;
esac
