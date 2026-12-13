#!/bin/zsh
set -e
cd "${0:A:h}"
for engine in .tools/godot /Applications/Godot.app/Contents/MacOS/Godot "${commands[godot]:-}"; do
  if [[ -x "$engine" && -f "$engine" ]]; then
    if [[ ! -f .godot/global_script_class_cache.cfg || ! -f assets/pixel/keep.png.import ]]; then
      "$engine" --headless --import
    fi
    exec "$engine" --path .
  fi
done
echo "Install Godot 4.8 in Applications and try again."
exit 1
