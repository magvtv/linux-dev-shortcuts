#!/bin/bash

# Dev Shortcuts Menu
# Author: ZRW
# Description: List the dev-shortcuts commands available on this machine
#
# Usage:
#   shortcuts            Show the menu
#   shortcuts NAME       Run a script that has no command of its own, e.g. shortcuts sysinfo

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

SELF="$(readlink -f "${BASH_SOURCE[0]}")"
REPO_DIR="${SELF%/*/*}"

# what you type|file or command it needs|description
# Lines are hidden when the file or command is missing.
MENU=(
    "update|update|Update the system, snaps and npm packages"
    "termcolor|termcolor|Change terminal colors and opacity"
    "music|music|Play music in the terminal"
    "gc|$HOME/bin/git_smart_commit.sh|Quick git commit with a guided message"
    "gitcommit|$HOME/bin/git_smart_commit.sh|Full guided git commit"
    "gitcheat|$HOME/bin/commit_types_cheatsheet.sh|Commit types cheat sheet"
    "githelp|$HOME/bin/git-alias-help.sh|Git alias cheat sheet"
    "shortcuts sysinfo|$REPO_DIR/system-monitoring/system-info.sh|Show system information"
    "shortcuts skellingtons|$REPO_DIR/hardware-automation/connect-jbl.sh|Connect PH's Skellingtons with bass boost"
    "shortcuts node|$REPO_DIR/project-templates/setup-node-project.sh|Set up a new Node.js project"
)

available() {
    case "$1" in
        /*) [ -f "$1" ] ;;
        *)  command -v "$1" >/dev/null 2>&1 ;;
    esac
}

show_menu() {
    local entry cmd needs desc
    echo -e "${CYAN}=== Dev Shortcuts ===${NC}"
    for entry in "${MENU[@]}"; do
        IFS='|' read -r cmd needs desc <<< "$entry"
        available "$needs" && printf "  ${GREEN}%-22s${NC} %s\n" "$cmd" "$desc"
    done
    echo -e "Type ${GREEN}shortcuts${NC} to see this again."
}

run_shortcut() {
    local name="$1" entry cmd needs desc
    shift
    for entry in "${MENU[@]}"; do
        IFS='|' read -r cmd needs desc <<< "$entry"
        if [ "$cmd" = "shortcuts $name" ] && available "$needs"; then
            exec bash "$needs" "$@"
        fi
    done
    echo -e "${RED}[ERROR]${NC} No shortcut called '$name'." >&2
    show_menu
    return 1
}

if [ $# -eq 0 ]; then show_menu; else run_shortcut "$@"; fi
