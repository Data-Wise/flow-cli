# Email Dispatcher Quick Reference

> All `em` subcommands at a glance. For detailed guides, see linked documentation.
>
> **Version:** v2.0 (flow-cli v7.5.0+) | **Dispatcher:** `lib/dispatchers/email-dispatcher.zsh`
>
> **BREAKING CHANGE (v2.0):** `em send` and `em reply` now show a full preview before sending.
> Use `--force` to bypass and send without the confirmation step.
>
> **Two interfaces, one backend:** `em` (keyboard-driven, fzf, sub-second) and
> [himalaya-mcp](https://github.com/Data-Wise/himalaya-mcp) (conversation-driven, Claude as interface)
> both wrap himalaya CLI. Use `em` for fast terminal ops, himalaya-mcp for AI-assisted analysis.

## Command Taxonomy

```mermaid
mindmap
  root((em<br/>v2.0<br/>38 commands))
    Core Email<br/>5 commands
      inbox
      read
      send
      reply
      forward
    Search & Browse<br/>2 commands
      find
      pick
    AI Features<br/>7 commands
      respond
      classify
      summarize
      ai
      catch
      todo
      event
    Organize<br/>7 commands
      star
      starred
      move
      thread
      snooze
      snoozed
      digest
    Manage<br/>9 commands
      delete
      move
      restore
      flag
      unflag
      todo
      event
      create-folder
      delete-folder
    Quick Info<br/>3 commands
      unread
      dash
      folders
    Utilities<br/>6 commands
      attach
      html
      cache
      calendar
      watch
      version
    Infrastructure<br/>2 commands
      doctor
      help
```

## All Commands at a Glance

| Command | Aliases | Synopsis | Description |
| ------- | ------- | -------- | ----------- |
| **em** | — | `em` | Quick pulse (unread + 10 latest) |
| **em \<N\>** | — | `em 42` | Shorthand: read email by number |
| **em -n N** | — | `em -n 5` | Shorthand: list N emails (= `em inbox N`) |
| **em inbox** | `i` | `em inbox [N] [FOLDER]` | List N recent emails (default: 25) |
| **em read** | `r` | `em read [--html\|--md\|--raw] <ID>` | Read email with smart rendering |
| **em send** | `s` | `em send [--ai] [--prompt P] [--backend B] [to] [subject]` | Compose new email |
| **em reply** | `re` | `em reply <ID> [--no-ai] [--all] [--batch] [--prompt P] [--backend B]` | Reply with optional AI draft |
| **em forward** | `fwd` | `em forward <ID> [--prompt P] [--backend B] [to]` | Forward email with optional AI note |
| **em find** | `f` | `em find <query>` | Search emails (subject, from, body) |
| **em pick** | `p` | `em pick [FOLDER]` | fzf browser with preview & actions |
| **em respond** | `resp` | `em respond [--review] [--dry-run] [-n N] [--folder F] [--clear]` | Batch AI draft generation |
| **em classify** | `cl` | `em classify <ID>` | Classify email (AI) |
| **em summarize** | `sum` | `em summarize <ID>` | One-line summary (AI) |
| **em ai** | — | `em ai [claude\|gemini\|none\|auto\|toggle]` | Runtime AI backend switching |
| **em catch** | `c` | `em catch <ID>` | Capture email as task (AI summary → catch) |
| **em star** | — | `em star <ID>...` | Toggle starred (Flagged) status, multi-ID |
| **em starred** | — | `em starred [FOLDER]` | List starred emails |
| **em thread** | `th` | `em thread <ID>` | Show conversation thread |
| **em snooze** | `snz` | `em snooze <ID> <TIME>` | Snooze email (2h, 1d, tomorrow, monday) |
| **em snoozed** | — | `em snoozed` | List snoozed emails with status |
| **em digest** | `dg` | `em digest [--week] [-n N]` | AI-grouped daily/weekly summary |
| **em unread** | `u` | `em unread [FOLDER]` | Show unread count |
| **em dash** | `d` | `em dash` | Quick dashboard (unread + recent) |
| **em folders** | — | `em folders` | List mail folders |
| **em html** | — | `em html <ID>` | Render HTML email in terminal |
| **em attach** | `a` | `em attach <ID> [OUT_DIR]` | Download all attachments from email |
| **em attach list** | — | `em attach list <ID>` | List attachments (name, type, size) |
| **em attach get** | — | `em attach get <ID> <file> [dir]` | Download a specific named attachment |
| **em cache** | — | `em cache <action>` | Cache operations (stats, prune, clear, warm) |
| **em calendar** | `cal` | `em calendar <ID>` | Parse ICS attachment; optionally add to Apple Calendar |
| **em watch** | `w` | `em watch start\|stop\|status\|log` | IMAP IDLE background watcher [experimental] |
| **em doctor** | `dr` | `em doctor` | Dependency health check |
| **em help** | `h, --help` | `em help` | Show all commands |
| **em delete** | `del, rm` | `em delete <ID> [--folder F] [--query Q] [--pick] [--purge]` | Delete email(s) — move to Trash (`--purge` erases mail already in the trash) |
| **em create-folder** | `cf` | `em create-folder <name>` | Create a new mail folder |
| **em delete-folder** | `df` | `em delete-folder <name>` | Delete folder (type-to-confirm) |
| **em move** | `mv` | `em move <FOLDER> <ID>... [--from F\|--pick\|--recent]` | Move email(s) to folder |
| **em restore** | — | `em restore <ID> [--to F]` | Restore from Trash (default: to INBOX) |
| **em flag** | `fl` | `em flag <ID> [<ID>...]` | Star/flag email(s) |
| **em unflag** | — | `em unflag <ID> [<ID>...]` | Unstar/unflag email(s) |
| **em undo** | — | `em undo` | Undo last star/flag/unflag/move (1-step, 1hr window) |
| **em todo** | `td` | `em todo <ID> [<ID>...]` | Extract action items (AI) → Reminders.app |
| **em event** | `ev` | `em event <ID> [<ID>...]` | Extract calendar events (AI) → Calendar.app |

---

## Configuration

Environment variables (set in shell, `.env`, or `.flow/email.conf`):

| Variable | Default | Type | Description |
| -------- | ------- | ---- | ----------- |
| `FLOW_EMAIL_AI` | `claude` | enum | AI backend: `claude` \| `gemini` \| `none` |
| `FLOW_EMAIL_PAGE_SIZE` | `25` | int | Default inbox list size |
| `FLOW_EMAIL_FOLDER` | `INBOX` | string | Default folder (mailbox name) |
| `FLOW_EMAIL_TRASH_FOLDER` | unset | string | Trash folder (Exchange: `Deleted Items`); unset = ask the mail server |
| `FLOW_EMAIL_AI_TIMEOUT` | `30` | int | AI draft timeout in seconds |
| `FLOW_EMAIL_CACHE_MAX_MB` | `50` | int | Max cache size in MB (0 = no limit) |
| `FLOW_EMAIL_CACHE_WARM` | `false` | bool | Enable background cache warming on `em dash` |
| `FLOW_EMAIL_GEMINI_EXTRA_ARGS` | `-e none` | string | Extra CLI flags for Gemini backend |

Load order: env vars → `.flow/email.conf` (project) → `$FLOW_CONFIG_DIR/email.conf` (global)

---

## Architecture Diagram

```mermaid
graph TD
    A["em dispatcher<br/>v2.0 — 38 commands"] -->|adapter layer| B["himalaya CLI<br/>(email backend)"]
    A -->|cache layer| C["em-cache<br/>(TTL: 1h-24h)"]
    A -->|AI abstraction| D["em-ai<br/>Backend: claude/gemini"]
    A -->|render pipeline| E["em-render<br/>Smart content detection"]
    A -->|manage ops| F["himalaya delete/move/flag/folder"]
    A -->|safety gate| G["em-safety<br/>Preview → y/N/e"]
    A -->|version detect| H["_em_hml_version<br/>Progressive enhancement"]
    A -->|watch| I["em-watch<br/>IMAP IDLE + notifications"]
    D -->|fallback chain| D1["claude"]
    D -->|fallback chain| D2["gemini"]
    E -->|HTML| E1["w3m → lynx → pandoc → bat"]
    E -->|Markdown| E2["glow → bat"]
    E -->|Plain| E3["bat → cat"]
    B -->|OAuth2| B1["email-oauth2-proxy<br/>(for Gmail, etc.)"]
    C -->|cache dir| C1[".flow/email-cache/<br/>summaries, classifications, drafts, schedules"]
```

---

## AI Backends

Three backends available; configured via `$FLOW_EMAIL_AI`:

### Backend: Claude

**Command:** `claude -p "<prompt>" --output-format text`

**Availability Check:**

```bash
command -v claude &>/dev/null && echo "installed" || echo "missing"
```

**Operations:** classify, summarize, draft (reply), schedule

### Backend: Gemini

**Command:** `gemini "<prompt>"`

**Availability Check:**

```bash
command -v gemini &>/dev/null && echo "installed" || echo "missing"
```

**Install:** `pip install google-generativeai`

### Fallback Chain

If configured backend unavailable: `claude` → `gemini` → `none` (timeout gracefully)

### Runtime Switching

Switch AI backends without restarting your shell:

| Command | Action |
| ------- | ------ |
| `em ai` | Show current backend + status |
| `em ai claude` | Switch to Claude |
| `em ai gemini` | Switch to Gemini |
| `em ai none` | Disable AI |
| `em ai auto` | Smart per-op routing |
| `em ai toggle` | Cycle through available backends |

**Status display shows:** Current backend, available backends, timeout, extra args

---

## Render Pipeline

Smart content detection and rendering:

| Content Type | Detection | Render Chain | Fallback |
| ------------ | --------- | ------------ | -------- |
| **HTML** | `<html>`, `<body>`, `<div>`, `<table>`, `<p>` | w3m → lynx → pandoc → bat | raw HTML |
| **Markdown (--md)** | Explicit `--md` flag | pandoc → SafeLink cleanup → glow → bat | plain text |
| **Markdown** | `#`, `**`, `` ` ``, `- [` | glow → bat | plain text |
| **Plain Text** | — | bat --style=plain | cat |

Commands:

- **w3m** (primary): `w3m -dump -T text/html`
- **lynx** (fallback): `lynx -stdin -dump`
- **pandoc** (HTML→Markdown): `pandoc -f html -t markdown` + Outlook noise cleanup
- **pandoc** (HTML→plain): `pandoc -f html -t plain`
- **bat** (syntax highlighting): `bat --style=plain --color=always`
- **glow** (markdown): `glow -` (auto-pager)

The `--md` pipeline runs 7 cleanup stages: pandoc conversion → SafeLinks URL extraction → URL-decode →
Outlook attribute block removal → fenced div stripping → CID/backslash cleanup → blank line collapsing.

---

## Safety Features

### Send Safety Gate (v2.0 — BREAKING CHANGE)

`em send` and `em reply` now show a **full preview** before sending. This is a two-phase flow:

```text
─────────────────────────────────────────────────
  To:      recipient@example.com
  Subject: Re: Quarterly Report
  ─────────────────────────────────────────────
  [email body preview shown here]
─────────────────────────────────────────────────
Send this email? [y/N/e]
  y = send now
  N = discard (default)
  e = open in $EDITOR to revise
```

**Default:** No (requires `y` or `Y` to proceed). Press `e` to edit before sending.

**Bypass:** Use `--force` (or `--yes`) to skip the preview and send immediately:

```bash
em send --force                  # Skip preview, send immediately
em reply 42 --force              # Skip preview for reply
em reply 42 --batch              # Non-interactive batch mode (preview + y/N only)
```

**Applies to:**

- `em send` — preview draft before sending
- `em reply <ID>` — preview reply before sending
- `em forward <ID>` — preview forward before sending
- `em reply <ID> --batch` — preview + `[y/N]` (no editor step)
- `em respond --review` — per-draft confirmation
- Any command with `--prompt` — AI drafts go through preview gate

### Version Detection

`em` automatically detects the installed himalaya version and enables features accordingly:

```bash
# Version-gated features activate based on himalaya CLI version
_em_hml_version          # Returns "X.Y.Z" string
_em_hml_version_gte 3.0  # Returns 0 if himalaya >= 3.0
```

`em doctor` reports the himalaya version and which progressive-enhancement features are active.

---

### Delete Safety Gate

Delete operations require explicit confirmation:

```text
Delete 5 email(s)? [y/N]
```

**Default:** No (requires `y` or `Y` to proceed)

**Applies to:**

- `em delete <ID>` → simple `[y/N]`
- `em delete --folder <F>` → shows subject list + `[y/N]`
- `em delete --query <Q>` → shows matching subjects + `[y/N]`
- `em delete --folder "Trash" --purge [<ID>]` → erases mail already in the trash, after typing `yes`; exits 69 for any other folder

### Draft Preservation

Rejected sends preserve draft for later:

```bash
em respond --review    # Review & send saved drafts
em cache clear         # Clear all cached drafts if needed
```

---

## Shorthands

Quick access patterns built into the dispatcher:

```bash
em 42              # Same as: em read 42
em -n 5            # Same as: em inbox 5
em                 # Same as: em dash (quick pulse)
```

---

## Read Flags

```bash
em read <ID>            # Smart rendering (auto-detect content type)
em read --html <ID>     # Force HTML rendering (w3m/lynx/pandoc)
em read --md <ID>       # Render as clean Markdown via pandoc (strips Outlook noise)
em read --raw <ID>      # Dump raw MIME source (.eml export)
em html <ID>            # Alias for: em read --html <ID>
```

---

## Respond Flags

```bash
em respond              # Full flow: classify → draft → $EDITOR → send
em respond --review     # Review cached drafts (skip classification)
em respond --dry-run    # Classify only (no drafts, no $EDITOR)
em respond -n 50        # Process 50 emails (default: 10)
em respond --folder F   # Process folder F (default: INBOX)
em respond --clear      # Clear AI cache
```

---

## Email Noise Cleanup

Emails are auto-cleaned before display (6 patterns stripped):

| Pattern | Example | Action |
| ------- | ------- | ------ |
| CID image refs | `[cid:image001.png@...]` | Removed |
| Microsoft Safe Links | `https://nam02.safelinks.protection...` | Removed |
| MIME markers | `<#part type=...>` | Removed |
| Angle-bracket URLs | `<https://example.com>` | Removed |
| Mailto inline | `(mailto:user@example.com)` | Removed |
| Quoted lines | `> original text` | Dimmed |

---

## Auto-Prune & Warm

`em dash` and `em inbox` trigger background housekeeping:

- **Auto-prune**: removes expired cache entries (non-blocking)
- **Auto-warm**: pre-classifies + summarizes latest 10 emails (background)

Manual triggers:

```bash
em cache prune          # Remove expired entries only
em cache warm 20        # Pre-warm latest 20 emails
```

---

## fzf Key Bindings (em pick)

Interactive fzf email browser with preview:

| Key | Action | Details |
| --- | ------ | ------- |
| **Enter** | Read email | Default action, shows full content |
| **Ctrl-R** | Reply | Open reply with AI draft |
| **Ctrl-S** | Summarize | Generate 1-line summary (AI) |
| **Ctrl-A** | Archive | Mark as read (folders archives) |
| **Ctrl-D** | Delete | Delete (move to Trash with [y/N] confirm) |
| **Ctrl-T** | Catch | Capture email as task (AI summary → catch) |
| **Ctrl-F** | Star | Toggle starred (Flagged) status |
| **Ctrl-M** | Move | Move to folder (fzf picker) |
| **Ctrl-O** | Todo | Extract action items (AI → Reminders.app) |
| **Ctrl-E** | Event | Extract calendar events (AI → Calendar.app) |
| **Escape** | Exit | Return to shell |

**Header Info:** Folder, unread count, legend

**Indicators (compact):**
- `•` = unread
- `★` = starred (flagged)
- `+` = has attachment

---

## AI Operations & Timeouts

Per-operation timeout configuration (seconds):

| Operation | Default Timeout | Backend Preference | Cache TTL |
| --------- | --------------- | ------------------ | --------- |
| `classify` | 10s | configured backend | 24h |
| `summarize` | 15s | configured backend | 24h |
| `draft` | 30s | configured backend | 1h |
| `schedule` | 15s | configured backend | 24h |
| `todo` | 15s | configured backend | 24h |

**Override:** `FLOW_EMAIL_AI_TIMEOUT=<seconds>` (global for all ops)

---

## Cache System

TTL-based AI result caching (project-local):

### Cache Directory Structure

```text
.flow/email-cache/
  summaries/           (one-line summaries)
  classifications/     (email categories)
  drafts/              (reply drafts)
  schedules/           (extracted dates/times)
  unread/              (unread count)
```

### TTL Defaults

| Operation | TTL | Reason |
| --------- | --- | ------ |
| summaries | 24h | Content rarely changes |
| classifications | 24h | Category is stable |
| drafts | 1h | May need refreshing |
| schedules | 24h | Dates don't change |
| unread | 1m | Count changes often |

### Cache Commands

```bash
em cache stats                  # Show cache size, per-op counts, expired count
em cache prune                  # Remove expired entries only (report count)
em cache clear                  # Clear entire cache (report freed space)
em cache warm [N]               # Pre-warm latest N emails (default: 10, background)
```

### Size Cap (LRU Eviction)

Max cache size: `FLOW_EMAIL_CACHE_MAX_MB=50` (default). When exceeded, oldest files are evicted
first (LRU). Set to `0` to disable size cap.

Eviction runs automatically after every cache write (non-blocking background process).

---

## Quick Examples

### Daily Workflow

```bash
# ─────────────────────────────────────────────────────────────
# Quick pulse check
em                              # Unread count + 10 latest
em 42                           # Shorthand: read email #42
em -n 5                         # Shorthand: list 5 emails

# ─────────────────────────────────────────────────────────────
# Reading & replying
em r 42                         # Read email #42
em r --md 42                    # Clean Markdown via pandoc (great for Outlook)
em r --raw 42                   # Dump raw MIME (.eml)
em re 42                        # Reply with AI draft
em re 42 --no-ai                # Reply without AI
em re 42 --all                  # Reply-all
em re 42 --batch                # Non-interactive (preview+confirm)
em re 42 --prompt "decline, suggest office hours"  # AI draft with instructions
em re 42 --backend agy          # Override AI backend for this reply

# ─────────────────────────────────────────────────────────────
# Composing
em s                            # New email (opens $EDITOR)
em s --ai "Subject here"        # AI draft from subject
em s --prompt "thank Alice for the report"  # AI compose from instructions

# ─────────────────────────────────────────────────────────────
# Forwarding
em fwd 42 colleague@unm.edu    # Forward with optional note
em fwd 42 --prompt "FYI, see the budget section"  # AI forwarding note

# ─────────────────────────────────────────────────────────────
# Browsing & search
em i                            # List recent emails (25)
em i 50                         # List 50 emails
em i 25 "Sent Items"            # List folder
em p                            # fzf browser (interactive)
em f "quarterly report"         # Search emails

# ─────────────────────────────────────────────────────────────
# AI features
em classify 42                  # Classify email (AI)
em sum 42                       # One-line summary (AI)
em respond                      # Batch draft generation
em respond --review             # Review/send cached drafts
em respond --dry-run            # Classify only (no drafts)
em respond -n 50                # Process 50 emails

# AI backend switching
em ai                           # Show current backend
em ai gemini                    # Switch to Gemini
em ai toggle                    # Cycle: claude → gemini → claude
em ai none                      # Disable AI entirely

# Email-to-task capture
em catch 42                     # AI summarize → pipe to catch

# ─────────────────────────────────────────────────────────────
# Organizing
em star 42                      # Toggle star (flagged)
em starred                      # List starred emails
em thread 42                    # Show conversation thread
em snooze 42 2h                 # Snooze for 2 hours
em snooze 42 tomorrow           # Snooze until tomorrow 9am
em snoozed                      # List snoozed emails
em digest                       # AI-grouped today's summary
em digest --week                # Weekly summary
# Email management
em delete 42                    # Move to Trash (with confirm)
em del 42 43 44                 # Batch delete
em delete --folder Spam         # Delete all in folder
em delete --query "newsletter"  # Delete by search
em delete --folder Trash --purge 42  # Erase for good (type yes)
em move Archive 42              # Move to Archive
em mv Archive 10 20 30          # Batch move
em move --pick 42               # fzf folder picker
em move --recent 42             # Quick-pick from last 3 destinations
em restore 42                   # Restore from Trash → INBOX
em flag 42                      # Star/flag email
em unflag 42                    # Remove star
em undo                         # Undo the last star/flag/unflag/move
em todo 42                      # AI → extract action items
em event 42                     # AI → extract calendar events

# ─────────────────────────────────────────────────────────────
# Quick info
em u                            # Show unread count
em d                            # Quick dashboard
em folders                      # List folders
em html 42                      # Render HTML in terminal

# ─────────────────────────────────────────────────────────────
# Attachments (v2.0: enhanced)
em attach 42                    # Download all attachments
em attach 42 ~/Downloads        # Save to specific directory
em attach list 42               # List attachments
em attach get 42 report.pdf     # Download specific file to ~/Downloads
em attach get 42 report.pdf ~/Documents  # Download to custom directory

# ─────────────────────────────────────────────────────────────
# Calendar integration (v2.0: new)
em calendar 42                  # Parse ICS attachment from email
em cal 42                       # Alias: same as em calendar

# ─────────────────────────────────────────────────────────────
# Folder management (v2.0: new)
em create-folder "Team Updates" # Create a new mail folder
em cf "Team Updates"            # Alias
em delete-folder "Old Archive"  # Delete folder (type name to confirm)
em df "Old Archive"             # Alias

# ─────────────────────────────────────────────────────────────
# IMAP watch / notifications (v2.0: experimental)
em watch start                  # Start background IMAP IDLE watcher
em watch stop                   # Stop the background watcher
em watch status                 # Show watcher PID + uptime
em watch log                    # Tail the watcher log
em w start                      # Alias

# ─────────────────────────────────────────────────────────────
# Management
em cache stats                  # Show cache size, TTLs, expired count
em cache prune                  # Remove expired entries only
em cache clear                  # Clear cached AI results
em doctor                       # Check dependencies
em h                            # Show help
```

---

## Doctor Checks

Run `em doctor` for dependency health:

### Required

| Tool | Purpose | Install |
| ---- | ------- | ------- |
| `himalaya` | Email CLI backend | `brew install himalaya` or `cargo install himalaya` |
| `jq` | JSON processing | `brew install jq` |

### Recommended

| Tool | Purpose | Install |
| ---- | ------- | ------- |
| `fzf` | Interactive picker | `brew install fzf` |
| `bat` | Syntax highlighting | `brew install bat` |
| `w3m` | HTML rendering (primary) | `brew install w3m` |
| `lynx` | HTML fallback | `brew install lynx` |
| `pandoc` | HTML to plain (fallback) + `--md` rendering | `brew install pandoc` |
| `glow` | Markdown rendering | `brew install glow` |

### Optional (Infrastructure)

| Tool | Purpose | Install |
| ---- | ------- | ------- |
| `email-oauth2-proxy` | OAuth2 IMAP/SMTP proxy (Gmail, etc.) | `pip install email-oauth2-proxy` |
| `terminal-notifier` | Desktop notifications | `brew install terminal-notifier` |

### Optional (AI)

| Backend | Detection | Install |
| ------- | --------- | ------- |
| Claude | When `FLOW_EMAIL_AI=claude` | `npm install -g @anthropic-ai/claude-code` |
| Gemini | When `FLOW_EMAIL_AI=gemini` | `pip install google-generativeai` |

---

## Email Classifications

AI classification categories (for `em classify`, `em respond`):

| Category | Icon | Color | Actionable | Description |
| -------- | ---- | ----- | ---------- | ----------- |
| `student` | S | blue | yes | Student email: absence, question, grade inquiry, accommodation |
| `colleague` | C | green | yes | Faculty/staff: hiring committee, research, departmental threads |
| `admin-action` | ! | red | yes | Requires YOUR action: accommodation letter, form, review request |
| `scheduling` | @ | cyan | yes | Meeting request, event RSVP, calendar invite, office hours |
| `urgent` | U | red | yes | Deadline today, emergency, escalation, time-sensitive |
| `admin-info` | i | dim | no | FYI only: university blast, mailing list, policy notice |
| `newsletter` | N | dim | no | Professional journal, academic association digest |
| `vendor` | V | dim | no | Commercial marketing, textbook promo, EdTech sales |
| `automated` | A | dim | no | CI/CD, GitHub, system alerts, delivery receipts |

**Non-actionable emails skipped by `em respond`:** admin-info, newsletter, vendor, automated

### Listserv Safety

Emails to mailing lists (`*@LIST.*`, `*-L@*`) are auto-skipped in `em respond` with an `L` icon.
If a listserv email passes classification, a warning banner appears before drafting:

```text
WARNING: This email was sent to a mailing list
  Replying may go to ALL list members. Review carefully.
```

### Discard Detection

When reviewing drafts (`em respond --review`), himalaya's "Discard" action is properly detected.
Discarded drafts are counted as skipped, not as sent replies.

---

## Common Workflows

### New Session — Quick Pulse

```bash
em                              # Unread count + 10 latest
em u                            # How many unread?
em d                            # Full dashboard
```

### Processing Emails

```bash
em p                            # Browse with fzf
# (Enter=read, Ctrl-R=reply, Ctrl-S=summarize, Ctrl-A=archive)
```

### Batch Draft Generation

```bash
em respond                      # Classify → draft → $EDITOR → send (full flow)
em respond --review             # Review cached drafts (skip classification)
em respond --dry-run            # Classify only (see what's actionable)
em respond --clear              # Clear all cached drafts
```

### Replying

```bash
# Interactive (opens $EDITOR)
em re 42                        # AI draft pre-populated
em re 42 --no-ai                # Manual composition
em re 42 --all                  # Reply to all

# Non-interactive (batch, preview + confirm)
em re 42 --batch                # Preview, then [y/N]

# AI-guided with custom instructions
em re 42 --prompt "decline politely"    # Custom AI draft
em re 42 --prompt "be brief" --backend agy  # With backend override
```

### Forwarding

```bash
em fwd 42                       # Forward (opens $EDITOR for note)
em fwd 42 colleague@unm.edu    # Pre-fill recipient
em fwd 42 --prompt "FYI"       # AI forwarding note (no $EDITOR)
```

### Search & Find

```bash
em f "quarterly report"         # Subject/from/body search
em find "from:john"             # Search emails from John
em find "before:2026-01-01"     # IMAP search syntax
```

### HTML Emails

```bash
em r 42                         # Auto-detects HTML, renders smart
em html 42                      # Force HTML rendering
em r --md 42                    # Clean Markdown via pandoc (best for Outlook)
em html 42 | less               # Pipe to pager
```

### Attachments

```bash
em attach 42                    # Download to ~/Downloads
em attach 42 ~/Documents        # Custom directory
```

---

## Dispatcher Configuration Files

### Global Config

**Path:** `$FLOW_CONFIG_DIR/email.conf`

**Example:**

```bash
FLOW_EMAIL_AI=claude
FLOW_EMAIL_PAGE_SIZE=30
FLOW_EMAIL_FOLDER=INBOX
FLOW_EMAIL_TRASH_FOLDER=Trash          # Unset = ask the server
FLOW_EMAIL_AI_TIMEOUT=45
```

### Project Config (Override)

**Path:** `.flow/email.conf` (in project root)

Takes precedence over global config.

### Himalaya Setup

**Required:** Configure email account first

```bash
himalaya account list           # Show configured accounts
himalaya account add            # Add new account (interactive)
```

For Gmail/OAuth2: `email-oauth2-proxy` recommended (see `em doctor`)

---

## Related Commands

### Flow-cli Layer 1

- **`work`** — Start session (integrates with email via `em dash`)
- **`flow doctor`** — Full system health (includes email subsystem)

### Other Dispatchers

- **`g`** — Git (workflows)
- **`tm`** — Terminal manager (email session windows)

### External Tools

- **Himalaya** — Native email CLI (https://github.com/pimalaya/himalaya)
- **Claude Code** — For AI-powered workflows

---

## Architecture Overview

### Layer 1: Dispatcher (`em()`)

Pure ZSH dispatcher. 37 public commands. <10ms response.

### Layer 2: Adapters

- **`em-himalaya.zsh`** — Isolates himalaya CLI specifics; version detection
- **`em-cache.zsh`** — TTL-based AI caching
- **`em-ai.zsh`** — Backend abstraction (claude/gemini), runtime switching, extra_args allowlist
- **`em-render.zsh`** — Content detection + rendering
- **`email-helpers.zsh`** — Two-phase safety gate, draft lifecycle, folder CRUD, calendar, watch

### Layer 3: Infrastructure

- **Himalaya CLI** — IMAP/SMTP backend
- **email-oauth2-proxy** — OAuth2 for Gmail, Outlook, etc.
- **render chain** — w3m, lynx, pandoc, bat, glow
- **terminal-notifier** — Desktop notifications for `em watch` (optional)

---

## Troubleshooting

### Problem: "himalaya not found"

**Solution:**

```bash
brew install himalaya          # macOS (recommended)
cargo install himalaya         # Cross-platform alternative

# Verify
himalaya account list
```

### Problem: "Email ID required"

**Cause:** Missing message ID argument

**Solution:**

```bash
em inbox                        # List emails with IDs
em read 42                      # Use actual ID
```

### Problem: "Cannot connect to mailbox"

**Cause:** Himalaya account not configured

**Solution:**

```bash
himalaya account add           # Add account interactively
himalaya account list          # Verify setup
em doctor                      # Check status
```

### Problem: "AI timed out"

**Cause:** Backend slow or unavailable

**Solution:**

```bash
# Increase timeout
export FLOW_EMAIL_AI_TIMEOUT=60

# Or skip AI
em re 42 --no-ai               # Reply without draft
em respond --clear             # Clear bad drafts
```

### Problem: "No fzf for picker"

**Cause:** `fzf` not installed

**Solution:**

```bash
brew install fzf
em p                           # Try again
```

### Problem: "Unknown backend"

**Cause:** Invalid backend name passed to `em ai`

**Solution:**

```bash
em ai                          # See available backends
em ai claude                   # Use a known backend
```

---

## See Also

### Comprehensive Guides

- [EMAIL-DISPATCHER-GUIDE.md](../guides/EMAIL-DISPATCHER-GUIDE.md) — Complete workflow guide
- [EMAIL-COOKBOOK.md](../guides/EMAIL-COOKBOOK.md) — Practical recipes for common workflows
- [HIMALAYA-SETUP.md](../guides/HIMALAYA-SETUP.md) — Email account configuration
- [HIMALAYA-NVIM-SETUP.md](../guides/HIMALAYA-NVIM-SETUP.md) — Neovim email with AI actions

### Tutorials

- [Tutorial 35: em CLI Email](../tutorials/35-em-cli-email.md) — Core email workflow (20 min)
- [Tutorial 36: Email Management](../tutorials/36-em-delete-actions.md) — Delete, move, flag, extract (20 min)
- [Tutorial 46: em v2.0 Features](../tutorials/46-em-v2-features.md) — Calendar, watch, folders, safety gate (15 min)

### References

- [MASTER-DISPATCHER-GUIDE.md](MASTER-DISPATCHER-GUIDE.md) — All 14 dispatchers
- [MASTER-API-REFERENCE.md](MASTER-API-REFERENCE.md) — Function signatures
- [MASTER-ARCHITECTURE.md](MASTER-ARCHITECTURE.md) — System design

### External

- [Himalaya Documentation](https://pimalaya.org/)
- [email-oauth2-proxy](https://github.com/simonthum/email-oauth2-proxy)

---

**Version:** v2.0 (em dispatcher) — flow-cli v7.5.0+
**Last Updated:** 2026-02-26
**Commands:** 38 total (5 core + 2 search + 5 AI + 7 organize + 9 manage + 3 info + 6 util + 2 infra + 1 help)
**Breaking Change:** `em send` / `em reply` preview before send. Use `--force` to bypass.
