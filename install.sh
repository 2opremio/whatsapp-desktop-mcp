#!/bin/sh
# Registers this checkout's server.py with Claude Code and Claude Desktop.
# Nothing is downloaded: what runs is exactly the reviewed code in this folder.
#
#   ./install.sh
#
# Options:
#   --audio       also set up voice-note transcription (Homebrew whisper-cpp + a 488 MB model)
#   --uninstall   remove the server from Claude Code and Claude Desktop, and delete its files
#
# Safe to run again: each run replaces the previous registration.

main() {
  set -eu
  SERVER="$(cd "$(dirname "$0")" && pwd)/server.py"
  [ -f "$SERVER" ] || fail "server.py not found next to install.sh"
  PY=/usr/bin/python3
  DESKTOP_CONFIG="$HOME/Library/Application Support/Claude/claude_desktop_config.json"
  MODEL="$HOME/.cache/whisper/ggml-small.bin"
  # Pinned to one revision so the URL and the checksum always describe the same bytes.
  MODEL_URL=https://huggingface.co/ggerganov/whisper.cpp/resolve/5359861c739e955e79d9a303bcbc70fb988958b1/ggml-small.bin
  MODEL_SHA256=1be3a9b2063867b937e64e2ec7483364a79917e157fa98c5d94b5c1fffea987b

  audio=0
  uninstall=0
  for arg in "$@"; do
    case "$arg" in
      --audio) audio=1 ;;
      --uninstall) uninstall=1 ;;
      *) fail "Unknown option: $arg (use --audio or --uninstall)" ;;
    esac
  done

  [ "$(uname -s)" = Darwin ] || fail "This needs macOS: it reads the database of WhatsApp for Mac."

  if [ "$uninstall" = 1 ]; then
    remove_from_claude_code
    desktop_config remove
    rm -rf "$HOME/Library/Caches/whatsapp-desktop-mcp"
    say "Removed. Restart Claude to drop the WhatsApp tools. This folder stays; delete it yourself if you want."
    [ -f "$MODEL" ] && say "The Whisper model stays in $MODEL; delete it if nothing else uses it."
    return
  fi

  xcode-select -p >/dev/null 2>&1 ||
    fail "Python 3 comes with Apple's Command Line Tools, which are missing. Run: xcode-select --install
  Then run this installer again."

  [ "$audio" = 1 ] && setup_audio

  say "Checking that WhatsApp's chats are readable (macOS may ask to allow access: click Allow)"
  "$PY" "$SERVER" --check </dev/null || fail "The check failed; see the message above."

  added=""
  if command -v claude >/dev/null 2>&1; then
    remove_from_claude_code
    claude mcp add --scope user whatsapp -- "$PY" -I "$SERVER" </dev/null >/dev/null
    added="Claude Code (start a new session)"
  fi
  if [ -d "$(dirname "$DESKTOP_CONFIG")" ]; then
    desktop_config add
    added="${added:+$added, }Claude Desktop (quit and reopen it, then click Allow when macOS asks about WhatsApp's data)"
  fi
  [ -n "$added" ] || fail "Found neither Claude Code nor Claude Desktop. Install one, then run this again."

  say "Done. Added to: $added."
  say "Try asking Claude: \"What did I miss in my WhatsApp chats today?\""
}

say() { printf '\033[1m==>\033[0m %s\n' "$1"; }
fail() { printf '\033[31mError:\033[0m %s\n' "$1" >&2; exit 1; }

remove_from_claude_code() {
  if command -v claude >/dev/null 2>&1; then
    claude mcp remove --scope user whatsapp </dev/null >/dev/null 2>&1 || true
  fi
}

# desktop_config add|remove: edit the "whatsapp" entry in Claude Desktop's config, keeping everything else.
desktop_config() {
  [ -f "$DESKTOP_CONFIG" ] || [ "$1" = add ] || return 0
  "$PY" - "$1" "$DESKTOP_CONFIG" "$PY" "$SERVER" <<'PYTHON'
import json, os, shutil, sys
action, path, python, server = sys.argv[1:]
config = {}
if os.path.exists(path) and os.path.getsize(path):
    with open(path) as f:
        config = json.load(f)
    if action == "add" and not os.path.exists(path + ".bak"):  # keep the original, not a previous run's output
        shutil.copy(path, path + ".bak")
servers = config.setdefault("mcpServers", {})
if action == "add":
    servers["whatsapp"] = {"command": python, "args": ["-I", server]}  # -I: ignore PYTHON* env vars and user site-packages
else:
    servers.pop("whatsapp", None)
with open(path, "w") as f:
    json.dump(config, f, indent=2)
    f.write("\n")
PYTHON
}

setup_audio() {
  command -v brew >/dev/null 2>&1 ||
    fail "--audio needs Homebrew (https://brew.sh) to install whisper-cpp. Install it, or run without --audio."
  say "Setting up whisper-cpp (Homebrew)"
  brew list whisper-cpp >/dev/null 2>&1 || brew install whisper-cpp </dev/null
  if [ "$(shasum -a 256 "$MODEL" 2>/dev/null | cut -d' ' -f1)" != "$MODEL_SHA256" ]; then
    say "Downloading the Whisper small model (488 MB) to $MODEL"
    mkdir -p "$(dirname "$MODEL")"
    curl -fL --progress-bar "$MODEL_URL" -o "$MODEL.tmp"
    [ "$(shasum -a 256 "$MODEL.tmp" | cut -d' ' -f1)" = "$MODEL_SHA256" ] ||
      fail "The downloaded model does not match its checksum. Run this again; if it keeps failing, open an issue."
    mv "$MODEL.tmp" "$MODEL"
  fi
}

main "$@"
