# Records assets/demo.gif. Run `just demo` from the repository root.
#
# This records the real thing in the author's Neovim config: their theme,
# their shell, termite loaded from this working tree, and their termite
# keys (toggle <s-tab>, next/prev <c-j>/<c-k>, editor <c-e>, plus the
# defaults maximize <c-z>, normal mode <c-[>, close q). Create is typed
# as `:Termite create` below because VHS cannot send the recording
# config's <c-s-=>. It needs that config with termite installed; it is
# not a portable sandbox. `demo/run.sh` puts this working tree first on
# the runtimepath, so the recording shows the local code, and loads
# `demo/keycast.lua`, which shows the termite keys being pressed in a
# corner float.
#
# `demo/setup.sh` has rebuilt the throwaway project under demo/work/
# (notes.txt opened in the editor, hello.sh run in a terminal below).
Output assets/demo.gif
Set Shell bash
Set FontFamily "JetBrainsMono Nerd Font"
Set FontSize 15
Set Columns 168
Set Rows 40
Set TypingSpeed 75ms
Set CursorBlink false
Set Framerate 25
Set PlaybackSpeed 1.6
Set Theme "Catppuccin Mocha"

Hide
Type "bash demo/run.sh"
Enter
Sleep 9s
Show

Sleep 400ms
Wait+Screen /Termite demo/
Sleep 2s

# Toggle (<s-tab>): the first terminal opens on the right, in insert mode.
Shift+Tab
Sleep 2s
Type "ls"
Enter
Sleep 1500ms
Type "./hello.sh"
Enter
Sleep 1500ms

# Create a second terminal; the stack reflows, each terminal shrinking.
Ctrl+[
Sleep 1000ms
Type ":Termite create"
Enter
Sleep 2s
Type "sleep 60"
Enter
Sleep 1500ms

# Cycle between the two terminals (<c-j> / <c-k>).
Ctrl+j
Sleep 1500ms
Ctrl+k
Sleep 1500ms

# Maximize the focused terminal, then restore the stack.
Ctrl+z
Sleep 2s
Ctrl+z
Sleep 1500ms

# Back to the editor window (<c-e>), terminals stay visible.
Ctrl+e
Sleep 2s

# Toggle hides the stack; toggle again brings it back.
Shift+Tab
Sleep 1500ms
Shift+Tab
Sleep 2s

# Leave insert mode (<C-[> is termite's normal-mode key in a terminal),
# then q closes the focused terminal.
Ctrl+[
Sleep 1000ms
Type "q"
Sleep 2s
