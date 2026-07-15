#!/usr/bin/env bash
# csm installer — usage:
#   Local checkout:  ./install.sh
#   One-liner:       curl -fsSL https://raw.githubusercontent.com/ImadRashid/claude-session-manager/main/install.sh | bash

set -euo pipefail

REPO_RAW="${CSM_REPO_RAW:-https://raw.githubusercontent.com/ImadRashid/claude-session-manager/main}"
INSTALL_DIR="${CSM_INSTALL_DIR:-$HOME/.local/bin}"

mkdir -p "$INSTALL_DIR"

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
if [ -n "$script_dir" ] && [ -f "$script_dir/bin/csm" ]; then
  cp "$script_dir/bin/csm" "$INSTALL_DIR/csm"
else
  curl -fsSL "$REPO_RAW/bin/csm" -o "$INSTALL_DIR/csm"
fi
chmod +x "$INSTALL_DIR/csm"

echo "Installed csm to $INSTALL_DIR/csm"

case ":$PATH:" in
  *":$INSTALL_DIR:"*) ;;
  *)
    echo
    echo "NOTE: $INSTALL_DIR is not on your PATH. Add this to your shell rc:"
    echo "  export PATH=\"$INSTALL_DIR:\$PATH\""
    ;;
esac

echo
echo "Enable per-project account switching by adding this to ~/.zshrc or ~/.bashrc:"
echo '  eval "$(csm shell)"'
echo
echo "Then get started:"
echo "  csm login work        # opens Claude Code — run /login, then exit"
echo "  csm login personal"
echo "  cd ~/some/project && csm use work"
