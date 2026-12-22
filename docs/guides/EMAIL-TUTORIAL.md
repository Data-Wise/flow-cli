# Getting Started with Email in flow-cli

**The `em` email dispatcher — A 60-minute hands-on guide**

**Last Updated:** 2026-02-18
**Read Time:** 70 minutes hands-on (12 parts)
**Difficulty:** Beginner-friendly

!!! tip "Prefer reading email in Neovim?"
    This tutorial covers the **terminal CLI** (`em` dispatcher).
    For in-editor email with AI actions,
    see the [Neovim Himalaya Tutorial](../tutorials/33-himalaya-email.md).

!!! info "Two interfaces, one backend"
    Both `em` and [himalaya-mcp](https://github.com/Data-Wise/himalaya-mcp) wrap the same himalaya
    CLI but serve different interaction models. `em` is keyboard-driven (fzf, $EDITOR, sub-second),
    while himalaya-mcp is conversation-driven (Claude as the interface). Use `em` for fast terminal
    operations and himalaya-mcp when you want Claude to help compose, triage, or analyze email.

---

## 🎯 What You'll Learn

By the end of this tutorial, you'll be able to:

- Check email from the terminal with instant access
- Read and respond to emails without leaving your workflow
- Use AI to draft professional replies automatically
- Browse emails interactively with fzf
- Batch process actionable emails with AI assistance
- Search and organize your inbox efficiently
- Understand caching for faster AI operations
- Switch AI backends at runtime for speed or quality
- Capture emails as tasks with one command
- Manage emails: delete, move, restore, flag, and extract AI insights

---

## 📖 Tutorial Format

Each part includes:

- 🎯 **Learning Goal** - What you'll accomplish
- 💻 **Commands to Try** - Hands-on examples
- ✅ **Expected Output** - What you should see
- 💡 **What You Learned** - Key takeaways

**Try it now!** prompts appear throughout — follow along!

---

## Part 1: Setup (10 min)

### 🎯 Learning Goal

Install and configure the email stack so `em` commands work.

### Step 1.1: Install himalaya

himalaya is the email CLI backend that `em` uses.

#### Option A: Homebrew (recommended)

```bash
brew install himalaya
```

#### Option B: Cargo

```bash
cargo install himalaya
```

**Verify installation:**

```bash
himalaya --version
```

✅ **Expected:** Version number displayed (v1.0.0 or higher)

### Step 1.2: Configure himalaya

himalaya needs your email account credentials. It supports IMAP/SMTP with OAuth2 for Gmail, Outlook, etc.

**Quick setup:**

```bash
himalaya account add
```

Follow the prompts to configure your email account.

**For detailed setup instructions:**
- Gmail: https://pimalaya.org/himalaya/cli/latest/usage/gmail.html
- Outlook: https://pimalaya.org/himalaya/cli/latest/usage/outlook.html
- IMAP/SMTP: https://pimalaya.org/himalaya/cli/latest/usage/imap-smtp.html

**Test connection:**

```bash
himalaya envelope list --page-size 1
```

✅ **Expected:** One email displayed (or "No messages")

### Step 1.3: Verify em doctor

Now verify flow-cli can access your email:

```bash
em doctor
```

✅ **Expected output:**

```text
em doctor — Email Dependency Check
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  ok  himalaya             himalaya v3.0.0
  ok  jq                   jq-1.7.1
  --- fzf (Interactive picker) brew install fzf
  --- bat (Syntax highlighting) brew install bat
  --- w3m (HTML rendering) brew install w3m
  --- glow (Markdown rendering) brew install glow
  --- email-oauth2-proxy (OAuth2 proxy) brew install email-oauth2-proxy
  ok  claude               AI backend
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
3 passed  4 warnings  0 failed

Config:
  AI backend:  claude
  AI timeout:  30s
  Page size:   25
  Folder:      INBOX
  Config file: (none — using env defaults)
```

**Required tools:** himalaya, jq
**Recommended tools:** fzf, bat, w3m, glow

### Step 1.4: Install optional tools

These enhance the email experience:

```bash
# Interactive email browser
brew install fzf

# Syntax highlighting for email
brew install bat

# HTML email rendering (best)
brew install w3m

# Markdown rendering
brew install glow

# JSON processing (required)
brew install jq

# Pandoc for HTML fallback
brew install pandoc
```

**Run `em doctor` again to verify.**

### 💡 What You Learned

- himalaya is the email CLI backend
- `em doctor` checks all dependencies
- Required: himalaya, jq
- Recommended: fzf, bat, w3m, glow
- AI features require claude or gemini CLI

---

## Part 2: Your First Email Check (5 min)

### 🎯 Learning Goal

See your email status with quick commands.

### Command 1: Quick Pulse

**Try it now!**

```bash
em
```

✅ **Expected output:**

```text
em — quick pulse
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  3 unread

Recent:
  ID       From                 Subject                                   Date
  ────── ────────────────────── ──────────────────────────────────────── ──────────
  42 •+  Alice Johnson        Re: Project proposal review               2026-02-10
  41 •   Bob Smith            Meeting notes from yesterday              2026-02-10
  40     Carol Davis          Weekly update                             2026-02-09
  39     David Lee            [GitHub] PR #123 merged                   2026-02-09
  38 •   Emma Wilson          Question about assignment 2               2026-02-08

Full inbox: em i  Browse: em p  Help: em h
```

**Key indicators:**
- `•` = unread
- `★` = starred (flagged)
- `+` = has attachments
- Yellow/bold = unread, dim = read

### Command 2: Unread Count

**Try it now!**

```bash
em unread
```

✅ **Expected output:**

```text
3 unread in INBOX
```

### Command 3: Full Inbox

**Try it now!**

```bash
em inbox
```

✅ **Expected output:** List of 25 most recent emails (default page size)

**Try it now!**

```bash
em inbox 5
```

✅ **Expected output:** List of 5 most recent emails

### Command 4: Specific Folder

**Try it now!**

```bash
em folders
```

✅ **Expected output:** List of mail folders (INBOX, Sent, Drafts, etc.)

**Try it now!**

```bash
em pick Sent
```

✅ **Expected output:** Interactive browser of Sent folder

### 💡 What You Learned

- `em` alone gives quick pulse (unread + 10 latest)
- `em unread` shows count only
- `em inbox [N]` lists N recent emails (default 25)
- `em folders` lists available folders
- `•` means unread, `★` means starred, `+` means attachments
- Yellow/bold = unread, dim = read

---

## Part 3: Reading Email (5 min)

### 🎯 Learning Goal

Read emails with smart content rendering.

### Command 1: Read an Email (Shorthand)

The fastest way to read an email — just type the number:

**Try it now!**

```bash
em 42
```

This is shorthand for `em read 42`. Both work identically.

**Long form:**

```bash
em read 42
```

✅ **Expected output:**

```text
  Re: Project proposal review
  From: Alice Johnson <alice@example.com>
  Date: 2026-02-10
  ─────────────────────────────────────────────────

Hi,

I reviewed the proposal and have a few questions:

1. What's the timeline for Phase 1?
2. Can we adjust the budget for consulting fees?
3. Who will lead the data collection effort?

Let's discuss on our call tomorrow.

Best,
Alice
```

**Smart rendering:**
- Plain text → displayed with bat (syntax highlighting)
- Markdown → rendered with glow
- HTML → converted to text with w3m/lynx/pandoc

### Command 2: Force HTML Rendering

**Try it now!**

```bash
em read --html 42
```

Or use the shorthand alias:

```bash
em html 42
```

Both are identical — `em html` is just an alias for `em read --html`.

**Short flag:** `-H`

```bash
em read -H 42
```

✅ **Expected output:** HTML email converted to readable text via w3m/lynx/pandoc

**When to use:**
- Email looks garbled in plain text
- You know it's HTML (newsletters, formatted emails)

### Command 3: Clean Markdown Rendering

**Try it now!**

```bash
em read --md 42
```

✅ **Expected output:** Email rendered as clean Markdown with proper headings, links, and formatting.
Outlook noise (SafeLinks, attribute blocks, fenced divs) is stripped automatically.

**Requires:** `pandoc` (`brew install pandoc`)

**When to use:**
- Outlook/Exchange emails with heavy HTML
- Newsletters with tracking links
- Any time you want structured, readable content

**Short flag:**

```bash
em read -M 42
```

### Command 4: Raw MIME Export

**Try it now!**

```bash
em read --raw 42
```

This exports the full `.eml` MIME source — useful for debugging email formatting or archiving.

### Command 5: Download Attachments

**Try it now!**

```bash
em attach 42
```

✅ **Expected output:**

```text
Downloading attachments from email #42...
✓ Attachments saved to: /Users/dt/Downloads
```

**Files saved to:** `~/Downloads` by default

**Custom download directory:**

```bash
em attach 42 ~/Desktop/project-files
```

### 💡 What You Learned

- `em 42` shorthand reads email #42 (same as `em read 42`)
- `em read <ID>` reads an email with smart rendering
- `em read --html <ID>` or `em html <ID>` forces HTML rendering (`-H` short flag)
- `em read --md <ID>` renders as clean Markdown via pandoc (`-M` short flag, Outlook-friendly)
- `em read --raw <ID>` exports full MIME source
- Plain text → bat, Markdown → glow, HTML → w3m
- `em attach <ID>` downloads attachments to ~/Downloads
- Content type is auto-detected
- Email noise (CID refs, safelinks, MIME markers) auto-stripped

---

## Part 4: The fzf Email Browser (5 min)

### 🎯 Learning Goal

Browse and act on emails interactively with keyboard shortcuts.

### Launch the Browser

**Try it now!**

```bash
em pick
```

✅ **Expected output:**

```text
Folder: INBOX  |  Unread: 3
Enter=read  Ctrl-R=reply  Ctrl-S=summarize  Ctrl-T=catch  Ctrl-A=archive  Ctrl-D=delete
• = unread  ★ = starred  + = attachment

  42 •+ Alice Johnson     Re: Project proposal review           2026-02-10
  41 •   Bob Smith         Meeting notes from yesterday          2026-02-10
  40      Carol Davis       Weekly update                         2026-02-09
> 39     David Lee         [GitHub] PR #123 merged               2026-02-09
  38 •   Emma Wilson       Question about assignment 2           2026-02-08

[Preview panel shows selected email →]
```

### Navigation

- **Arrow keys:** Navigate emails
- **Type to filter:** Start typing to search subjects/senders
- **Preview:** Right panel shows email content
- **Tab:** Switch between list and preview

### Actions (Keybindings)

**Try these:**

1. **Enter** — Read the selected email
2. **Ctrl-R** — Reply to selected email (AI draft)
3. **Ctrl-S** — Summarize selected email (AI)
4. **Ctrl-T** — Capture as task (AI summary → `catch`)
5. **Ctrl-A** — Archive (mark read)
6. **Ctrl-D** — Delete (flag as deleted)
7. **Esc** — Exit browser

### Example Workflow

**Try it now!**

1. Launch: `em pick`
2. Type: `alice` (filters to Alice's emails)
3. Press: `Enter` (reads the email)
4. Press: `Ctrl-R` (starts AI reply)

### Browse Specific Folder

**Try it now!**

```bash
em pick Sent
```

✅ **Expected output:** Browser of Sent folder

### 💡 What You Learned

- `em pick` launches interactive email browser
- Type to filter, arrows to navigate
- Enter = read, Ctrl-R = reply, Ctrl-S = summarize
- Ctrl-T = capture as task, Ctrl-A = archive, Ctrl-D = delete
- Preview panel shows email content
- Works with any folder: `em pick Sent`

---

## Part 5: Replying with AI (10 min)

### 🎯 Learning Goal

Generate AI-powered draft replies that open in your editor.

### Basic Reply

**Try it now!**

```bash
em reply 42
```

**What happens (v2.0 — Two-Phase Safety Gate):**

1. AI reads the original email
2. Generates a professional draft reply
3. Opens your `$EDITOR` (nvim/vim/emacs/nano) with the draft
4. You edit, save, and exit
5. **Full preview is shown** (headers + first few lines of body)
6. `[y/N/e]` prompt — press `e` to loop back to editor, `y` to send, Enter to cancel

✅ **Expected output:**

```text
Generating AI draft...
✓ AI draft ready — edit in $EDITOR
```

**In your editor, you'll see:**

```text
To: alice@example.com
Subject: Re: Project proposal review
From: you@example.com

Hi Alice,

Thanks for reviewing the proposal. Here are answers to your questions:

1. Phase 1 timeline: We're targeting 6 weeks starting March 1st.
2. Budget adjustment: Yes, we can reallocate $10k to consulting fees.
3. Data collection lead: Dr. Sarah Chen will lead with support from grad students.

I'm looking forward to our call tomorrow to discuss details.

Best,
[Your Name]
```

**Edit the draft:**
- Revise the AI's suggestions
- Add personal touches
- Fix any errors
- Save and exit when done

**Preview + send confirmation (v2.0):**

```text
─────────────────────────────────────────────────────────
  To:      alice@example.com
  Subject: Re: Project proposal review
  ───────────────────────────────────────────────────────
  Hi Alice,
  Thanks for reviewing the proposal. Here are answers...
─────────────────────────────────────────────────────────

  Send this reply? [y/N/e]
  y = send now   N = cancel, draft saved (default)   e = edit again
```

> **New in v2.0:** The `[y/N/e]` gate replaces the old `[y/N]` prompt. Press `e` to re-open
> your editor if you spot something to fix after the preview. Use `--force` to skip the gate
> entirely (useful for scripts or automation).

### Reply-All

**Try it now!**

```bash
em reply 42 --all
```

✅ **Expected output:** Same as above, but includes all recipients (To + CC)

### Skip AI (Blank Reply)

**Try it now!**

```bash
em reply 42 --no-ai
```

✅ **Expected output:** Editor opens with blank reply template (no AI draft)

**When to use:**
- AI backend unavailable
- You prefer writing from scratch
- Quick one-liner response

### Batch Mode (Non-Interactive)

**Try it now!**

```bash
em reply 42 --batch
```

**What happens:**

1. AI generates draft (no editor)
2. Displays preview
3. Asks for confirmation
4. Sends immediately if confirmed

✅ **Expected output:**

```text
Fetching email #42...
Draft Reply
────────────────────────────────────────────────────────────────
To: alice@example.com
Subject: Re: Project proposal review
---
[Draft content shown...]
────────────────────────────────────────────────────────────────

  Send this reply? [y/N] y
✓ Reply sent
```

**When to use:**
- Batch processing emails
- Quick approvals
- Scripted workflows

### AI Backend Configuration

**Check current backend:**

```bash
echo $FLOW_EMAIL_AI
```

✅ **Expected output:** `claude` (default)

**Change backend:**

```bash
# Use gemini instead
export FLOW_EMAIL_AI=gemini

# Disable AI (always blank drafts)
export FLOW_EMAIL_AI=none
```

**Set timeout:**

```bash
# Default: 30 seconds
export FLOW_EMAIL_AI_TIMEOUT=45
```

### 💡 What You Learned

- `em reply <ID>` generates AI draft → opens in $EDITOR
- AI reads original email and drafts professional response
- Edit draft before sending (always!)
- `--all` includes all recipients (reply-all)
- `--no-ai` skips AI, blank template
- `--batch` non-interactive (preview + confirm + send)
- Safety gate: explicit [y/N] confirmation (default No)
- Configure backend: `$FLOW_EMAIL_AI` (claude|gemini|none)
- Configure timeout: `$FLOW_EMAIL_AI_TIMEOUT` (seconds)

---

## Part 6: Composing New Email (5 min)

### 🎯 Learning Goal

Compose and send new emails from the terminal.

### Basic Compose

**Try it now!**

```bash
em send
```

**What happens:**

1. Prompts for recipient (To:)
2. Prompts for subject
3. Opens $EDITOR with blank email
4. You compose message
5. Confirms before sending

✅ **Expected interaction:**

```text
To: colleague@example.com
Subject: Quick question about project
```

**Editor opens with:**

```text
To: colleague@example.com
Subject: Quick question about project
From: you@example.com

[Compose your message here]
```

**After you save and exit:**

```text
────────────────────────────────────────────────────────────────
[Preview of email shown]
────────────────────────────────────────────────────────────────

  Send this email? [y/N] y
✓ Email sent
```

### Compose with Pre-filled Fields

**Try it now!**

```bash
em send colleague@example.com "Quick question"
```

✅ **Expected output:** Editor opens with To and Subject pre-filled

### Compose with AI Draft (Experimental)

**Try it now!**

```bash
em send colleague@example.com "Project timeline" --ai
```

**What happens:**

1. AI generates draft from subject line
2. Editor opens with AI-drafted message
3. You edit and send

✅ **Expected output:**

```text
Generating AI draft from subject...
✓ AI draft ready — edit in $EDITOR
```

**When to use:**
- You know what to say but want AI to structure it
- Formal business emails
- Template-style messages

### 💡 What You Learned

- `em send` composes new email interactively
- Prompts for To, Subject, then opens $EDITOR
- `em send <to> <subject>` pre-fills fields
- `--ai` flag generates draft from subject
- Safety gate: always confirms before sending [y/N]
- Default is No (must explicitly type 'y')

---

## Part 7: AI Power Features (10 min)

### 🎯 Learning Goal

Use AI to classify, summarize, and batch process emails.

### Classify Email

**Try it now!**

```bash
em classify 42
```

✅ **Expected output:**

```text
  S student
```

**Categories (9 types):**
- **student** — Student email: absence, question, grade inquiry, accommodation
- **colleague** — Faculty/staff: hiring committee, research, departmental threads
- **admin-action** — Requires YOUR action: accommodation letter, form, review request
- **scheduling** — Meeting request, calendar invite, event RSVP, office hours
- **urgent** — Deadline today, emergency, escalation, time-sensitive
- **admin-info** — FYI only: university blast, mailing list, policy notice
- **newsletter** — Professional journal, academic association digest
- **vendor** — Commercial marketing, textbook promo, EdTech sales
- **automated** — CI/CD, GitHub, system alerts, delivery receipts

**Category icons:**
- `S` = student (blue)
- `C` = colleague (green)
- `!` = admin-action (red)
- `@` = scheduling (cyan)
- `U` = urgent (red)
- `i` = admin-info (dim)
- `N` = newsletter (dim)
- `V` = vendor (dim)
- `A` = automated (dim)

### Summarize Email

**Try it now!**

```bash
em summarize 42
```

✅ **Expected output:**

```text
  Summary: Alice asks 3 questions about project proposal timeline and budget
```

**One-line summary focuses on:**
- Who wants what
- By when (if mentioned)
- Core ask or information

### Batch AI Drafts (Respond Command)

**Try it now!**

```bash
em respond
```

**What happens:**

1. Analyzes latest 10 emails (default)
2. Auto-skips listserv emails (e.g., `@LIST.UNM.EDU`) before classification
3. Classifies each email (9 categories)
4. Skips non-actionable (newsletter, automated, admin-info, vendor)
5. For each actionable email: generates AI draft → opens `$EDITOR` → send on save

✅ **Expected output:**

```text
em respond — scanning 10 emails in INBOX
  [1/10] Alice Johnson         C colleague  Re: Project proposal
  [2/10] Bob Smith             C colleague  Re: Meeting notes
  [3/10] Carol Davis           N newsletter — skip
  [4/10] David Lee             A automated — skip
  [5/10] Emma Wilson           S student    Re: Question about assignment

Proceed to draft 3 replies? [Y/n]
```

After pressing Y, your `$EDITOR` opens with the first AI-generated draft.
Edit, save, and close to send — then the next draft opens automatically.

**Adjust count:**

```bash
em respond -n 50
```

**Specific folder:**

```bash
em respond --folder Teaching
```

### Review Cached Drafts

**Try it now!**

```bash
em respond --review
```

**What happens:**

1. Lists emails with cached drafts
2. Asks "Review N cached drafts? [Y/n]"
3. Opens each draft in `$EDITOR` one at a time
4. After each: "Continue to next? [Y/n/q]"

✅ **Expected output:**

```text
Cached drafts available:
  ✓ #42  Alice Johnson  Re: Project proposal re...
  ✓ #38  Emma Wilson    Re: Question about assig...
  ✓ #41  Bob Smith      Re: Meeting notes from y...

Review 3 cached drafts? [Y/n]
```

After pressing Y, your `$EDITOR` opens with the first draft. Edit, save, and close to send — or quit without saving to skip.

### Clear Cached Drafts

**Try it now!**

```bash
em respond --clear
```

✅ **Expected output:**

```text
✓ Email cache cleared (2.5M freed)
```

### AI Backend Selection

**Check available backends:**

```bash
command -v claude && echo "claude available"
command -v gemini && echo "gemini available"
```

**Set preferred backend:**

```bash
export FLOW_EMAIL_AI=gemini
```

**Check current config:**

```bash
em doctor
```

### Dry Run (Preview Only)

Preview which emails are actionable without generating any drafts:

```bash
em respond --dry-run
```

✅ **Expected output:**

```text
em respond — scanning 10 emails in INBOX
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  [1/10] Amy Hathaway              C colleague  Re: zoom links
  [2/10] Yan Lu                    C colleague  Re: Data science hiring
  [3/10] Google Cloud              V vendor — skip
  [4/10] graduation@unm.edu        i admin-info — skip
  [5/10] Newsletter Digest         N newsletter — skip

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  2 actionable  3 skipped  of 5 total
ℹ Dry run — no drafts generated
```

This is the safest way to start — see what the AI thinks before committing to drafts.

### 💡 What You Learned

- `em classify <ID>` categorizes email (9 types)
- `em summarize <ID>` one-line summary (who/what/when)
- `em respond` batch generates AI drafts for actionable emails
- Skips newsletter, automated, admin-info, vendor
- Auto-skips listserv/mailing list emails before classification
- `em respond --dry-run` preview classification without drafts
- `em respond --review` review cached drafts in `$EDITOR` (one at a time)
- `em respond -n N` processes N emails (default: 10)
- `em respond --folder <NAME>` processes a specific folder
- `em respond --clear` clears cached drafts (same as `em cache clear`)
- Canceling a draft at the `[y/N/e]` prompt saves it and counts as skipped, not sent
- AI backend: claude (default) or gemini
- Timeout: 30s default (configure with `$FLOW_EMAIL_AI_TIMEOUT`)

---

## Part 8: Search & Organization (5 min)

### 🎯 Learning Goal

Search emails and browse specific folders.

### Search Emails

**Try it now!**

```bash
em find "quarterly report"
```

✅ **Expected output:**

```text
Searching: quarterly report

  42  Alice Johnson  Q3 quarterly report review  2026-02-10
  35  Bob Smith      Quarterly report draft     2026-01-15
  28  Carol Davis    Re: Quarterly planning     2026-01-10

3 results
```

**Search criteria:**
- Subject line (case-insensitive)
- Sender name
- Sender email address

### List Folders

**Try it now!**

```bash
em folders
```

✅ **Expected output:**

```text
INBOX
Sent
Drafts
Archive
Trash
Teaching
Research
Projects
```

### Browse Specific Folder

**Try it now!**

```bash
em pick Sent
```

✅ **Expected output:** fzf browser of Sent folder

**Try it now!**

```bash
em pick Teaching
```

✅ **Expected output:** fzf browser of Teaching folder

### Dashboard View

**Try it now!**

```bash
em dash
```

✅ **Expected output:** Same as `em` — quick pulse view

**Alias shortcut:**

```bash
em d
```

### 💡 What You Learned

- `em find <query>` searches subject, sender name, sender email
- Case-insensitive search
- `em folders` lists available folders
- `em pick <FOLDER>` browses specific folder
- `em dash` or `em d` shows dashboard
- Search tries server-side IMAP first, falls back to client-side (last 100 emails)

---

## Part 9: Cache & Performance (5 min)

### 🎯 Learning Goal

Understand how caching speeds up AI operations.

### View Cache Stats

**Try it now!**

```bash
em cache stats
```

✅ **Expected output:**

```text
Email Cache
  summaries          12 items  48K   (1 expired)
  classifications    12 items  1.2K
  drafts              3 items  8.5K
  schedules           4 items  2.1K
  Location: .flow/email-cache
```

**Cache types:**
- **summaries** — One-line summaries (TTL: 24h)
- **classifications** — Category tags (TTL: 24h)
- **drafts** — Generated replies (TTL: 1h)
- **schedules** — Extracted dates (TTL: 24h)

### How Caching Works

**First call (no cache):**

```bash
time em summarize 42
```

✅ **Expected:** ~15 seconds (AI query)

**Second call (cached):**

```bash
time em summarize 42
```

✅ **Expected:** ~0.5 seconds (cache hit)

**Why it's fast:**
- Result stored in `.flow/email-cache/summaries/`
- Keyed by message ID (md5 hash)
- Checked before every AI call
- TTL-based expiration

### Cache Location

**Project-local cache:**

```bash
ls .flow/email-cache/
```

✅ **Expected output:**

```text
summaries/
classifications/
drafts/
schedules/
```

**Global cache:**

```bash
ls $FLOW_DATA_DIR/email-cache/
```

### TTL (Time-to-Live)

**Cache lifetimes:**
- Summaries: 24 hours (stable content)
- Classifications: 24 hours (stable content)
- Drafts: 1 hour (might need refresh)
- Schedules: 24 hours

**After TTL expires:**
- Cache entry deleted
- Next call re-queries AI
- Result cached again

### Prune Expired Entries

**Try it now!**

```bash
em cache prune
```

✅ **Expected output:**

```text
✓ Pruned 4 expired cache entries
```

Prune only removes entries past their TTL. Fresh items stay untouched. This is gentler than `em cache clear`.

### Clear Cache

**Try it now!**

```bash
em cache clear
```

✅ **Expected output:**

```text
✓ Email cache cleared (2.5M freed)
```

**When to clear:**
- AI draft quality issues (stale context)
- Disk space concerns
- Testing fresh AI responses

### Cache Size Cap

The cache enforces a maximum size to prevent unbounded growth:

```bash
export FLOW_EMAIL_CACHE_MAX_MB=50   # Default: 50 MB
export FLOW_EMAIL_CACHE_MAX_MB=0    # Disable size cap
```

When exceeded, the oldest files are evicted first (LRU). This runs automatically in the background after every cache write.

### Pre-warm Cache (Background)

**Manually warm cache:**

```bash
em cache warm 20
```

**What happens:**
- Fetches latest 20 emails
- Background-classifies + summarizes
- Runs asynchronously (doesn't block)

**Auto-warm & auto-prune triggers:**
- `em dash` (or plain `em`) → auto-prunes expired entries + conditionally warms latest 10

Auto-warm only runs when `FLOW_EMAIL_CACHE_WARM=true`. These run in the background and don't slow down the command.

### 💡 What You Learned

- `em cache stats` shows cached AI results (with expired count)
- `em cache prune` removes only expired entries
- `em cache clear` deletes all cached results
- Cache stored in `.flow/email-cache/` (project) or `$FLOW_DATA_DIR/` (global)
- TTLs: summaries 24h, classifications 24h, drafts 1h
- Cache hit → <1s, cache miss → ~15s (AI query)
- Size cap: 50MB default (`FLOW_EMAIL_CACHE_MAX_MB`), LRU eviction
- `em cache warm N` pre-warms latest N emails
- Auto-prune on `em dash`; auto-warm when `FLOW_EMAIL_CACHE_WARM=true`
- Cache keys use md5 hash of message ID

---

## Part 10: Workflows & Tips (5 min)

### 🎯 Learning Goal

Learn efficient daily workflows and pro tips.

### Morning Routine

**Try it now!**

```bash
# 1. Quick pulse
em

# 2. Browse and triage
em pick

# 3. Batch generate drafts
em respond

# 4. Review and send drafts
em respond --review
```

**Time:** ~5 minutes
**Result:** Inbox triaged, important emails drafted

### Teaching Workflow

**Scenario:** You teach a class and get lots of student emails.

**Try it now!**

```bash
# 1. See unread count
em unread

# 2. Pick teaching folder (if you have one)
em pick Teaching

# 3. Or search for student emails
em find "assignment"

# 4. Batch process student questions
em respond --count 30

# 5. Review drafts
em respond --review

# 6. Send approved drafts (in fzf: Enter on each)
```

**Time:** ~10 minutes
**Result:** 10-15 student emails answered with consistent, helpful responses

### ADHD Tip: Batch Processing

**Why batch processing helps:**
- Single decision: "draft all actionable emails"
- No context switching between read → think → write
- Review phase separate from drafting phase
- Reduces decision fatigue

**Workflow:**

```bash
# Batch 1: Generate drafts (no decisions)
em respond -n 50

# Break time (5-10 min)

# Batch 2: Review drafts (quick yes/no decisions)
em respond --review
```

### Quick Check Throughout Day

**Try it now!**

```bash
# Just see unread count
em unread

# Quick pulse (unread + 10 latest)
em

# Filter for urgent
em find "urgent"
```

**Time:** ~30 seconds
**Result:** Situational awareness without deep dive

### Search Before Replying

**Scenario:** You think you already answered this question.

**Try it now!**

```bash
# Search Sent folder
em pick Sent

# Type search term in fzf
# (start typing to filter)

# Read previous reply
# (press Enter)

# Copy/paste relevant parts to new reply
```

### Configuration File

**Create project-local config:**

```bash
mkdir -p .flow
cat > .flow/email.conf <<EOF
FLOW_EMAIL_AI=claude
FLOW_EMAIL_AI_TIMEOUT=30
FLOW_EMAIL_PAGE_SIZE=50
FLOW_EMAIL_FOLDER=INBOX
EOF
```

**Create global config:**

```bash
cat > ~/.config/flow/email.conf <<EOF
FLOW_EMAIL_AI=claude
FLOW_EMAIL_AI_TIMEOUT=45
FLOW_EMAIL_PAGE_SIZE=25
EOF
```

**Precedence:** Project config (`.flow/email.conf`) > Global config (`~/.config/flow/email.conf`)
\> Environment variables > Defaults

### Keyboard Shortcuts Summary

**In fzf browser (`em pick`):**
- `↑↓` — Navigate
- `Enter` — Read email
- `Ctrl-R` — Reply (AI draft)
- `Ctrl-S` — Summarize (AI)
- `Ctrl-T` — Capture as task
- `Ctrl-A` — Archive (mark read)
- `Ctrl-D` — Delete (flag)
- `Esc` — Exit

**In draft review (`em respond --review`):**
- Opens `$EDITOR` for each draft sequentially
- Save & close → sends the reply
- Quit without saving → skips that draft
- `Y/n/q` prompts between drafts

### Aliases for Speed

**Add to your `.zshrc`:**

```bash
alias e='em'
alias ei='em inbox'
alias ep='em pick'
alias er='em respond'
alias eu='em unread'
```

### 💡 What You Learned

- Morning routine: `em` → `em pick` → `em respond` → `em respond --review`
- Teaching workflow: batch process student emails
- ADHD tip: batch generate drafts, then review separately
- Quick checks: `em unread` (30s)
- Search before replying: `em pick Sent` + filter
- Config files: `.flow/email.conf` (project) or `~/.config/flow/email.conf` (global)
- Keyboard shortcuts: fzf (Ctrl-R/S/T/A/D), review (sequential `$EDITOR`)
- Aliases for speed: `e`, `ei`, `ep`, `er`, `eu`

---

## Part 11: AI Backend Switching & Email Capture (5 min)

### 🎯 Learning Goal

Switch AI backends at runtime and capture emails as tasks.

### 💻 Try It Now: Check AI Status

```bash
em ai
```

### ✅ Expected Output: AI Status

```text
Email AI Backend

  Current:     claude
  Available:   claude gemini
  Timeout:     30s
  Gemini args: -e none

  Switch: em ai claude | em ai gemini | em ai toggle
```

### 💻 Try It Now: Switch Backends

```bash
# Switch to Gemini (faster for quick tasks)
em ai gemini

# Toggle back
em ai toggle

# Smart per-operation routing (uses best backend for each task)
em ai auto

# Disable AI entirely
em ai none

# Re-enable
em ai claude
```

### 💻 Try It Now: Capture Email as Task

Use `em catch` to turn an email into a quick-capture task:

```bash
# Find an email ID first
em inbox

# Capture it (AI generates one-line summary)
em catch 42
```

### ✅ Expected Output: Catch

```text
✓ Captured: Student absent Friday, requests notes
```

If the `catch` command isn't installed, you'll see the summary for manual capture:

```text
Capture: Email #42: Student absent Friday, requests notes
(catch command not available — copy manually)
```

### 💻 Try It Now: Quick Catch from Picker

```bash
em pick
# Press Ctrl-T on any email to capture it instantly
```

### 💡 What You Learned

- `em ai` shows current backend and available options
- `em ai <backend>` switches instantly (no restart needed)
- `em ai toggle` cycles through available backends
- `em ai auto` enables smart per-operation routing
- `em catch <ID>` (alias: `em c`) turns an email into a task via AI summary
- **Ctrl-T** in `em pick` captures without leaving the browser

---

## Part 12: Email Management (5 min)

### 🎯 Learning Goal

Delete, move, restore, flag, and extract action items from emails.

### Step 12.1: Delete Emails

Move emails to Trash with confirmation:

```bash
em delete 42
```

✅ **Expected:** Confirmation prompt `[y/N]`, then moves to Trash on `y`.

Batch delete multiple:

```bash
em del 42 43 44
```

Delete all emails in a folder:

```bash
em delete --folder Spam
```

✅ **Expected:** Shows subject preview and count, then `[y/N]` confirmation.

### Step 12.2: Move & Restore

Move email to a folder:

```bash
em move Archive 42
```

Restore from Trash:

```bash
em restore 42
```

✅ **Expected:** Email moved from Trash back to INBOX.

### Step 12.3: Flag Emails

Star/flag important emails:

```bash
em flag 42
```

Remove the flag:

```bash
em unflag 42
```

### Step 12.4: Extract Action Items (AI)

Extract actionable tasks from an email:

```bash
em todo 42
```

✅ **Expected:** AI extracts action items, numbered list displayed. If on macOS,
you'll be prompted to add to Reminders.app.

### Step 12.5: Extract Calendar Events (AI)

Pull meeting dates and deadlines from an email:

```bash
em event 42
```

✅ **Expected:** AI extracts events with title, date, time, and location.
If on macOS, you'll be prompted to add to Calendar.app.

### Step 12.6: Interactive Multi-Select

Use the fzf picker with new management keybinds:

```bash
em pick
```

In the picker, try:

- **Tab** — select multiple emails
- **Ctrl-D** — delete selected
- **Ctrl-F** — flag/unflag selected
- **Ctrl-O** — extract action items (AI)
- **Ctrl-E** — extract calendar events (AI)

### Step 12.7: Permanent Delete (Purge)

`em delete --folder "Trash" --purge` erases mail that is already in the trash folder, for good. Add IDs to erase only those. It asks you to type `yes`. From any other folder it exits 69 and tells you to delete first.

```bash
em delete --folder "Trash" --purge 42   # One email
em delete --folder "Trash" --purge      # Everything listed there (up to 500)
```

### 💡 What You Learned

- `em delete` moves to Trash (reversible); `--purge` erases mail already in the trash
- `em move` and `em restore` manage folder organization
- `em flag` / `em unflag` for starring important emails
- `em todo` and `em event` use AI to extract actionable information
- New keybinds in `em pick` for management actions

---

## 🎉 Congratulations

You've completed the email tutorial!

### What You Can Do Now

- ✅ Check email with `em` (quick pulse)
- ✅ Read emails with `em read <ID>`
- ✅ Read Outlook emails as clean Markdown with `em read --md <ID>`
- ✅ Browse interactively with `em pick`
- ✅ Reply with AI drafts (`em reply <ID>`)
- ✅ Compose new emails (`em send`)
- ✅ Classify and summarize (`em classify/summarize`)
- ✅ Batch process with `em respond`
- ✅ Search emails (`em find`)
- ✅ Understand caching (`em cache stats`)
- ✅ Delete, move, restore, and flag emails
- ✅ Extract action items and calendar events with AI
- ✅ Build efficient workflows

---

## 🚀 Next Steps

### Level Up Your Workflow

**Try these advanced features:**

1. **Custom templates** — Create `.flow/email-templates/` with reply templates
2. **Context files** — Add `.flow/email-context.md` for AI to personalize drafts
3. **Folder workflows** — Organize by project/category and use `em pick <FOLDER>`
4. **Batch scripting** — Combine `em respond` with `em respond --review --batch`

### Integration with Other Tools

**Combine with other flow-cli dispatchers:**

```bash
# Start teaching session
teach

# Check teaching emails
em pick Teaching

# Work on grading
teach exam grade

# Update status
win "Answered 10 student emails"
```

### Customize AI Behavior

**Environment variables:**

```bash
# Try gemini instead of claude
export FLOW_EMAIL_AI=gemini

# Increase timeout for complex emails
export FLOW_EMAIL_AI_TIMEOUT=60

# Larger inbox page size
export FLOW_EMAIL_PAGE_SIZE=50
```

### Read the Docs

**See also:**
- `em help` — Full command reference
- `docs/reference/MASTER-DISPATCHER-GUIDE.md` — All dispatchers
- `docs/guides/WORKFLOW-TUTORIAL.md` — Project management workflow

---

## 📚 Command Reference

**Core Commands:**

| Command                | Purpose                          |
| ---------------------- | -------------------------------- |
| `em`                   | Quick pulse (unread + 10 latest) |
| `em inbox [N]`         | List N emails                    |
| `em read <ID>`         | Read email                       |
| `em reply <ID>`        | Reply with AI draft              |
| `em send`              | Compose new email                |
| `em pick [FOLDER]`     | Interactive browser              |

**AI Commands:**

| Command                | Purpose                          |
| ---------------------- | -------------------------------- |
| `em respond`           | Batch AI drafts (full flow)      |
| `em respond --review`  | Review cached drafts in $EDITOR  |
| `em respond --dry-run` | Classify only (no drafts)        |
| `em respond --folder`  | Process specific folder          |
| `em classify <ID>`     | Categorize email                 |
| `em summarize <ID>`    | One-line summary                 |
| `em catch <ID>`        | Capture email as task (AI)       |
| `em ai [backend]`      | Show/switch AI backend           |

**Search & Info:**

| Command                | Purpose                          |
| ---------------------- | -------------------------------- |
| `em find <query>`      | Search emails                    |
| `em unread`            | Show unread count                |
| `em folders`           | List folders                     |
| `em dash`              | Dashboard                        |

**Management:**

| Command                | Purpose                          |
| ---------------------- | -------------------------------- |
| `em delete <ID...>`    | Move to Trash (with confirmation)|
| `em delete --folder "Trash" --purge` | Erase mail already in the trash |
| `em delete --folder`   | Delete all in folder             |
| `em move <FOLDER> <ID>`| Move email to folder             |
| `em restore <ID>`      | Restore from Trash to INBOX      |
| `em flag <ID>`         | Star/flag email                  |
| `em unflag <ID>`       | Remove flag                      |
| `em todo <ID>`         | Extract action items (AI)        |
| `em event <ID>`        | Extract calendar events (AI)     |

**Utilities:**

| Command                | Purpose                          |
| ---------------------- | -------------------------------- |
| `em html <ID>`         | Force HTML rendering             |
| `em read --md <ID>`    | Clean Markdown via pandoc        |
| `em attach <ID>`       | Download attachments             |
| `em cache stats`       | Show cache statistics            |
| `em cache prune`       | Remove expired entries only      |
| `em cache clear`       | Clear entire cache               |
| `em cache warm [N]`    | Pre-warm latest N emails         |
| `em doctor`            | Check dependencies               |

**Shortcuts:**

| Shortcut  | Expands to     |
| --------- | -------------- |
| `em i`    | `em inbox`     |
| `em r`    | `em read`      |
| `em re`   | `em reply`     |
| `em s`    | `em send`      |
| `em p`    | `em pick`      |
| `em f`    | `em find`      |
| `em u`    | `em unread`    |
| `em d`    | `em dash`      |
| `em cl`   | `em classify`  |
| `em sum`  | `em summarize` |
| `em resp` | `em respond`   |
| `em a`    | `em attach`    |
| `em c`    | `em catch`     |
| `em del`  | `em delete`    |
| `em mv`   | `em move`      |
| `em dr`   | `em doctor`    |

---

## ❓ FAQ

**Q: Does em store my email passwords?**
A: No. himalaya handles authentication. `em` just calls himalaya commands.

**Q: What if AI drafts are low quality?**
A: Edit them in $EDITOR before sending. AI provides structure, you add nuance.

**Q: Can I use em without AI?**
A: Yes! Set `export FLOW_EMAIL_AI=none`. All read/send/browse features work.

**Q: What if himalaya times out?**
A: Check your IMAP connection. Some providers (Gmail) require OAuth2 setup.

**Q: How do I handle multiple accounts?**
A: himalaya supports multiple accounts. See: `himalaya account list`

**Q: What's the difference between `em` and `himalaya`?**
A: `em` is a wrapper with AI features, smart rendering, caching, and flow-cli integration. himalaya is the underlying CLI.

**Q: Can I customize AI prompts?**
A: Not yet — the prompt functions are defined in `lib/em-ai.zsh` and would require editing
the source. Custom prompt templates are planned for a future version.

**Q: Can I read email by typing just the number?**
A: Yes! `em 42` is shorthand for `em read 42`. Similarly, `em -n 5` = `em inbox 5`.

**Q: How big can the cache get?**
A: By default, 50 MB max (`FLOW_EMAIL_CACHE_MAX_MB`). Oldest files are evicted (LRU)
when exceeded. Set to `0` to disable the cap.

**Q: Can I auto-prune old cache entries?**
A: Yes — `em dash` auto-prunes expired entries in the background. Manual: `em cache prune`.

**Q: How do I read Outlook emails with clean formatting?**
A: `em read --md <ID>` converts HTML to Markdown via pandoc with a 7-stage Outlook cleanup
pipeline (SafeLinks, attribute blocks, fenced divs, etc.). Requires `pandoc` (`brew install pandoc`).

**Q: How do I read raw MIME source?**
A: `em read --raw <ID>` exports the full `.eml` file. Useful for debugging or archiving.

**Q: What email noise gets cleaned automatically?**
A: Six patterns: CID image refs, Microsoft Safe Links, MIME markers, angle-bracket URLs,
mailto inline links, and quoted lines (dimmed). This runs on all read operations.

**Q: How does `em respond --review` differ from `em respond`?**
A: `em respond` classifies and generates new AI drafts. `em respond --review` skips classification
and only shows emails with cached drafts — perfect for resuming where you left off.

**Q: How do I report bugs?**
A: Open an issue on GitHub: https://github.com/Data-Wise/flow-cli/issues

---

## 🎨 Visual Workflow Map

```text
YOUR EMAIL WORKFLOW
═══════════════════

Morning:
  em              → Quick pulse (unread + 10 latest)
    ↓
  em pick         → Browse & triage
    ↓
  em respond      → Batch AI drafts for actionable
    ↓
  em respond --review → Review & send drafts

During Day:
  em unread       → Quick check (30s)
    ↓
  em find "..."   → Search specific topic
    ↓
  em read <ID>    → Read one email
    ↓
  em reply <ID>   → AI draft → edit → send

Teaching:
  em pick Teaching → Browse student emails
    ↓
  em respond -n 30 → Batch draft 30 emails
    ↓
  em respond --review → Review & send

Research:
  em pick Research → Browse research emails
    ↓
  em find "grant"  → Find grant-related
    ↓
  em reply <ID> --all → Reply-all to team

End of Day:
  em dash         → Final check
    ↓
  win "Answered 15 emails" → Log accomplishment
```

---

## New in v2.0

This section covers the major new features added in em dispatcher v2.0.

### Two-Phase Safety Gate

`em send` and `em reply` now preview before sending. This is a **breaking change** — the
old `[y/N]` prompt is now `[y/N/e]` and always shows a preview first.

```bash
# Old behavior (v1.x)
em reply 42
# → Editor → Send this reply? [y/N]

# New behavior (v2.0)
em reply 42
# → Editor → [preview shown] → Send this reply? [y/N/e]

# Skip the gate (automation / scripting)
em reply 42 --force
```

### Attachment Inspector

```bash
# List all attachments with metadata
em attach list 42
# → #  Name           Type              Size
# → 1  agenda.pdf     application/pdf   142 KB
# → 2  invite.ics     text/calendar     2 KB

# Download a specific file
em attach get 42 agenda.pdf
em attach get 42 agenda.pdf ~/Documents   # Custom directory
```

### Folder Management

```bash
# Create a new mail folder
em create-folder "Project X"
em cf "Project X"    # alias

# Delete a folder (type-to-confirm)
em delete-folder "Old Archive"
em df "Old Archive"  # alias
```

### Calendar from ICS Attachments

```bash
# Parse ICS attachment and display event card
em calendar 42
em cal 42    # alias

# Output:
# Event: Department Meeting
# Date:  Thursday, March 5, 2026
# Time:  2:00 PM – 3:30 PM
# Add to Apple Calendar? [y/N]
```

### IMAP Watch (Background Notifications)

```bash
# Start background IMAP IDLE watcher
em watch start

# Check status
em watch status
# → em watch: running (PID 12345, uptime 2h 14m)

# View activity log
em watch log

# Stop
em watch stop
```

> **Experimental:** `em watch` requires `terminal-notifier` for desktop notifications.
> Run `em doctor` to verify all dependencies.

---

## ✅ Skills Checklist

After this tutorial, you should be able to:

- [ ] Check email with `em` (quick pulse)
- [ ] Read emails with smart rendering
- [ ] Read Outlook emails as clean Markdown (`--md`)
- [ ] Browse interactively with fzf
- [ ] Reply with AI-generated drafts
- [ ] Compose new emails
- [ ] Download attachments
- [ ] Classify and summarize emails (AI)
- [ ] Batch process actionable emails
- [ ] Search emails by subject/sender
- [ ] Browse specific folders
- [ ] Understand cache performance
- [ ] Clear cache when needed
- [ ] Build a morning email routine
- [ ] Batch process student/teaching emails
- [ ] Use keyboard shortcuts in fzf
- [ ] Configure AI backend (claude/gemini)
- [ ] Create project-local config files
- [ ] Delete emails safely (Trash with confirmation)
- [ ] Move and restore emails between folders
- [ ] Flag/unflag important emails
- [ ] Extract action items with AI (`em todo`)
- [ ] Extract calendar events with AI (`em event`)
- [ ] Use new management keybinds in `em pick`
- [ ] Use the v2.0 two-phase safety gate (`[y/N/e]`)
- [ ] Download specific attachments (`em attach get`)
- [ ] Create and delete mail folders
- [ ] Parse ICS calendar attachments with `em calendar`
- [ ] Start and stop the IMAP watch background watcher

---

**Total Time:** ~80 minutes hands-on
**Commands Learned:** 37+ commands
**Workflows Mastered:** 5 (morning, teaching, ADHD batch, quick check, v2.0 features)

**You're now an email power user!** 🎯

---

*Last updated: 2026-02-26*
*flow-cli version: 7.5.0 (em dispatcher v2.0)*
*Tutorial version: 2.0*
