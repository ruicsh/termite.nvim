#!/usr/bin/env bash
# Build the throwaway project the demo GIF records against.
#
#   demo/work/project   notes.txt (opened in the editor) and hello.sh
#                       (run inside a termite terminal during the take)
#
# Re-running resets the project, so the recording always starts from the
# same state. Generated, gitignored.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
project="$here/work/project"

rm -rf "$project"
mkdir -p "$project"
cd "$project"

cat > notes.txt <<'EOF'
Termite demo

Stacking floating terminals for Neovim.

Try the keys shown in the corner:
  toggle     open or hide the terminal stack
  create     add another terminal to the stack
  next/prev  move between stacked terminals
  maximize   expand one terminal to fill the side
  editor     jump back to this window
EOF

cat > hello.sh <<'EOF'
#!/usr/bin/env bash
echo "hello from a termite terminal"
EOF
chmod +x hello.sh

echo "demo project ready: $project"
