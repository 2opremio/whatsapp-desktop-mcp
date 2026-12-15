# whatsapp-desktop-mcp

Let Claude read your WhatsApp chats on a Mac. Ask "What did I miss in the family group today?" or "Find the address Ana sent me last month", and Claude reads the answer from your own chat history.

It reads the database that WhatsApp for Mac already keeps on your disk. Nothing to link, no QR code, no extra device on your account.

- **Read-only.** It opens the database in read-only mode and has no way to send, edit or delete messages.
- **Local.** It never talks to WhatsApp's servers. To WhatsApp, your account looks exactly as before: your phone plus the official Mac app.
- **One file, no dependencies.** A single Python script that uses only the standard library. Voice-note transcription is an optional add-on.

## Requirements

- macOS with [WhatsApp for Mac](https://www.whatsapp.com/download), signed in. You see as much history as that app has synced. If you only use WhatsApp Web, install WhatsApp for Mac too: it is free and signs in to the same account (see [Why not WhatsApp Web?](#why-not-whatsapp-web)).
- [Claude Code](https://claude.com/claude-code) or [Claude Desktop](https://claude.ai/download). The installer sets up both if it finds both.
- Permission for Claude to read WhatsApp's data. macOS asks the first time (click **Allow**); see [Troubleshooting](#troubleshooting) if it doesn't.
- Apple's Command Line Tools, which provide `python3`. Most developer Macs already have them. If not, the installer tells you to run `xcode-select --install`.

## Install

Run this in Terminal:

```sh
curl -fsSL https://raw.githubusercontent.com/edsonboldrini/whatsapp-desktop-mcp/main/install.sh | sh
```

The installer downloads `server.py` to `~/.local/share/whatsapp-desktop-mcp/`, checks that it can read your chats, and adds a `whatsapp` server to Claude Code and Claude Desktop. macOS may ask whether Terminal can access data from other apps: click **Allow**.

Then start a new Claude Code session, or quit and reopen Claude Desktop. macOS asks each app separately, so Claude Desktop shows the same prompt the first time it reads your chats.

### Or paste this to Claude Code

```text
Install the WhatsApp MCP server from https://github.com/edsonboldrini/whatsapp-desktop-mcp.
Read its README, then run the install command from the Install section.
If macOS shows a permission prompt, tell me to click Allow and wait for me.
When it finishes, tell me what the installer printed and what I need to restart.
```

## Use

Ask in plain language. Some examples:

- "Summarize my unread WhatsApp chats."
- "What did Maria and I decide about the trip? Check our chat since June."
- "Search my WhatsApp for the Wi-Fi password someone sent."
- "Show me the photos Ana sent in the family group this week."
- "Read the last 50 messages of the Project X group and list the open questions."

Claude picks from five tools:

| Tool | What it does |
| --- | --- |
| `list_chats` | Lists chats, newest first, with type, unread count, and whether they are pinned or archived. |
| `read_chat` | Reads the latest messages of one chat, optionally between two dates. Media appears as `<image #id>`, `<audio #id>` and so on, followed by any caption. |
| `search_messages` | Finds messages whose text or caption contains some text, in all chats or in one. |
| `get_images` | Shows Claude the photos themselves, with sender, time and caption, so you don't have to copy and paste them. |
| `transcribe_audio` | Turns voice notes into text on your Mac. Needs the optional audio setup. |

## Photos

When Claude needs to see a photo, it calls `get_images` with the ids from `<image #id>`. The server scales each photo down to at most 1568 px with `sips`, which ships with macOS, and sends it with its caption. As with voice notes, WhatsApp for Mac does not download every photo; open one once in WhatsApp if Claude reports it as not downloaded.

## Voice notes (optional)

Voice notes show up as `<audio #id>`. To let Claude transcribe them, run the installer with `--audio`:

```sh
curl -fsSL https://raw.githubusercontent.com/edsonboldrini/whatsapp-desktop-mcp/main/install.sh | sh -s -- --audio
```

This needs [Homebrew](https://brew.sh). It installs `whisper-cpp` and downloads the Whisper small model (488 MB) to `~/.cache/whisper/`. Transcription runs on your Mac; the audio never leaves it. On an Apple Silicon Mac a one-minute voice note takes a few seconds. The first one takes longer while the model loads.

WhatsApp for Mac does not download every voice note. If Claude reports one as not downloaded, play it once in WhatsApp, then ask again.

## Privacy

The server itself sends nothing anywhere. But whatever Claude reads becomes part of your conversation with Claude, so those messages go to Anthropic like anything else you type. Ask for what you need, not "read all my chats".

Messages in your chats come from other people. A message could contain text that tries to give Claude instructions. Every result tells Claude to treat message text as data, but stay alert when you let Claude act on what it reads.

## Troubleshooting

**"Can't open WhatsApp's database"**: check that WhatsApp for Mac is installed and signed in. If it is, macOS blocked access. Quit and reopen the app that runs Claude (Claude Desktop, or your terminal for Claude Code) and click **Allow** when macOS asks. If macOS never asks, open **System Settings > Privacy & Security > Full Disk Access**, turn it on for that app, and restart it. Full Disk Access lets that app read every file in your account, not only WhatsApp's, so grant it only to an app you trust.

**Claude doesn't show the WhatsApp tools**: start a new Claude Code session, or quit Claude Desktop with ⌘Q and reopen it. In Claude Code, `claude mcp list` should show `whatsapp` as connected.

**Old messages are missing**: the server only sees what WhatsApp for Mac has synced. Leave it open for a while to sync more history.

**Check the install by hand**:

```sh
/usr/bin/python3 ~/.local/share/whatsapp-desktop-mcp/server.py --check
```

## Update and uninstall

To update, run the install command again.

To uninstall:

```sh
curl -fsSL https://raw.githubusercontent.com/edsonboldrini/whatsapp-desktop-mcp/main/install.sh | sh -s -- --uninstall
```

This removes the server from Claude Code and Claude Desktop and deletes its files and cached transcripts. The Whisper model stays in `~/.cache/whisper/`; delete it by hand if nothing else uses it.

## How it works

WhatsApp for Mac stores your chats in a SQLite database at `~/Library/Group Containers/group.net.whatsapp.WhatsApp.shared/ChatStorage.sqlite`. `server.py` is an [MCP](https://modelcontextprotocol.io) server that Claude starts when it needs it. It opens that file in read-only mode and answers Claude's tool calls with text and, for photos, images. It only works with the native WhatsApp for Mac app, not WhatsApp Web.

### ZapFast

If you use ZapFast, pass `source: "zapfast"` to `list_chats`, `read_chat` or `search_messages` to read its archive instead. ZapFast keeps its own copy of your history, which can be newer than WhatsApp for Mac's, and it shows each group sender's phone number. Its archive is encrypted with SQLCipher, so this needs the `sqlcipher` CLI (`brew install sqlcipher`). The key comes from the macOS Keychain: the first time, macOS asks whether `security` may read it, so click Always Allow. The server opens the archive read-only and passes the key on stdin, never on the command line. `get_images` and `transcribe_audio` work only with WhatsApp for Mac.

### Why not WhatsApp Web?

WhatsApp Web keeps your chats inside the browser, and in a form that is much harder to read. They sit in the browser's IndexedDB, where each message is stored as an opaque, encrypted blob rather than as text. Reading them would mean parsing each browser's storage format (Chrome, Arc, Edge and Brave lay it out differently, Safari differs again), recovering the key WhatsApp Web keeps in the browser, and redoing that work every time WhatsApp ships a web update. The alternative, injecting code into an open WhatsApp Web tab, only works while the tab is open and looks like the automation WhatsApp watches for. Installing WhatsApp for Mac takes a few minutes and avoids all of that.

### Stability

The database layout is not a public API. A WhatsApp update could change it and break this server; if that happens, open an issue.

## License

MIT
