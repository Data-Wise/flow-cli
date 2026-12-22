#!/usr/bin/env zsh
# ══════════════════════════════════════════════════════════════════════════════
# EM - Email Dispatcher (himalaya wrapper)
# ══════════════════════════════════════════════════════════════════════════════
#
# File:         lib/dispatchers/email-dispatcher.zsh
# Version:      1.0 (Full spec — adapter layer + AI + cache)
# Date:         2026-02-10
# Pattern:      command + keyword + options
#
# Usage:        em <action> [args]
#
# Examples:
#   em                  # Quick dashboard
#   em inbox            # List recent emails
#   em read <ID>        # Read email
#   em reply <ID>       # AI-draft reply in $EDITOR
#   em send             # Compose new email
#   em pick             # fzf email browser
#   em respond          # Batch AI draft generation
#   em help             # Show all commands
#
# Backend:      himalaya CLI (https://github.com/pimalaya/himalaya)
# Adapter:      lib/em-himalaya.zsh (isolates CLI specifics)
# AI:           lib/em-ai.zsh (claude / agy / gemini legacy / fallback chain)
# Cache:        lib/em-cache.zsh (TTL-based AI result caching)
# Render:       lib/em-render.zsh (HTML/markdown/plain detection)
# Editor:       $EDITOR (nvim recommended)
#
# ══════════════════════════════════════════════════════════════════════════════

# ═══════════════════════════════════════════════════════════════════
# COLOR DEFINITIONS
# ═══════════════════════════════════════════════════════════════════

if [[ -z "$_C_BOLD" ]]; then
    _C_BOLD='\033[1m'
    _C_DIM='\033[2m'
    _C_NC='\033[0m'
    _C_RED='\033[31m'
    _C_GREEN='\033[32m'
    _C_YELLOW='\033[33m'
    _C_BLUE='\033[34m'
    _C_MAGENTA='\033[35m'
    _C_CYAN='\033[36m'
fi

# ═══════════════════════════════════════════════════════════════════
# CONFIGURATION
# ═══════════════════════════════════════════════════════════════════

: ${FLOW_EMAIL_AI:=claude}              # AI backend: claude | agy | gemini (legacy) | none
: ${FLOW_EMAIL_PAGE_SIZE:=25}           # Default inbox page size
: ${FLOW_EMAIL_FOLDER:=INBOX}           # Default folder
: ${FLOW_EMAIL_TRASH_FOLDER:=}          # Trash folder; empty = ask the mail server
: ${FLOW_EMAIL_AI_TIMEOUT:=30}          # AI draft timeout in seconds

# Load config file overrides (project .flow/email.conf > global)
_em_load_config 2>/dev/null

# ═══════════════════════════════════════════════════════════════════
# V2.0 MODULES — sourced by flow.plugin.zsh (em-ics.zsh, em-watch.zsh)
# ═══════════════════════════════════════════════════════════════════

# ═══════════════════════════════════════════════════════════════════
# MAIN EM() DISPATCHER
# ═══════════════════════════════════════════════════════════════════

em() {
    # No arguments → smart dashboard (quick pulse check)
    if [[ $# -eq 0 ]]; then
        _em_dash
        return
    fi

    # Bare number → read that email (em 42 = em read 42)
    if [[ "$1" =~ ^[0-9]+$ ]]; then
        _em_read "$@"
        return
    fi

    # Top-level flags → route to inbox (em -n 5 = em inbox 5)
    if [[ "$1" == "-n" ]]; then
        shift
        _em_inbox "$@"
        return
    fi

    case "$1" in
        # ─────────────────────────────────────────────────────────────
        # CORE EMAIL OPERATIONS
        # ─────────────────────────────────────────────────────────────
        inbox|i)      shift; _em_inbox "$@" ;;
        read|r)       shift; _em_read "$@" ;;
        send|s)       shift; _em_send "$@" ;;
        reply|re)     shift; _em_reply "$@" ;;
        forward|fwd)  shift; _em_forward "$@" ;;

        # ─────────────────────────────────────────────────────────────
        # SEARCH & BROWSE
        # ─────────────────────────────────────────────────────────────
        find|f)       shift; _em_find "$@" ;;
        pick|p)       shift; _em_pick "$@" ;;

        # ─────────────────────────────────────────────────────────────
        # MANAGE
        # ─────────────────────────────────────────────────────────────
        delete|del|rm) shift; _em_delete "$@" ;;
        move|mv)       shift; _em_move "$@" ;;
        restore)       shift; _em_restore "$@" ;;
        flag|fl)       shift; _em_flag "$@" ;;
        unflag)        shift; _em_unflag "$@" ;;
        undo)          shift; _em_undo "$@" ;;

        # ─────────────────────────────────────────────────────────────
        # FOLDERS
        # ─────────────────────────────────────────────────────────────
        create-folder|cf)  shift; _em_create_folder "$@" ;;
        delete-folder|df)  shift; _em_delete_folder "$@" ;;

        # ─────────────────────────────────────────────────────────────
        # AI FEATURES
        # ─────────────────────────────────────────────────────────────
        respond|resp|repond) shift; _em_respond "$@" ;;
        classify|cl)  shift; _em_classify "$@" ;;
        summarize|sum) shift; _em_summarize "$@" ;;
        catch|c)      shift; _em_catch "$@" ;;
        todo|td)      shift; _em_todo "$@" ;;
        event|ev)     shift; _em_event "$@" ;;
        ai|AI)        shift; _em_ai_cmd "$@" ;;

        # ─────────────────────────────────────────────────────────────
        # ORGANIZE
        # ─────────────────────────────────────────────────────────────
        star)         shift; _em_star "$@" ;;
        starred)      shift; _em_starred "$@" ;;
        thread|th)    shift; _em_thread "$@" ;;
        snooze|snz)   shift; _em_snooze "$@" ;;
        snoozed)      shift; _em_snoozed "$@" ;;
        digest|dg)    shift; _em_digest "$@" ;;

        # ─────────────────────────────────────────────────────────────
        # QUICK INFO
        # ─────────────────────────────────────────────────────────────
        unread|u)     shift; _em_unread "$@" ;;
        dash|d)       shift; _em_dash "$@" ;;
        folders)      shift; _em_folders "$@" ;;

        # ─────────────────────────────────────────────────────────────
        # CALENDAR & WATCH (v2.0)
        # ─────────────────────────────────────────────────────────────
        calendar|cal)  shift; em_calendar "$@" ;;
        watch|w)       shift; em_watch "$@" ;;

        # ─────────────────────────────────────────────────────────────
        # UTILITIES
        # ─────────────────────────────────────────────────────────────
        html)         shift; _em_html "$@" ;;
        attach|a)     shift; _em_attach "$@" ;;
        cache)        shift; _em_cache_cmd "$@" ;;
        doctor|dr)    shift; _em_doctor "$@" ;;

        # ─────────────────────────────────────────────────────────────
        # HELP
        # ─────────────────────────────────────────────────────────────
        help|h|--help|-h) shift; _em_help "$@" ;;

        *)
            _flow_log_error "Unknown command: $1"
            echo "Run ${_C_CYAN}em help${_C_NC} for available commands"
            return 1
            ;;
    esac
}

# ═══════════════════════════════════════════════════════════════════
# HELP SYSTEM
# ═══════════════════════════════════════════════════════════════════

_em_help_topic() {
    # Print just one section of `em help`, for `em help <topic>`.
    # Returns 1 (unhandled) for an unrecognized topic so the caller can
    # fall back to the full help dump.
    local topic="${1:l}"
    case "$topic" in
        inbox|reading)
            echo -e "
${_C_BLUE}📋 INBOX & READING${_C_NC}:
  ${_C_CYAN}em inbox [N]${_C_NC}      List N recent emails (default: ${FLOW_EMAIL_PAGE_SIZE})
  ${_C_CYAN}em read <ID>${_C_NC}      Read email (smart rendering)
  ${_C_CYAN}em read --html <ID>${_C_NC} Read HTML version (w3m/lynx)
  ${_C_CYAN}em read --md <ID>${_C_NC}   Read as clean Markdown (pandoc)
  ${_C_CYAN}em read --raw <ID>${_C_NC}  Dump raw MIME source
  ${_C_CYAN}em unread${_C_NC}         Show unread count
  ${_C_CYAN}em html <ID>${_C_NC}      Render HTML email ${_C_DIM}(alias for read --html)${_C_NC}
"
            ;;
        compose|reply)
            echo -e "
${_C_BLUE}COMPOSE & REPLY${_C_NC}:
  ${_C_CYAN}em send${_C_NC}           Compose new (opens \$EDITOR, preview before send)
  ${_C_CYAN}em send --force${_C_NC}   Compose + send without preview
  ${_C_CYAN}em reply <ID>${_C_NC}     Reply with AI draft (--no-ai, --all, --batch, --force)
  ${_C_CYAN}em forward <ID> [to]${_C_NC} Forward email (--prompt, --backend, --force)
"
            ;;
        organize)
            echo -e "
${_C_BLUE}ORGANIZE${_C_NC}:
  ${_C_CYAN}em star <ID>...${_C_NC}  Toggle starred (flagged) status (per-ID)
  ${_C_CYAN}em starred${_C_NC}       List starred emails
  ${_C_CYAN}em thread <ID>${_C_NC}   Show conversation thread
  ${_C_CYAN}em snooze <ID> <T>${_C_NC} Snooze (2h, 1d, tomorrow, monday)
  ${_C_CYAN}em snoozed${_C_NC}       List snoozed emails
  ${_C_CYAN}em digest${_C_NC}        AI-grouped daily summary (--week)

${_C_DIM}Related: em flag/em unflag are one-way set/clear (batch-capable);${_C_NC}
${_C_DIM}em star is the toggle (also batch-capable) — see 'em help manage'${_C_NC}
"
            ;;
        manage)
            echo -e "
${_C_BLUE}MANAGE${_C_NC}:
  ${_C_CYAN}em delete <ID>${_C_NC}       Delete email (move to Trash)
  ${_C_CYAN}em delete --pick${_C_NC}     Interactive multi-select delete
  ${_C_CYAN}em delete --folder <TRASH> --purge${_C_NC} Erase mail already in the trash
  ${_C_CYAN}em move <FOLDER> <ID>...${_C_NC} Move to folder (multi-ID, --pick for fzf)
  ${_C_CYAN}em restore <ID>${_C_NC}     Restore from Trash to INBOX
  ${_C_CYAN}em flag <ID>...${_C_NC}     One-way: set starred (batch-capable)
  ${_C_CYAN}em unflag <ID>...${_C_NC}   One-way: clear starred (batch-capable)
  ${_C_CYAN}em undo${_C_NC}             Undo the last star/flag/unflag/move (1hr window)
  ${_C_CYAN}em move --recent <ID>...${_C_NC} Pick target from last 3 move destinations
"
            ;;
        safety)
            echo -e "
${_C_MAGENTA}SAFETY${_C_NC}: Three tiers of confirmation, scaled to how reversible the action is:
  ${_C_DIM}1. Reversible (delete)${_C_NC}       ${_C_YELLOW}[y/N/e]${_C_NC} single keypress (default: No, e=edit)
  ${_C_DIM}2. Irreversible (--purge)${_C_NC}     Trash folder only; type 'yes' in full
  ${_C_DIM}3. Bulk irreversible (delete-folder)${_C_NC} Type the folder name in full
  Send/reply/forward use the same two-phase gate as tier 1: preview then ${_C_YELLOW}[y/N/e]${_C_NC}.
"
            ;;
        ai)
            echo -e "
${_C_BLUE}AI-POWERED COMPOSITION${_C_NC}:
  ${_C_CYAN}em reply <ID> --prompt 'instructions'${_C_NC}       AI draft with custom instructions
  ${_C_CYAN}em send <to> <subj> --prompt 'instructions'${_C_NC} AI compose from instructions
  ${_C_CYAN}em forward <ID> <to> --prompt 'text'${_C_NC}        AI forward with custom note
  ${_C_DIM}--backend claude|agy|gemini${_C_NC}                 Override AI backend per-command

${_C_BLUE}AI BACKEND${_C_NC}:
  ${_C_CYAN}em ai${_C_NC}              Show current AI backend
  ${_C_CYAN}em ai claude${_C_NC}       Switch to Claude
  ${_C_CYAN}em ai agy${_C_NC}          Switch to Antigravity (agy)
  ${_C_CYAN}em ai gemini${_C_NC}       Switch to Gemini (legacy)
  ${_C_CYAN}em ai none${_C_NC}         Disable AI
  ${_C_CYAN}em ai toggle${_C_NC}       Cycle backends
  ${_C_CYAN}em ai auto${_C_NC}         Smart per-op routing

${_C_MAGENTA}CURRENT${_C_NC}: \$FLOW_EMAIL_AI=${_C_CYAN}${FLOW_EMAIL_AI}${_C_NC}  ${_C_DIM}Timeout: ${FLOW_EMAIL_AI_TIMEOUT}s${_C_NC}
"
            ;;
        search|browse)
            echo -e "
${_C_BLUE}SEARCH & BROWSE${_C_NC}:
  ${_C_CYAN}em find <query>${_C_NC}   Search emails
  ${_C_CYAN}em pick [FOLDER]${_C_NC}  fzf browser with preview
"
            ;;
        *)
            return 1
            ;;
    esac
    return 0
}

_em_help() {
    if [[ -n "$1" ]]; then
        if _em_help_topic "$1"; then
            return 0
        fi
        _flow_log_error "Unknown help topic: $1"
        echo "Topics: inbox, compose, organize, manage, safety, ai, search"
        echo "Run ${_C_CYAN}em help${_C_NC} for the full command reference"
        return 1
    fi
    echo -e "
${_C_BOLD}╭─────────────────────────────────────────────╮${_C_NC}
${_C_BOLD}│ em - Email Dispatcher (himalaya)             │${_C_NC}
${_C_BOLD}╰─────────────────────────────────────────────╯${_C_NC}

${_C_BOLD}Usage:${_C_NC} em [subcommand] [args]

${_C_GREEN}🔥 MOST COMMON${_C_NC} ${_C_DIM}(daily workflow)${_C_NC}:
  ${_C_CYAN}em${_C_NC}                 Quick pulse (unread + 10 latest)
  ${_C_CYAN}em read <ID>${_C_NC}      Read email (--html, --md, --raw)
  ${_C_CYAN}em reply <ID>${_C_NC}     AI-draft reply in \$EDITOR
  ${_C_CYAN}em send${_C_NC}           Compose new email
  ${_C_CYAN}em pick${_C_NC}           fzf email browser

${_C_YELLOW}💡 QUICK EXAMPLES${_C_NC}:
  ${_C_DIM}\$${_C_NC} em                      ${_C_DIM}# Quick pulse check${_C_NC}
  ${_C_DIM}\$${_C_NC} em r 42                 ${_C_DIM}# Read email #42${_C_NC}
  ${_C_DIM}\$${_C_NC} em r --html 42          ${_C_DIM}# Read HTML version${_C_NC}
  ${_C_DIM}\$${_C_NC} em r --md 42            ${_C_DIM}# Read as Markdown (pandoc)${_C_NC}
  ${_C_DIM}\$${_C_NC} em re 42                ${_C_DIM}# Reply with AI draft${_C_NC}
  ${_C_DIM}\$${_C_NC} em re 42 --all          ${_C_DIM}# Reply-all${_C_NC}
  ${_C_DIM}\$${_C_NC} em re 42 --batch        ${_C_DIM}# Non-interactive (preview+confirm)${_C_NC}
  ${_C_DIM}\$${_C_NC} em s                    ${_C_DIM}# Compose new email${_C_NC}
  ${_C_DIM}\$${_C_NC} em p                    ${_C_DIM}# Browse with fzf${_C_NC}
  ${_C_DIM}\$${_C_NC} em f \"quarterly report\" ${_C_DIM}# Search emails${_C_NC}
  ${_C_DIM}\$${_C_NC} em resp                 ${_C_DIM}# Batch AI drafts for actionable emails${_C_NC}

${_C_BLUE}📋 INBOX & READING${_C_NC}:
  ${_C_CYAN}em inbox [N]${_C_NC}      List N recent emails (default: ${FLOW_EMAIL_PAGE_SIZE})
  ${_C_CYAN}em read <ID>${_C_NC}      Read email (smart rendering)
  ${_C_CYAN}em read --html <ID>${_C_NC} Read HTML version (w3m/lynx)
  ${_C_CYAN}em read --md <ID>${_C_NC}   Read as clean Markdown (pandoc)
  ${_C_CYAN}em read --raw <ID>${_C_NC}  Dump raw MIME source
  ${_C_CYAN}em unread${_C_NC}         Show unread count
  ${_C_CYAN}em html <ID>${_C_NC}      Render HTML email ${_C_DIM}(alias for read --html)${_C_NC}

${_C_BLUE}COMPOSE & REPLY${_C_NC}:
  ${_C_CYAN}em send${_C_NC}           Compose new (opens \$EDITOR, preview before send)
  ${_C_CYAN}em send --force${_C_NC}   Compose + send without preview
  ${_C_CYAN}em reply <ID>${_C_NC}     Reply with AI draft (--no-ai, --all, --batch, --force)
  ${_C_CYAN}em forward <ID> [to]${_C_NC} Forward email (--prompt, --backend, --force)

${_C_BLUE}FOLDERS${_C_NC}:
  ${_C_CYAN}em create-folder <name>${_C_NC}   Create new mail folder
  ${_C_CYAN}em delete-folder <name>${_C_NC}   Delete folder (type-to-confirm)

${_C_BLUE}ATTACHMENTS${_C_NC}:
  ${_C_CYAN}em attach <ID>${_C_NC}            Download all attachments
  ${_C_CYAN}em attach list <ID>${_C_NC}       List attachments (name, type, size)
  ${_C_CYAN}em attach get <ID> <file>${_C_NC} Download specific attachment

${_C_BLUE}CALENDAR${_C_NC}:
  ${_C_CYAN}em calendar <ID>${_C_NC}    Parse ICS attachment + add to Apple Calendar

${_C_BLUE}WATCH${_C_NC} ${_C_DIM}[experimental]${_C_NC}:
  ${_C_CYAN}em watch start${_C_NC}     Not available with himalaya 2 or 3
  ${_C_CYAN}em watch stop${_C_NC}      Stop watcher
  ${_C_CYAN}em watch status${_C_NC}    Show watcher status
  ${_C_CYAN}em watch log${_C_NC}       Show recent notifications

${_C_BLUE}ORGANIZE${_C_NC}:
  ${_C_CYAN}em star <ID>...${_C_NC}  Toggle starred (flagged) status (per-ID)
  ${_C_CYAN}em starred${_C_NC}       List starred emails
  ${_C_CYAN}em thread <ID>${_C_NC}   Show conversation thread
  ${_C_CYAN}em snooze <ID> <T>${_C_NC} Snooze (2h, 1d, tomorrow, monday)
  ${_C_CYAN}em snoozed${_C_NC}       List snoozed emails
  ${_C_CYAN}em digest${_C_NC}        AI-grouped daily summary (--week)

${_C_BLUE}MANAGE${_C_NC}:
  ${_C_CYAN}em delete <ID>${_C_NC}       Delete email (move to Trash)
  ${_C_CYAN}em delete --pick${_C_NC}     Interactive multi-select delete
  ${_C_CYAN}em delete --folder <TRASH> --purge${_C_NC} Erase mail already in the trash
  ${_C_CYAN}em move <FOLDER> <ID>...${_C_NC} Move to folder (multi-ID, --pick for fzf)
  ${_C_CYAN}em restore <ID>${_C_NC}     Restore from Trash to INBOX
  ${_C_CYAN}em flag <ID>...${_C_NC}     One-way: set starred (batch-capable)
  ${_C_CYAN}em unflag <ID>...${_C_NC}   One-way: clear starred (batch-capable)
  ${_C_CYAN}em undo${_C_NC}             Undo the last star/flag/unflag/move (1hr window)

${_C_BLUE}AI FEATURES${_C_NC}:
  ${_C_CYAN}em respond${_C_NC}        Batch AI drafts for actionable emails
  ${_C_CYAN}em respond --review${_C_NC} Review/send generated drafts
  ${_C_CYAN}em classify <ID>${_C_NC}  Classify email (AI)
  ${_C_CYAN}em summarize <ID>${_C_NC} One-line summary (AI)
  ${_C_CYAN}em catch <ID>${_C_NC}     Capture email as task
  ${_C_CYAN}em todo <ID>${_C_NC}      Extract action items -> flow + Reminders.app
  ${_C_CYAN}em event <ID>${_C_NC}     Extract events -> flow + Calendar.app

${_C_BLUE}SEARCH & BROWSE${_C_NC}:
  ${_C_CYAN}em find <query>${_C_NC}   Search emails
  ${_C_CYAN}em pick [FOLDER]${_C_NC}  fzf browser with preview

${_C_BLUE}INFO & MANAGEMENT${_C_NC}:
  ${_C_CYAN}em dash${_C_NC}           Quick dashboard (unread + recent)
  ${_C_CYAN}em folders${_C_NC}        List mail folders
  ${_C_CYAN}em cache stats${_C_NC}    Show AI cache statistics
  ${_C_CYAN}em cache clear${_C_NC}    Clear AI cache
  ${_C_CYAN}em doctor${_C_NC}         Check dependencies

${_C_MAGENTA}ALIASES${_C_NC}: short forms for the most-used commands:
  ${_C_DIM}i${_C_NC}=inbox  ${_C_DIM}r${_C_NC}=read  ${_C_DIM}s${_C_NC}=send  ${_C_DIM}re${_C_NC}=reply  ${_C_DIM}fwd${_C_NC}=forward
  ${_C_DIM}f${_C_NC}=find  ${_C_DIM}p${_C_NC}=pick  ${_C_DIM}del/rm${_C_NC}=delete  ${_C_DIM}mv${_C_NC}=move  ${_C_DIM}fl${_C_NC}=flag
  ${_C_DIM}cf${_C_NC}=create-folder  ${_C_DIM}df${_C_NC}=delete-folder  ${_C_DIM}resp${_C_NC}=respond  ${_C_DIM}cl${_C_NC}=classify
  ${_C_DIM}sum${_C_NC}=summarize  ${_C_DIM}c${_C_NC}=catch  ${_C_DIM}td${_C_NC}=todo  ${_C_DIM}ev${_C_NC}=event  ${_C_DIM}th${_C_NC}=thread
  ${_C_DIM}snz${_C_NC}=snooze  ${_C_DIM}dg${_C_NC}=digest  ${_C_DIM}u${_C_NC}=unread  ${_C_DIM}d${_C_NC}=dash  ${_C_DIM}cal${_C_NC}=calendar
  ${_C_DIM}w${_C_NC}=watch  ${_C_DIM}a${_C_NC}=attach  ${_C_DIM}dr${_C_NC}=doctor  ${_C_DIM}h${_C_NC}=help

${_C_MAGENTA}SAFETY${_C_NC}: Three tiers of confirmation, scaled to how reversible the action is:
  ${_C_DIM}1. Reversible (delete)${_C_NC}       ${_C_YELLOW}[y/N/e]${_C_NC} single keypress (default: No, e=edit)
  ${_C_DIM}2. Irreversible (--purge)${_C_NC}     Trash folder only; type 'yes' in full
  ${_C_DIM}3. Bulk irreversible (delete-folder)${_C_NC} Type the folder name in full
  Send/reply/forward use the same two-phase gate as tier 1: preview then ${_C_YELLOW}[y/N/e]${_C_NC}.

${_C_BLUE}AI-POWERED COMPOSITION${_C_NC}:
  ${_C_CYAN}em reply <ID> --prompt 'instructions'${_C_NC}       AI draft with custom instructions
  ${_C_CYAN}em send <to> <subj> --prompt 'instructions'${_C_NC} AI compose from instructions
  ${_C_CYAN}em forward <ID> <to> --prompt 'text'${_C_NC}        AI forward with custom note
  ${_C_DIM}--backend claude|agy|gemini${_C_NC}                 Override AI backend per-command

${_C_BLUE}AI BACKEND${_C_NC}:
  ${_C_CYAN}em ai${_C_NC}              Show current AI backend
  ${_C_CYAN}em ai claude${_C_NC}       Switch to Claude
  ${_C_CYAN}em ai agy${_C_NC}          Switch to Antigravity (agy)
  ${_C_CYAN}em ai gemini${_C_NC}       Switch to Gemini (legacy)
  ${_C_CYAN}em ai none${_C_NC}         Disable AI
  ${_C_CYAN}em ai toggle${_C_NC}       Cycle backends
  ${_C_CYAN}em ai auto${_C_NC}         Smart per-op routing

${_C_MAGENTA}CURRENT${_C_NC}: \$FLOW_EMAIL_AI=${_C_CYAN}${FLOW_EMAIL_AI}${_C_NC}  ${_C_DIM}Timeout: ${FLOW_EMAIL_AI_TIMEOUT}s${_C_NC}

${_C_MAGENTA}💡 TIP${_C_NC}: Use ${_C_CYAN}em pick${_C_NC} for fzf-powered email browsing with preview

${_C_DIM}Config: \$FLOW_CONFIG_DIR/email.conf or .flow/email.conf (project)${_C_NC}
${_C_DIM}Backend: himalaya CLI | Editor: \${EDITOR:-nvim}${_C_NC}
${_C_DIM}See also: em doctor (check deps), flow doctor (full health)${_C_NC}
"
}

# ═══════════════════════════════════════════════════════════════════
# HIMALAYA DEPENDENCY CHECK (quick gate)
# ═══════════════════════════════════════════════════════════════════

_em_require_himalaya() {
    # Returns: 0 if himalaya 2.0 or newer is on PATH, 69 otherwise
    if ! command -v himalaya &>/dev/null; then
        # Check common install locations not in PATH
        local loc
        for loc in "$HOME/.cargo/bin/himalaya" /opt/homebrew/bin/himalaya /usr/local/bin/himalaya; do
            if [[ -x "$loc" ]]; then
                # Add to PATH for this session so subsequent calls find it
                export PATH="${loc:h}:$PATH"
                break
            fi
        done
    fi

    _em_hml_version_load
    case $? in
        0) ;;
        1)
            _flow_log_error "himalaya not found"
            echo "Install: ${_C_CYAN}brew install himalaya${_C_NC} or ${_C_CYAN}cargo install himalaya${_C_NC}"
            echo "Setup:   ${_C_CYAN}em doctor${_C_NC} for full dependency check"
            return 69
            ;;
        *)
            _flow_log_error "em could not read the himalaya version"
            echo "Check:   ${_C_CYAN}himalaya --version${_C_NC} ($(whence -p himalaya))"
            return 69
            ;;
    esac

    if ! _em_hml_version_gte "$_EM_HML_MIN_VERSION"; then
        _flow_log_error "himalaya 2.0 or newer is required (installed: $_EM_HML_VERSION)"
        echo "Upgrade: ${_C_CYAN}brew upgrade himalaya${_C_NC} or ${_C_CYAN}cargo install --force himalaya${_C_NC}"
        return 69
    fi
}

# ═══════════════════════════════════════════════════════════════════
# CORE SUBCOMMANDS
# ═══════════════════════════════════════════════════════════════════

_em_inbox() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local page_size="${1:-$FLOW_EMAIL_PAGE_SIZE}"
    local folder="${2:-$FLOW_EMAIL_FOLDER}"

    local json rc
    json=$(_em_hml_list "$folder" "$page_size"); rc=$?
    [[ -n "$json" ]] && print -r -- "$json" | _em_render_inbox_json
    return $rc
}

_em_read() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local msg_id="" fmt="plain" raw=false

    # Parse flags: em read [--html|--md|--raw] <ID>
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --html|-H) fmt="html"; shift ;;
            --md|-M)   fmt="md"; shift ;;
            --raw)     raw=true; shift ;;
            *)         msg_id="$1"; shift ;;
        esac
    done

    if [[ -z "$msg_id" ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em read [--html|--md|--raw] <ID>${_C_NC}"
        return 1
    fi

    local folder="${FLOW_EMAIL_FOLDER:-INBOX}"

    # --raw: dump raw MIME source (for debugging/piping)
    if [[ "$raw" == true ]]; then
        _em_hml_read "$msg_id" raw "$folder"
        return
    fi

    # [1] Read the message. This is the one command that marks mail as read.
    _em_validate_msg_id "$msg_id" || return 1
    local body="" shown="$fmt" rc
    if [[ "$fmt" == "html" || "$fmt" == "md" ]]; then
        body=$(_em_hml_read "$msg_id" html "$folder" seen); rc=$?
        if (( rc == 0 )) && [[ -z "${body//[[:space:]]/}" ]]; then
            _flow_log_warning "No HTML part — showing plain text"
            shown="text"
            body=$(_em_hml_read "$msg_id" text "$folder"); rc=$?
        fi
    else
        body=$(_em_hml_read "$msg_id" text "$folder" seen); rc=$?
    fi
    # himalaya exits 3 with a partial reply: show what there is
    if (( rc != 0 )) && [[ -z "${body//[[:space:]]/}" ]]; then
        # himalaya's own message is already on stderr
        _flow_log_error "Could not read email #${msg_id} in ${folder}"
        echo -e "  ${_C_DIM}Use ${_C_CYAN}em inbox${_C_DIM} to see valid email IDs${_C_NC}"
        return $rc
    fi

    # Older than the last 100: shown without the header
    local envelope
    envelope=$(_em_hml_list "$folder" 100 \
        | jq -r --argjson id "$msg_id" '.[] | select(.id == $id)')

    # [2] Display header from envelope
    if [[ -n "$envelope" ]]; then
        local from_name from_addr subject edate
        from_name=$(print -r -- "$envelope" | jq -r '.from.name // empty')
        from_addr=$(print -r -- "$envelope" | jq -r '.from.addr // empty')
        subject=$(print -r -- "$envelope" | jq -r '.subject // "(no subject)"')
        edate=$(print -r -- "$envelope" | jq -r '.date // empty')

        local from_display="${from_name:-$from_addr}"
        [[ -n "$from_name" && -n "$from_addr" ]] && from_display="$from_name <$from_addr>"

        echo ""
        print -r -- "  ${(g::)_C_BOLD}${subject}${(g::)_C_NC}"
        print -r -- "  ${(g::)_C_DIM}From: ${from_display}${(g::)_C_NC}"
        print -r -- "  ${(g::)_C_DIM}Date: ${edate%% *}${(g::)_C_NC}"
        echo -e "  ${_C_DIM}─────────────────────────────────────────────────${_C_NC}"
        echo ""
    fi

    # [3] Render body
    if [[ -z "${body//[[:space:]]/}" ]]; then
        echo -e "  ${_C_DIM}(no content)${_C_NC}"
        return 1
    fi
    case "$shown" in
        md)   _em_render_markdown "$body" ;;
        html) _em_render "$body" "html" ;;
        *)    print -r -- "$body" | _em_render_email_body ;;
    esac || return $?
    return $rc
}

# ═══════════════════════════════════════════════════════════════════
# TWO-PHASE SAFETY GATE (v2.0) — preview + confirm before send
# ═══════════════════════════════════════════════════════════════════

# The draft as _em_draft_parse last read it: from to cc bcc subject body
typeset -gA _em_draft
typeset -g _em_draft_error=""

_em_draft_file() {
    # Create an empty draft file, readable by the user only
    # Returns: its path on stdout
    # BSD mktemp only fills in X's at the end of a name, so .eml is added after
    local tmpfile
    tmpfile=$(mktemp "${TMPDIR:-/tmp}/em-draft-XXXXXX") || return 1
    command mv -n "$tmpfile" "$tmpfile.eml" && [[ ! -e "$tmpfile" ]] && tmpfile+=".eml"
    print -r -- "$tmpfile"
}

_em_compose_draft() {
    # Create temp draft file from to/subject/body
    # Args: $1=to, $2=subject, $3=body
    # Returns: path to temp file on stdout
    local tmpfile
    tmpfile=$(_em_draft_file) || return 1
    {
        print -r -- "To: ${1//[$'\r\n']/ }"
        print -r -- "Subject: ${2//[$'\r\n']/ }"
        print
        [[ -n "$3" ]] && print -r -- "$3"
    } > "$tmpfile"
    print -r -- "$tmpfile"
}

_em_draft_parse() {
    # Read a draft into $_em_draft
    # Args: draft text: From, To, Cc, Bcc and Subject lines, a blank line, body
    # Returns: 0, or 1 with the reason in $_em_draft_error
    setopt localoptions extendedglob
    local rest="${1//$'\r'/}" line name value last=""
    _em_draft=(from "" to "" cc "" bcc "" subject "" body "")
    _em_draft_error=""

    while [[ -n "$rest" ]]; do
        line="${rest%%$'\n'*}"
        [[ "$rest" == *$'\n'* ]] && rest="${rest#*$'\n'}" || rest=""
        [[ "$line" == [[:space:]]# ]] && break

        if [[ "$line" == [[:blank:]]* && -n "$last" ]]; then
            # Folded: a line that starts with a space continues the one above
            _em_draft[$last]+=" ${${line##[[:blank:]]##}%%[[:blank:]]##}"
            continue
        fi
        if [[ "$line" != [A-Za-z-]##[[:blank:]]#:* ]]; then
            _em_draft_error="Not a header: \"$line\" (leave a blank line between the headers and the text)"
            return 1
        fi
        name="${(L)${line%%:*}%%[[:blank:]]##}"
        value="${${${line#*:}##[[:blank:]]#}%%[[:blank:]]#}"
        case "$name" in
            to|cc|bcc)
                [[ -n "${_em_draft[$name]}" && -n "$value" ]] && value="${_em_draft[$name]}, $value"
                [[ -n "$value" ]] && _em_draft[$name]="$value"
                ;;
            from|subject)
                if [[ -n "${_em_draft[$name]}" ]]; then
                    _em_draft_error="More than one ${(C)name} line"
                    return 1
                fi
                _em_draft[$name]="$value"
                ;;
            *)
                _em_draft_error="em cannot send a \"${line%%:*}\" header (it knows From, To, Cc, Bcc and Subject)"
                return 1
                ;;
        esac
        last="$name"
    done
    _em_draft[body]="$rest"

    if [[ -z "${${_em_draft[to]}//[[:space:],]/}" ]]; then
        _em_draft_error="No recipient: fill in the To line"
        return 1
    fi
}

_em_draft_clean() {
    # Drop control characters, so a quoted message cannot drive the terminal
    LC_ALL=C command tr -d '\000-\010\013-\037\177'
}

_em_draft_preview() {
    # Show the draft in $_em_draft
    # Args: action_label, note
    local label="$1" note="$2" rule="${(g::)_C_DIM}${(r:60::─:)}${(g::)_C_NC}"
    local blue="${(g::)_C_BLUE}" off="${(g::)_C_NC}" field name
    print
    print -r -- "${(g::)_C_BOLD}${label} Preview${off}"
    print -r -- "$rule"
    for field in from to cc bcc subject; do
        [[ -n "${_em_draft[$field]}" ]] || continue
        name="${(C)field}:"
        print -r -- "  ${blue}${(r:8:)name}${off} $(print -r -- "${_em_draft[$field]}" | _em_draft_clean)"
    done
    print
    if [[ -z "${_em_draft[body]//[[:space:]]/}" ]]; then
        _flow_log_warning "Empty email body"
    else
        # All of it: this is what the user approves
        print -r -- "${_em_draft[body]}" | _em_draft_clean
    fi
    print -r -- "$rule"
    [[ -n "$note" ]] && _flow_log_warning "$(print -r -- "$note" | _em_draft_clean)"
    print
}

_em_safety_gate() {
    # Two-phase preview + confirm before send
    # Args: $1=draft_file, $2=action_label (e.g., "Send" or "Reply")
    # Optional: $3=--force or --yes bypasses gate, $4=note to show
    # Returns: 0=proceed, 1=error, 2=user-abort
    # On 0, $_em_draft holds what the user approved. Send that, not the file:
    # the file may change after the prompt (TOCTOU).
    local draft_file="$1" action_label="${2:-Send}" force_flag="$3" note="$4"
    local draft_content response

    while true; do
        if [[ ! -f "$draft_file" ]]; then
            _flow_log_error "Draft file not found: $draft_file"
            return 1
        fi
        draft_content=$(<"$draft_file")
        if [[ -z "$draft_content" ]]; then
            _flow_log_error "Draft file is empty"
            return 1
        fi
        _em_draft_parse "$draft_content"

        if [[ "$force_flag" == "--force" || "$force_flag" == "--yes" ]]; then
            [[ -n "$_em_draft_error" ]] && { _flow_log_error "$_em_draft_error"; return 1; }
            [[ -n "$note" ]] && _flow_log_warning "$note"
            return 0
        fi

        _em_draft_preview "$action_label" "$note"
        if [[ -n "$_em_draft_error" ]]; then
            _flow_log_error "$_em_draft_error"
            printf "  Edit the draft? [e/N] "
        else
            printf "  ${action_label}? [y/N/e] "
        fi
        response=""
        read -r response
        case "$response" in
            [Yy]|[Yy]es)
                # A draft that cannot be sent is shown again
                [[ -z "$_em_draft_error" ]] && return 0
                ;;
            [Ee]|edit)
                _em_open_in_editor "$draft_file" || { _flow_log_error "The editor failed"; return 1; }
                ;;
            *)
                _em_draft_save "$draft_file" || return 1
                return 2
                ;;
        esac
    done
}

_em_draft_save() {
    # Keep a copy of a draft that was not sent
    # Args: $1=draft_file
    local draft_dir="${FLOW_DATA_DIR}/email-drafts" stamp n=1
    stamp=$(date +%Y%m%d-%H%M%S)
    local saved="$draft_dir/draft-$stamp.eml"
    while [[ -e "$saved" ]]; do saved="$draft_dir/draft-$stamp-$(( ++n )).eml"; done
    if ! { command mkdir -p "$draft_dir" && command cp "$1" "$saved"; }; then
        _flow_log_error "Could not save the draft in $draft_dir"
        return 1
    fi
    _flow_log_info "Draft saved: $saved"
}

_em_draft_cleanup() {
    # Remove temp draft file
    # Args: $1=draft_file_path
    local draft_file="$1"
    [[ -n "$draft_file" && -f "$draft_file" ]] && rm -f "$draft_file"
}

_em_draft_finish() {
    # Edit, preview, confirm and send a draft
    # Args: compose|reply|forward, draft_file, force_flag, edit first (bool),
    #       message_id, folder, note
    # Returns: 0 = sent, 1 = not sent (draft kept), 2 = cancelled (draft saved),
    #          130 = interrupted (draft kept)
    setopt localoptions localtraps
    local kind="$1" draft_file="$2" force_flag="$3" edit="$4" msg_id="$5" folder="$6" note="$7"
    local -A _em_draft
    local _em_draft_error="" rc sending=false
    local -A label=(compose Send reply Reply forward Forward)
    local -A sent_text=(compose "Email sent" reply "Reply sent" forward "Email forwarded")
    trap 'return 130' INT TERM

    if [[ "$edit" == true ]] && ! _em_open_in_editor "$draft_file"; then
        _flow_log_error "The editor failed, so nothing was sent"
        rc=1
    else
        _em_safety_gate "$draft_file" "${label[$kind]}" "$force_flag" "$note"; rc=$?
        if (( rc == 0 )); then
            sending=true
            _em_hml_submit "$kind" "$msg_id" "$folder"; rc=$?
            (( rc == 0 || rc == 130 )) || _flow_log_error "Not sent"
        fi
    fi

    case $rc in
        0)  if [[ "${_em_draft[queued]}" == true ]]; then
                _flow_log_info "himalaya queued the message; it has not left yet"
            else
                _flow_log_success "${sent_text[$kind]}"
            fi
            _em_draft_cleanup "$draft_file" ;;
        2)  _em_draft_cleanup "$draft_file" ;;
        *)  if [[ $rc == 130 && $sending == true ]]; then
                _flow_log_warning "Interrupted while sending: check your Sent folder before you try again"
            fi
            [[ -s "$draft_file" ]] && _flow_log_info "Draft kept: $draft_file" ;;
    esac
    return $rc
}

_em_draft_from_message() {
    # Draft a reply to a message, or a forward of it, then edit, confirm, send
    # Args: reply|forward, message_id, folder, text, force_flag, edit first
    #       (bool), extra himalaya flags (--all, --to=...)
    # Returns: as _em_draft_finish
    local kind="$1" msg_id="$2" folder="$3" text="$4" force_flag="$5" edit="$6"; shift 6
    local draft_file rc
    draft_file=$(_em_draft_file) || return 1
    _em_hml_draft "$kind" "$msg_id" "$folder" "$text" "$@" > "$draft_file"; rc=$?
    if (( rc != 0 )); then
        _em_draft_cleanup "$draft_file"
        _flow_log_error "Could not draft a $kind for email #${msg_id}"
        (( rc == 69 )) && return 69
        return 1
    fi
    _em_draft_finish "$kind" "$draft_file" "$force_flag" "$edit" "$msg_id" "$folder" "$_EM_HML_DRAFT_NOTE"
}

_em_v2_migration_notice() {
    # One-time notice: "em v2.0 now previews emails before sending"
    # Tracked via ~/.config/flow/em-v2-notice-shown
    local notice_file="${HOME}/.config/flow/em-v2-notice-shown"
    [[ -f "$notice_file" ]] && return 0

    echo ""
    echo -e "  ${_C_MAGENTA}em v2.0${_C_NC}: Emails are now previewed before sending."
    echo -e "  ${_C_DIM}Use [y] to send, [e] to edit, [N] to cancel (default).${_C_NC}"
    echo -e "  ${_C_DIM}Pass --force or --yes to skip preview.${_C_NC}"
    echo ""

    mkdir -p "${notice_file:h}" 2>/dev/null
    touch "$notice_file"
}

_em_send() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local to="" subject="" use_ai=false force_flag=""
    local prompt_text="" backend_override=""

    # Parse args: em send [--ai] [--force|--yes] [--prompt text] [--backend name] [to] [subject]
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --ai) use_ai=true; shift ;;
            --force|--yes) force_flag="$1"; shift ;;
            --prompt)
                [[ -z "$2" || "$2" == --* ]] && { _flow_log_error "--prompt requires an argument"; return 1; }
                prompt_text="$2"; use_ai=true; shift 2 ;;
            --backend)
                [[ -z "$2" || "$2" == --* ]] && { _flow_log_error "--backend requires an argument"; return 1; }
                backend_override="$2"; shift 2 ;;
            *)
                if [[ -z "$to" ]]; then
                    to="$1"
                elif [[ -z "$subject" ]]; then
                    subject="$1"
                fi
                shift
                ;;
        esac
    done

    # Show v2 migration notice (once)
    _em_v2_migration_notice

    # Smart path selection (same pattern as _em_reply)
    local use_interactive=false
    if [[ -z "$prompt_text" && -t 0 && -t 1 ]]; then
        use_interactive=true
    fi

    local ai_body="" draft_file

    # --- Path 1: Interactive send (prompts + $EDITOR) ---
    if [[ "$use_interactive" == "true" ]]; then
        # Prompt for missing fields interactively
        if [[ -z "$to" ]]; then
            printf "${_C_BLUE}To:${_C_NC} "
            read -r to
            if [[ -z "$to" ]]; then
                _flow_log_error "Recipient required"
                return 1
            fi
        fi

        if [[ -z "$subject" ]]; then
            printf "${_C_BLUE}Subject:${_C_NC} "
            read -r subject
        fi

        # Optional AI draft from subject
        if [[ "$use_ai" == true && -n "$subject" && "$FLOW_EMAIL_AI" != "none" ]]; then
            _flow_log_info "Generating AI draft from subject..."
            ai_body=$(_em_ai_query "draft" \
                "$(_em_ai_draft_prompt)" \
                "Compose a professional email about: $subject" "$backend_override" 2>/dev/null)
            if [[ -n "$ai_body" ]]; then
                _flow_log_success "AI draft ready — edit in \$EDITOR"
            else
                _flow_log_warning "AI draft unavailable — composing from scratch"
            fi
        fi

        draft_file=$(_em_compose_draft "$to" "$subject" "$ai_body") || return 1
        _em_draft_finish compose "$draft_file" "$force_flag" true
        return $?
    fi

    # --- Path 2: Batch/non-interactive (--prompt or no TTY) ---
    if [[ ! -t 0 || ! -t 1 ]]; then
        _flow_log_info "Non-interactive mode (no TTY detected)"
    fi

    if [[ -z "$to" ]]; then
        _flow_log_error "Recipient required (non-interactive mode — pass as argument)"
        return 1
    fi

    # Generate AI draft
    if [[ "$use_ai" == true ]]; then
        local compose_input
        if [[ -n "$prompt_text" ]]; then
            compose_input="Write a professional email. User instructions: ${prompt_text}"
        else
            compose_input="Compose a professional email about: $subject"
        fi
        if [[ "$FLOW_EMAIL_AI" != "none" ]]; then
            _flow_log_info "Generating AI draft..."
            ai_body=$(_em_ai_query "draft" \
                "$(_em_ai_draft_prompt)" \
                "$compose_input" "$backend_override" 2>/dev/null)
        fi
        if [[ -z "$ai_body" ]]; then
            _flow_log_error "Could not generate AI draft"
            return 1
        fi
        _flow_log_success "AI draft ready"
    fi

    draft_file=$(_em_compose_draft "$to" "$subject" "$ai_body") || return 1
    _em_draft_finish compose "$draft_file" "$force_flag" false
}

_em_forward() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local msg_id="" to=""
    local force_flag=""
    local prompt_text="" backend_override=""

    # Parse args: em forward <ID> <to> [--prompt text] [--backend name] [--force]
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --force|--yes) force_flag="$1"; shift ;;
            --prompt)
                [[ -z "$2" || "$2" == --* ]] && { _flow_log_error "--prompt requires an argument"; return 1; }
                prompt_text="$2"; shift 2 ;;
            --backend)
                [[ -z "$2" || "$2" == --* ]] && { _flow_log_error "--backend requires an argument"; return 1; }
                backend_override="$2"; shift 2 ;;
            *)
                if [[ -z "$msg_id" ]]; then
                    msg_id="$1"
                elif [[ -z "$to" ]]; then
                    to="$1"
                fi
                shift
                ;;
        esac
    done

    if [[ -z "$msg_id" ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em forward <ID> [to] [--prompt text] [--backend name]${_C_NC}"
        return 1
    fi

    local folder="${FLOW_EMAIL_FOLDER:-INBOX}"
    local -a extra=()
    [[ -n "$to" ]] && extra=("--to=$to")

    # Smart path selection (same pattern as _em_reply)
    local use_interactive=false
    if [[ -z "$prompt_text" && -t 0 && -t 1 ]]; then
        use_interactive=true
    fi

    # --- Path 1: Interactive forward (opens $EDITOR) ---
    if [[ "$use_interactive" == "true" ]]; then
        _em_draft_from_message forward "$msg_id" "$folder" "" "$force_flag" true "${extra[@]}"
        return $?
    fi

    # --- Path 2: Batch/non-interactive ---
    if [[ ! -t 0 || ! -t 1 ]]; then
        _flow_log_info "Non-interactive mode (no TTY detected)"
    fi

    # Read original for AI context
    _flow_log_info "Fetching email #${msg_id}..."
    local content
    content=$(_em_hml_read "$msg_id" plain "$folder")
    if [[ -z "$content" ]]; then
        _flow_log_error "Could not read email #${msg_id}"
        return 1
    fi

    # Generate forwarding note via AI. No cache key: under this ID the cache
    # holds drafts of replies to the sender.
    local fwd_note=""
    if [[ "$FLOW_EMAIL_AI" != "none" && "$FLOW_EMAIL_AI" != "off" ]]; then
        local draft_prompt
        if [[ -n "$prompt_text" ]]; then
            draft_prompt=$(_em_ai_prompt_with_instructions "$prompt_text")
        else
            draft_prompt=$(_em_ai_draft_prompt)
        fi
        fwd_note=$(_em_ai_query "draft" "$draft_prompt" "$content" "$backend_override")
    fi
    if [[ -z "$fwd_note" && -n "$prompt_text" ]]; then
        _flow_log_error "Could not generate the forwarding note"
        return 1
    fi

    _em_draft_from_message forward "$msg_id" "$folder" "$fwd_note" "$force_flag" false "${extra[@]}"
}

_em_reply() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local msg_id=""
    local skip_ai=false
    local reply_all=false
    local batch_mode=false
    local force_flag=""
    local prompt_text=""
    local backend_override=""

    # Parse flags
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --no-ai)         skip_ai=true; shift ;;
            --all|-a)        reply_all=true; shift ;;
            --batch|-b)      batch_mode=true; shift ;;
            --force|--yes)   force_flag="$1"; shift ;;
            --prompt)
                [[ -z "$2" || "$2" == --* ]] && { _flow_log_error "--prompt requires an argument"; return 1; }
                prompt_text="$2"; shift 2 ;;
            --backend)
                [[ -z "$2" || "$2" == --* ]] && { _flow_log_error "--backend requires an argument"; return 1; }
                backend_override="$2"; shift 2 ;;
            *)               msg_id="$1"; shift ;;
        esac
    done

    if [[ -z "$msg_id" ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em reply <ID>${_C_NC}  ${_C_DIM}(--no-ai --all --batch --force)${_C_NC}"
        return 1
    fi

    local use_ai=true
    [[ "$skip_ai" == true || "$FLOW_EMAIL_AI" == "none" || "$FLOW_EMAIL_AI" == "off" ]] && use_ai=false
    if [[ -n "$prompt_text" && "$use_ai" == false ]]; then
        _flow_log_error "--prompt needs AI, which is turned off (--no-ai or FLOW_EMAIL_AI=${FLOW_EMAIL_AI})"
        return 1
    fi

    local -a extra=()
    if [[ "$reply_all" == true ]]; then
        _em_hml_can_reply_all || return $?
        extra=(--all)
    fi
    local folder="${FLOW_EMAIL_FOLDER:-INBOX}" cache_id rc
    cache_id=$(_em_cache_msg_id "$msg_id" "$folder")

    # --- Path selection: smart TTY detection ---
    # --prompt flag → always batch (prompt-driven = non-interactive)
    # --batch flag → always batch (explicit)
    # No TTY → batch (non-interactive context, e.g. Claude Code)
    # TTY available → interactive (existing behavior)
    local use_interactive=false
    if [[ "$batch_mode" != "true" && -z "$prompt_text" && -t 0 && -t 1 ]]; then
        use_interactive=true
    fi

    # --- Path 1: Interactive reply (opens $EDITOR) ---
    if [[ "$use_interactive" == "true" ]]; then
        local body=""

        # Generate AI draft if available and enabled
        if [[ "$use_ai" == true ]]; then
            _flow_log_info "Generating AI draft..."
            local original
            original=$(_em_hml_read "$msg_id" plain "$folder")
            if [[ -n "$original" ]]; then
                body=$(_em_ai_query "draft" \
                    "$(_em_ai_draft_prompt)" \
                    "$original" "$backend_override" "$cache_id" 2>/dev/null)
                if [[ -n "$body" ]]; then
                    _flow_log_success "AI draft ready — edit in \$EDITOR"
                else
                    _flow_log_warning "AI draft unavailable — composing from scratch"
                fi
            fi
        fi

        _em_draft_from_message reply "$msg_id" "$folder" "$body" "$force_flag" true "${extra[@]}"; rc=$?
        (( rc == 0 )) && _em_cache_invalidate "$cache_id"
        return $rc
    fi

    # --- Path 2: Batch/non-interactive (preview + confirm + send) ---
    if [[ ! -t 0 || ! -t 1 ]]; then
        _flow_log_info "Non-interactive mode (no TTY detected)"
    fi
    if [[ "$use_ai" == false ]]; then
        if [[ -n "$force_flag" ]]; then
            _flow_log_error "The reply is empty: with AI off, $force_flag has nothing to send"
            return 1
        fi
        _em_draft_from_message reply "$msg_id" "$folder" "" "" false "${extra[@]}"; rc=$?
        (( rc == 0 )) && _em_cache_invalidate "$cache_id"
        return $rc
    fi
    _flow_log_info "Fetching email #${msg_id}..."
    local content
    content=$(_em_hml_read "$msg_id" plain "$folder")
    if [[ -z "$content" ]]; then
        _flow_log_error "Could not read email #${msg_id}"
        return 1
    fi

    # Build prompt — use user instructions if provided. Instructions also skip
    # the cache, which would return a draft written without them.
    local draft_prompt draft_key="$cache_id"
    if [[ -n "$prompt_text" ]]; then
        draft_prompt=$(_em_ai_prompt_with_instructions "$prompt_text")
        draft_key=""
    else
        draft_prompt=$(_em_ai_draft_prompt)
    fi

    local draft
    draft=$(_em_ai_query "draft" "$draft_prompt" "$content" "$backend_override" "$draft_key")
    if [[ -z "$draft" ]]; then
        _flow_log_error "Could not generate draft"
        return 1
    fi

    _em_draft_from_message reply "$msg_id" "$folder" "$draft" "$force_flag" false "${extra[@]}"; rc=$?
    if (( rc == 0 )); then
        _em_cache_invalidate "$cache_id"
    elif (( rc == 2 )); then
        _em_cache_set "drafts" "$cache_id" "$draft"
        _flow_log_info "Review it later with: ${_C_CYAN}em respond --review${_C_NC}"
    fi
    return $rc
}

# ═══════════════════════════════════════════════════════════════════
# SEARCH & BROWSE
# ═══════════════════════════════════════════════════════════════════

_em_find() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local query="$*"
    if [[ -z "$query" ]]; then
        _flow_log_error "Search query required"
        echo "Usage: ${_C_CYAN}em find <query>${_C_NC}"
        return 1
    fi

    _flow_log_info "Searching: $query"

    # Server-side IMAP SEARCH via adapter (much faster than client-side)
    local json rc
    json=$(_em_hml_search "$query" "$FLOW_EMAIL_FOLDER")

    # Fallback: if server-side search returns empty/error, try client-side
    if [[ -z "$json" || "$json" == "[]" || "$json" == "null" ]]; then
        if [[ -z "$json" ]]; then
            _flow_log_warning "Server search failed — filtering the last 100 emails instead"
        else
            _flow_log_warning "Server search returned no results — filtering the last 100 emails"
        fi
        json=$(_em_hml_list "$FLOW_EMAIL_FOLDER" 100); rc=$?
        [[ -z "$json" && $rc -ne 0 ]] && return $rc
        json=$(print -r -- "$json" | jq --arg q "$query" '
            [.[] | select(
                (.subject | ascii_downcase | contains($q | ascii_downcase)) or
                (.from.name // "" | ascii_downcase | contains($q | ascii_downcase)) or
                (.from.addr // "" | ascii_downcase | contains($q | ascii_downcase))
            )]' 2>/dev/null)
    fi

    if [[ -z "$json" || "$json" == "[]" || "$json" == "null" ]]; then
        echo ""
        echo -e "${_C_DIM}0 results${_C_NC}"
        return 0
    fi

    print -r -- "$json" | jq -r '
        .[] | [.id, .from.name // .from.addr // "unknown",
            (if .subject == "" then "(no subject)" else .subject end), (.date | split(" ")[0] // .date)] | @tsv' \
        | column -t -s $'\t'

    local result_count
    result_count=$(print -r -- "$json" | jq 'length' 2>/dev/null)
    echo ""
    echo -e "${_C_DIM}${result_count:-0} results${_C_NC}"
}

_em_preview_message() {
    # Formatted email preview for fzf preview window
    # Args: message_id
    # Output: Colored header block + rendered body (truncated)
    local msg_id="$1" folder="${FLOW_EMAIL_FOLDER:-INBOX}"
    [[ -z "$msg_id" ]] && return 1

    # Fetch envelope metadata (JSON)
    local json envelope
    _em_validate_msg_id "$msg_id" || return 1
    json=$(_em_hml_list "$folder" 100 2>&1) || { print -r -- "$json"; return 1 }
    envelope=$(print -r -- "$json" \
        | jq -r --argjson id "$msg_id" '.[] | select(.id == $id)' 2>/dev/null)

    # Extract fields from envelope
    local from_name from_addr subject edate flags
    from_name=$(print -r -- "$envelope" | jq -r '.from.name // empty' 2>/dev/null)
    from_addr=$(print -r -- "$envelope" | jq -r '.from.addr // empty' 2>/dev/null)
    subject=$(print -r -- "$envelope" | jq -r '.subject // "(no subject)"' 2>/dev/null)
    edate=$(print -r -- "$envelope" | jq -r '.date // empty' 2>/dev/null)
    flags=$(print -r -- "$envelope" | jq -r '.flags // [] | join(", ")' 2>/dev/null)

    local from_display="${from_name:-$from_addr}"
    [[ -n "$from_name" && -n "$from_addr" ]] && from_display="$from_name <$from_addr>"

    # Build flag badges
    local badges=""
    [[ "$flags" == *"Seen"* ]]    || badges="${badges}[NEW] "
    [[ "$flags" == *"Flagged"* ]] && badges="${badges}[FLAGGED] "
    [[ "$flags" == *"Answered"* ]] && badges="${badges}[REPLIED] "

    # Format date (show date portion)
    local date_display="${edate%% *}"

    # Print formatted header
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    printf "  Message #%s %s\n" "$msg_id" "$badges"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    printf "  From:     %s\n" "$from_display"
    printf "  Subject:  %s\n" "$subject"
    printf "  Date:     %s\n" "$date_display"
    [[ -n "$badges" ]] && printf "  Flags:    %s\n" "$badges"
    echo ""
    echo "──────────────────────────────────────────────────"
    echo ""

    # Fetch and render body (truncated for preview)
    local body
    body=$(_em_hml_read "$msg_id" text "$folder" | head -60)
    if [[ -n "$body" ]]; then
        print -r -- "$body"
    else
        echo "  (no content)"
    fi
}

_em_pick() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    if ! command -v fzf &>/dev/null; then
        _flow_log_error "fzf required for email picker"
        echo "Install: ${_C_CYAN}brew install fzf${_C_NC}"
        return 1
    fi
    if ! command -v jq &>/dev/null; then
        _flow_log_error "jq required for email picker"
        echo "Install: ${_C_CYAN}brew install jq${_C_NC}"
        return 1
    fi

    local folder="${1:-${FLOW_EMAIL_FOLDER:-INBOX}}"
    # IDs belong to one folder, so every action below has to use this one
    local FLOW_EMAIL_FOLDER="$folder"

    # [1] Pre-fetch envelopes once (reused for list + preview)
    local cache_file
    cache_file=$(mktemp "${TMPDIR:-/tmp}/em-pick-XXXXXX.json")
    _em_hml_list "$folder" 50 > "$cache_file"

    if [[ ! -s "$cache_file" ]]; then
        _flow_log_error "Could not fetch emails"
        rm -f "$cache_file"
        return 1
    fi

    # Count unread from cached data
    local unread_count
    unread_count=$(jq '[.[] | select(.flags | contains(["Seen"]) | not)] | length' "$cache_file" 2>/dev/null)

    local header_line
    header_line="Folder: ${folder}  |  Unread: ${unread_count:-?}
Tab=select  Enter=read  Ctrl-R=reply  Ctrl-S=summarize  Ctrl-T=catch
Ctrl-F=star  Ctrl-M=move  Ctrl-A=archive  Ctrl-D=delete  Ctrl-O=todo  Ctrl-E=event
• = unread  ★ = starred  + = attachment"

    # [2] Write preview script (avoids shell escaping nightmare)
    local preview_script
    preview_script=$(mktemp "${TMPDIR:-/tmp}/em-preview-XXXXXX.sh")
    cat > "$preview_script" <<PREVIEW_EOF
#!/bin/sh
id="\$1"

# ── Header (from cached envelope JSON) ──
env=\$(jq -r ".[] | select(.id == (\$id | tonumber))" "$cache_file" 2>/dev/null)
if [ -n "\$env" ]; then
  subj=\$(printf '%s\n' "\$env" | jq -r '.subject // "(no subject)"')
  from=\$(printf '%s\n' "\$env" | jq -r '.from.name // .from.addr // "unknown"')
  dt=\$(printf '%s\n' "\$env" | jq -r '.date // ""' | cut -d' ' -f1)
  printf '\033[1m  %s\033[0m\n' "\$subj"
  printf '\033[2m  From: %s  •  %s\033[0m\n' "\$from" "\$dt"
  printf '\033[2m  ─────────────────────────────────────────────────\033[0m\n'
  echo ''
fi

# ── Body: plain text, or the HTML part when there is none ──
# Without --seen, reading leaves the email unread
msg=\$(himalaya message read -m ${(qq)folder} --json -- "\$id")
if ! printf '%s\n' "\$msg" | jq -e 'has("text_body") or has("text")' >/dev/null 2>&1; then
  printf '  Could not read this email\n'
  printf '%s\n' "\$msg" | jq -r '.error // empty' 2>/dev/null || printf '%s\n' "\$msg"
  exit 1
fi
body=\$(printf '%s\n' "\$msg" | jq -r '${_EM_HML_JQ_MESSAGE} text')
if [ -z "\$(printf '%s' "\$body" | command tr -d '[:space:]')" ]; then
  if command -v w3m >/dev/null 2>&1; then
    body=\$(printf '%s\n' "\$msg" | jq -r '${_EM_HML_JQ_MESSAGE} html' | w3m -dump -T text/html -I UTF-8 -O UTF-8 -cols 72)
  else
    body=\$(printf '%s\n' "\$msg" | jq -r '${_EM_HML_JQ_MESSAGE} html | strip')
  fi
fi
if [ -z "\$(printf '%s' "\$body" | command tr -d '[:space:]')" ]; then
  printf '  (no content)\n'
  exit 0
fi
# Strip noise: CID image refs, Safe Links, MIME markers, angle-bracket URLs
body=\$(printf '%s\n' "\$body" | sed \\
  -e 's/\[cid:[^]]*\]//g' \\
  -e 's|(https://nam[0-9]*\.safelinks\.protection\.outlook\.com[^)]*)||g' \\
  -e '/<#part/d' \\
  -e '/<#\/part>/d' \\
  -e 's/<http[^>]*>//g' \\
  -e 's/(mailto:[^)]*)//g' \\
)
if command -v bat >/dev/null 2>&1; then
  printf '%s\n' "\$body" | bat --style=plain --color=always --paging=never --language=Email --terminal-width=72 2>/dev/null | head -80
else
  printf '%s\n' "\$body" | head -80
fi
PREVIEW_EOF
    chmod +x "$preview_script"

    # [3] Render list from cached JSON + launch fzf (multi-select enabled)
    local selected
    selected=$(jq -r '.[] | [
            .id,
            ([(if (.flags | contains(["Seen"])) then "" else "•" end),
              (if (.flags | contains(["Flagged"])) then "★" else "" end),
              (if .has_attachment then "+" else "" end)] | join("")),
            ((.from.name // .from.addr // "unknown") | if length > 20 then .[:17] + "..." else . end),
            ((.subject // "(no subject)") | if length > 50 then .[:47] + "..." else . end),
            (.date | split(" ")[0] // .date)
          ] | @tsv' "$cache_file" \
        | fzf --delimiter='\t' \
              --with-nth='2..' \
              --preview="$preview_script {1}" \
              --preview-window='right:60%:wrap' \
              --header="$header_line" \
              --header-lines=0 \
              --bind='ctrl-r:become(echo REPLY:{+1})' \
              --bind='ctrl-s:become(echo SUMMARIZE:{+1})' \
              --bind='ctrl-a:become(echo ARCHIVE:{+1})' \
              --bind='ctrl-d:become(echo DELETE:{+1})' \
              --bind='ctrl-t:become(echo CATCH:{+1})' \
              --bind='ctrl-f:become(echo STAR:{+1})' \
              --bind='ctrl-m:become(echo MOVE:{+1})' \
              --bind='ctrl-o:become(echo TODO:{+1})' \
              --bind='ctrl-e:become(echo EVENT:{+1})' \
              --multi \
              --ansi)

    # [4] Cleanup temp files
    rm -f "$cache_file" "$preview_script"

    # Handle selection
    if [[ -z "$selected" ]]; then
        return 0  # User pressed Escape
    fi

    # Extract action prefix and IDs
    local action="" first_line
    first_line=$(print -r -- "$selected" | head -1)

    if [[ "$first_line" == *:* && "$first_line" =~ ^[A-Z]+: ]]; then
        # Action keybind: PREFIX:id1\nPREFIX:id2... or PREFIX:id1 id2...
        action="${first_line%%:*}"
        local raw_ids="${first_line#*:}"
        local -a pick_ids=()
        # IDs may be space-separated (fzf {+1} joins with spaces)
        local pid
        for pid in ${=raw_ids}; do
            pick_ids+=("$pid")
        done
    else
        # Plain Enter: extract IDs from tab-delimited lines
        local -a pick_ids=()
        while IFS=$'\t' read -r sel_id _rest; do
            [[ -n "$sel_id" ]] && pick_ids+=("$sel_id")
        done <<< "$selected"
        local sel_count=${#pick_ids[@]}

        if [[ $sel_count -eq 1 ]]; then
            # Single Enter = read
            _em_read "${pick_ids[1]}"
            return
        fi

        # Multi-select Enter: action menu (D4)
        echo ""
        echo -e "  ${_C_BOLD}${sel_count} emails selected:${_C_NC}"
        echo -e "    ${_C_CYAN}1.${_C_NC} Delete"
        echo -e "    ${_C_CYAN}2.${_C_NC} Move"
        echo -e "    ${_C_CYAN}3.${_C_NC} Flag"
        echo -e "    ${_C_CYAN}4.${_C_NC} Catch"
        echo -e "    ${_C_DIM}q. Cancel${_C_NC}"
        printf "  Choice: "
        local choice
        read -r choice
        case "$choice" in
            1) action="DELETE" ;;
            2) action="MOVE" ;;
            3) action="FLAG" ;;
            4) action="CATCH" ;;
            *) return 0 ;;
        esac
    fi

    # Route action to handler
    case "$action" in
        REPLY)
            _em_reply "${pick_ids[1]}"
            ;;
        SUMMARIZE)
            _em_summarize "${pick_ids[1]}"
            ;;
        ARCHIVE)
            local arc_id
            local -i arc_done=0
            for arc_id in "${pick_ids[@]}"; do
                _em_hml_flags add "$arc_id" Seen && (( ++arc_done ))
            done
            (( arc_done )) && _flow_log_success "Archived ${arc_done} email(s) (marked read)"
            if (( arc_done < ${#pick_ids[@]} )); then
                _flow_log_error "Could not mark $(( ${#pick_ids[@]} - arc_done )) email(s) as read"
                return 1
            fi
            ;;
        DELETE)
            _em_delete "${pick_ids[@]}"
            ;;
        CATCH)
            local cat_id
            for cat_id in "${pick_ids[@]}"; do
                _em_catch "$cat_id"
            done
            ;;
        TODO)
            _em_todo "${pick_ids[@]}"
            ;;
        EVENT)
            _em_event "${pick_ids[@]}"
            ;;
        FLAG)
            _em_flag "${pick_ids[@]}"
            ;;
        STAR)
            local star_id
            for star_id in "${pick_ids[@]}"; do
                _em_star "$star_id"
            done
            ;;
        MOVE)
            # Need target folder — use fzf picker
            if command -v fzf &>/dev/null; then
                local move_target
                local folder_list
                folder_list=$(_em_hml_folders)
                if [[ -z "$folder_list" ]]; then
                    _flow_log_error "Could not list folders"
                    return 1
                fi
                move_target=$(print -r -- "$folder_list" | fzf --prompt="Move to: ")
                if [[ -n "$move_target" ]]; then
                    if _em_hml_move "${FLOW_EMAIL_FOLDER:-INBOX}" "$move_target" "${pick_ids[@]}"; then
                        _flow_log_success "Moved ${#pick_ids[@]} email(s) to $move_target"
                    else
                        _flow_log_error "Move failed"
                        return 1
                    fi
                fi
            else
                _flow_log_error "fzf required for folder selection"
            fi
            ;;
    esac
}

# ═══════════════════════════════════════════════════════════════════
# AI FEATURES
# ═══════════════════════════════════════════════════════════════════

_em_classify() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local msg_id="$1"
    if [[ -z "$msg_id" ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em classify <ID>${_C_NC}"
        return 1
    fi

    local content
    content=$(_em_hml_read "$msg_id" plain)
    if [[ -z "$content" ]]; then
        _flow_log_error "Could not read email #${msg_id}"
        return 1
    fi

    local category
    category=$(_em_ai_query "classify" "$(_em_ai_classify_prompt)" "$content" "" "$(_em_cache_msg_id "$msg_id")")
    if [[ -n "$category" ]]; then
        local icon
        icon=$(_em_category_icon "$category")
        echo -e "  ${icon} ${_C_BOLD}${category}${_C_NC}"
    else
        _flow_log_warning "Classification failed (no AI backend available?)"
    fi
}

_em_summarize() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local msg_id="$1"
    if [[ -z "$msg_id" ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em summarize <ID>${_C_NC}"
        return 1
    fi

    local content
    content=$(_em_hml_read "$msg_id" plain)
    if [[ -z "$content" ]]; then
        _flow_log_error "Could not read email #${msg_id}"
        return 1
    fi

    local summary
    summary=$(_em_ai_query "summarize" "$(_em_ai_summarize_prompt)" "$content" "" "$(_em_cache_msg_id "$msg_id")")
    if [[ -n "$summary" ]]; then
        echo -e "  ${_C_DIM}Summary:${_C_NC} $summary"
    else
        _flow_log_warning "Summarization failed (no AI backend available?)"
    fi
}


_em_catch() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local msg_id="$1"

    if [[ -z "$msg_id" ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em catch <ID>${_C_NC}"
        return 1
    fi

    # Get email content
    local content
    content=$(_em_hml_read "$msg_id" plain)
    if [[ -z "$content" ]]; then
        _flow_log_error "Could not read email $msg_id"
        return 1
    fi

    # AI summarize (if available)
    local summary=""
    if [[ "${FLOW_EMAIL_AI:-claude}" != "none" ]]; then
        summary=$(_em_ai_query "summarize" "$(_em_ai_summarize_prompt)" \
            "$content" "" "$(_em_cache_msg_id "$msg_id")" 2>/dev/null)
    fi

    # Fallback to subject line if AI unavailable or failed
    if [[ -z "$summary" ]]; then
        if command -v jq &>/dev/null; then
            _em_validate_msg_id "$msg_id" || return 1
            summary=$(_em_hml_list "${FLOW_EMAIL_FOLDER:-INBOX}" 100 \
                | jq -r --argjson id "$msg_id" '.[] | select(.id == $id) | .subject' 2>/dev/null)
        fi
    fi

    if [[ -z "$summary" ]]; then
        _flow_log_error "Could not generate summary for email $msg_id"
        return 1
    fi

    # Feed into catch command (if available)
    if typeset -f catch &>/dev/null; then
        catch "Email #$msg_id: $summary"
        _flow_log_success "Captured: $summary"
    else
        # Fallback: just display for manual capture
        echo -e "${_C_BOLD}Capture:${_C_NC} Email #$msg_id: $summary"
        echo -e "${_C_DIM}(catch command not available — copy manually)${_C_NC}"
    fi
}

# ═══════════════════════════════════════════════════════════════════
# DELETE / MOVE / RESTORE
# ═══════════════════════════════════════════════════════════════════

_em_delete() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_delete_help; return 0; }
    _em_require_himalaya || return $?

    local purge=false pick=false folder="" query=""
    local -a ids=()

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --purge)       purge=true; shift ;;
            --pick)        pick=true; shift ;;
            --folder|-f|--query|-q)
                # An empty value (an unset variable) must not widen the delete
                if [[ -z "$2" ]]; then
                    _flow_log_error "$1 needs a value"
                    return 1
                fi
                [[ "$1" == --folder || "$1" == -f ]] && folder="$2" || query="$2"
                shift 2 ;;
            *)             ids+=("$1"); shift ;;
        esac
    done

    local msg_id
    for msg_id in "${ids[@]}"; do
        _em_validate_msg_id "$msg_id" || return 1
    done
    if [[ ${#ids} -gt 0 ]] && [[ -n "$query" || "$pick" == true ]]; then
        _flow_log_error "Give email IDs, --query or --pick, not two of them"
        return 1
    fi

    local src_folder="${folder:-${FLOW_EMAIL_FOLDER:-INBOX}}"

    # Purge only what is already in the trash
    if [[ "$purge" == true ]]; then
        local trash_folder
        trash_folder=$(_em_hml_trash_folder) || return $?
        # Exact match: IDs belong to one folder, and "Trash" may be another one
        if [[ "$src_folder" != "$trash_folder" ]]; then
            _flow_log_error "--purge only works on emails in the trash ($trash_folder), not in $src_folder"
            echo "Move them there first with ${_C_CYAN}em delete${_C_NC}, then: ${_C_CYAN}em delete --folder \"$trash_folder\" --purge${_C_NC}"
            return 69
        fi
    fi

    # Find the emails, unless they were given by ID
    local json=""
    if [[ "$pick" == true ]]; then
        if ! command -v fzf &>/dev/null; then
            _flow_log_error "fzf required for --pick mode"
            return 1
        fi
        json=$(_em_hml_list "$src_folder" 50) || return $?
        local selected
        selected=$(print -r -- "$json" \
            | jq -r '.[] | [.id, (.from.name // .from.addr // "unknown") | tostring | .[:20]] + [(.subject // "(no subject)") | .[:50]] + [.date | split(" ")[0]] | @tsv' \
            | fzf --multi --delimiter='\t' --with-nth='2..' --header="Select emails to delete (Tab=toggle, Enter=confirm)")
        [[ -z "$selected" ]] && return 0
        local line
        for line in "${(@f)selected}"; do
            ids+=("${line%%$'\t'*}")
        done
        json=""
    elif [[ -n "$query" ]]; then
        json=$(_em_hml_search "$query" "$src_folder") || return $?
    elif [[ -n "$folder" && ${#ids} -eq 0 ]]; then
        json=$(_em_hml_list "$src_folder" 500) || return $?
    fi
    if [[ -n "$json" ]]; then
        ids=(${(f)"$(print -r -- "$json" | jq -r '.[].id')"})
        if [[ ${#ids} -eq 0 ]]; then
            [[ -n "$query" ]] && _flow_log_info "No emails matching: $query" || _flow_log_info "No emails in $folder"
            return 0
        fi
    fi

    if [[ ${#ids} -eq 0 ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em delete <ID> [<ID>...]${_C_NC}"
        echo "       ${_C_CYAN}em delete --folder <FOLDER>${_C_NC}"
        echo "       ${_C_CYAN}em delete --query \"<SEARCH>\"${_C_NC}"
        echo "       ${_C_CYAN}em delete --pick${_C_NC}"
        return 1
    fi

    local count=${#ids}
    if [[ "$purge" == true ]]; then
        [[ -n "$json" ]] && _em_delete_subjects "$count" "$json"
        if ! _em_purge_confirm "$count" "$src_folder"; then
            _flow_log_info "Cancelled"
            return 0
        fi
        _em_hml_purge "$src_folder" "${ids[@]}" || return $?
        _flow_log_success "Permanently deleted $count email(s) from $src_folder"
        return 0
    fi

    if [[ -n "$json" ]]; then
        _em_delete_confirm "$count" "$json" || return 0
    else
        printf "  Delete $count email(s)? [y/N] "
        local confirm
        read -r confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            _flow_log_info "Cancelled"
            return 0
        fi
    fi
    _em_hml_delete "$src_folder" "${ids[@]}" || return $?
    _flow_log_success "Deleted $count email(s) (moved to ${FLOW_EMAIL_TRASH_FOLDER:-trash})"
}

_em_delete_subjects() {
    # Show the first 5 subjects
    # Args: count, json_array
    local count="$1" json="$2" subj
    local -i i=0
    print -r -- "$json" | jq -r '.[:5][] | .subject // "" | if . == "" then "(no subject)" else gsub("[[:cntrl:]]"; " ") end' \
    | while IFS= read -r subj; do
        print -r -- "    ${(g::)_C_DIM}$(( ++i )). \"${subj:0:60}\"${(g::)_C_NC}"
    done
    (( count > 5 )) && echo -e "    ${_C_DIM}... and $((count - 5)) more${_C_NC}"
    return 0
}

_em_delete_confirm() {
    # Show count + first 5 subjects, prompt for confirmation
    # Args: count, json_array
    local count="$1" json="$2"
    echo ""
    echo -e "  ${_C_BOLD}Delete $count email(s)?${_C_NC}"
    _em_delete_subjects "$count" "$json"
    echo ""
    printf "  Confirm delete? [y/N] "
    local response
    read -r response
    [[ "$response" =~ ^[Yy]$ ]]
}

_em_purge_confirm() {
    # Permanent deletion requires typing full "yes"
    # Args: count, folder
    local count="$1"
    echo ""
    echo -e "  ${_C_RED}${_C_BOLD}PERMANENT DELETE${_C_NC} — $count email(s) in $2 will be irrecoverable"
    printf "  Type 'yes' to confirm: "
    local response
    read -r response
    [[ "$response" == "yes" ]]
}

_em_delete_help() {
    echo -e "
${_C_BOLD}em delete${_C_NC} — Delete emails

${_C_CYAN}em delete <ID> [<ID>...]${_C_NC}       Move email(s) to Trash
${_C_CYAN}em delete --folder <FOLDER>${_C_NC}    Delete all in folder (confirms)
${_C_CYAN}em delete --query \"<SEARCH>\"${_C_NC}  Delete matching emails (confirms)
${_C_CYAN}em delete --pick${_C_NC}               Interactive fzf multi-select
${_C_CYAN}em delete --folder <TRASH> --purge [<ID>...]${_C_NC}
                                Erase for good, only from the trash folder

${_C_DIM}Aliases: em del, em rm${_C_NC}
${_C_DIM}Safety: All deletes confirm [y/N]; --purge asks you to type 'yes'.${_C_NC}
"
}

_em_move() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_move_help; return 0; }
    _em_require_himalaya || return $?

    local src_folder="${FLOW_EMAIL_FOLDER:-INBOX}" pick=false recent=false target=""
    local -a ids=()

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --from)   shift; src_folder="$1"; shift ;;
            --pick)   pick=true; shift ;;
            --recent) recent=true; shift ;;
            *)
                if [[ "$pick" == true || "$recent" == true ]]; then
                    ids+=("$1")
                elif [[ -z "$target" ]]; then
                    target="$1"
                else
                    ids+=("$1")
                fi
                shift
                ;;
        esac
    done

    # --pick mode: fzf folder selection
    if [[ "$pick" == true ]]; then
        if ! command -v fzf &>/dev/null; then
            _flow_log_error "fzf required for --pick mode"
            return 1
        fi
        if [[ ${#ids[@]} -eq 0 ]]; then
            _flow_log_error "Email ID required with --pick"
            echo "Usage: ${_C_CYAN}em move --pick <ID> [<ID>...]${_C_NC}"
            return 1
        fi
        local folder_list
        folder_list=$(_em_hml_folders)
        if [[ -z "$folder_list" ]]; then
            _flow_log_error "Could not list folders"
            return 1
        fi
        target=$(print -r -- "$folder_list" | fzf --prompt="Move to: " --header="Select target folder")
        [[ -z "$target" ]] && return 0
    fi

    # --recent mode: quick-pick from last 3 move destinations, no fzf required
    if [[ "$recent" == true ]]; then
        if [[ ${#ids[@]} -eq 0 ]]; then
            _flow_log_error "Email ID required with --recent"
            echo "Usage: ${_C_CYAN}em move --recent <ID> [<ID>...]${_C_NC}"
            return 1
        fi
        local recent_list
        recent_list=$(_em_recent_folders_get)
        if [[ -z "$recent_list" ]]; then
            _flow_log_error "No recent folders yet — use 'em move <FOLDER> <ID>...' first"
            return 1
        fi
        echo -e "${_C_BOLD}Recent folders:${_C_NC}"
        local -a recent_arr
        recent_arr=("${(@f)recent_list}")
        local i=1 f
        for f in "${recent_arr[@]}"; do
            echo "  $i) $f"
            (( i++ ))
        done
        printf "  Select [1-%d]: " "${#recent_arr[@]}"
        local choice
        read -r choice
        if [[ ! "$choice" =~ ^[0-9]+$ ]] || (( choice < 1 || choice > ${#recent_arr[@]} )); then
            _flow_log_info "Cancelled"
            return 0
        fi
        target="${recent_arr[$choice]}"
    fi

    if [[ -z "$target" ]]; then
        _flow_log_error "Target folder required"
        echo "Usage: ${_C_CYAN}em move <FOLDER> <ID> [<ID>...]${_C_NC}"
        return 1
    fi
    if [[ ${#ids[@]} -eq 0 ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em move <FOLDER> <ID> [<ID>...]${_C_NC}"
        return 1
    fi

    # A moved email gets a new ID, so em undo looks it up by its Message-ID
    local message_ids
    ids=("${(@u)ids}")
    message_ids=$(_em_message_ids "$src_folder" "${ids[@]}")

    local rc
    _em_hml_move "$src_folder" "$target" "${ids[@]}"; rc=$?
    if (( rc != 0 && rc != 3 )); then
        _flow_log_error "Move failed"
        return 1
    fi
    if (( rc == 3 )) && [[ -n "$message_ids" ]]; then
        # Partial: himalaya does not say which emails moved, so keep only those
        # whose ID is gone from the source (another copy there may have the same
        # Message-ID)
        local left
        if left=$(_em_hml_list "$src_folder" 100); then
            message_ids=$(print -r -- "$left" | jq -r --arg message_ids "$message_ids" '
                map(.id | tostring) as $left
                | [[$ARGS.positional, ($message_ids | split(" "))] | transpose[]
                   | select(.[0] as $id | $left | index([$id]) | not) | .[1]] | join(" ")' --args "${ids[@]}")
        else
            message_ids=""
        fi
    fi
    # After a partial move too: em undo must not reverse an older action
    _em_undo_record "move" "$src_folder" "$target" "$message_ids"
    _em_recent_folders_add "$target"
    (( rc == 0 )) || return 1
    _flow_log_success "Moved ${#ids[@]} email(s) to $target"
}

_em_message_ids() {
    # Args: folder, IDs...
    # Returns: the emails' Message-IDs, space-separated, in the order of the IDs;
    #          nothing unless every one was found among the folder's last 100
    local folder="$1" json; shift
    json=$(_em_hml_list "$folder" 100) || return $?
    print -r -- "$json" | jq -r '
        . as $all
        | [$ARGS.positional[] as $id | $all[] | select((.id | tostring) == $id) | .message_id // empty | select(test("\\s") | not)]
        | if length == ($ARGS.positional | length) then join(" ") else "" end' --args "$@"
}

_em_undo_move() {
    # Args: source folder, target folder, Message-IDs...
    local src="$1" dst="$2" json; shift 2
    if [[ $# -eq 0 ]]; then
        _flow_log_error "Cannot tell which emails in $dst were moved"
        echo "Move them back by ID: ${_C_CYAN}em move --from \"$dst\" \"$src\" <ID>${_C_NC}"
        return 1
    fi
    json=$(_em_hml_list "$dst" 100) || return $?
    # Two copies of a message have the same Message-ID, and only one was moved
    if print -r -- "$json" | jq -e '
        . as $all | any($ARGS.positional[]; . as $m | [$all[] | select(.message_id == $m)] | length > 1)' --args "$@" >/dev/null; then
        _flow_log_error "$dst has more than one copy of a moved email; nothing was moved back"
        echo "Move it back by ID: ${_C_CYAN}em move --from \"$dst\" \"$src\" <ID>${_C_NC}"
        return 1
    fi
    local -a ids
    ids=(${(f)"$(print -r -- "$json" | jq -r '
        . as $all | $ARGS.positional[] as $m | $all[] | select(.message_id == $m) | .id' --args "$@")"})
    if [[ ${#ids} -ne $# ]]; then
        _flow_log_error "Found ${#ids} of the $# moved email(s) in $dst; nothing was moved back"
        return 1
    fi
    _em_hml_move "$dst" "$src" "${ids[@]}" || return $?
    _flow_log_success "Undid move: ${#ids} email(s) back to ${src}"
}

_em_move_help() {
    echo -e "
${_C_BOLD}em move${_C_NC} — Move emails between folders

${_C_CYAN}em move <FOLDER> <ID> [<ID>...]${_C_NC}         Move email(s) to folder
${_C_CYAN}em move --from <SRC> <FOLDER> <ID>${_C_NC}      Move from non-default source
${_C_CYAN}em move --pick <ID> [<ID>...]${_C_NC}           fzf folder picker
${_C_CYAN}em move --recent <ID> [<ID>...]${_C_NC}         Quick-pick from last 3 destinations

${_C_DIM}Aliases: em mv${_C_NC}
${_C_DIM}Default source: \$FLOW_EMAIL_FOLDER (${FLOW_EMAIL_FOLDER:-INBOX})${_C_NC}
${_C_DIM}Undo the last move with: em undo${_C_NC}
"
}

_em_restore() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_restore_help; return 0; }
    _em_require_himalaya || return $?

    local target="INBOX"
    local -a ids=()

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --to) shift; target="$1"; shift ;;
            *)    ids+=("$1"); shift ;;
        esac
    done

    if [[ ${#ids[@]} -eq 0 ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em restore <ID> [<ID>...] [--to <FOLDER>]${_C_NC}"
        return 1
    fi

    local trash_folder
    trash_folder=$(_em_hml_trash_folder) || return $?
    if _em_hml_move "$trash_folder" "$target" "${ids[@]}"; then
        _flow_log_success "Restored ${#ids[@]} email(s) to $target"
    else
        _flow_log_error "Restore failed"
        return 1
    fi
}

_em_restore_help() {
    echo -e "
${_C_BOLD}em restore${_C_NC} — Restore emails from Trash

${_C_CYAN}em restore <ID> [<ID>...]${_C_NC}         Move from Trash to INBOX
${_C_CYAN}em restore <ID> --to <FOLDER>${_C_NC}     Move from Trash to specific folder

${_C_DIM}Source: \$FLOW_EMAIL_TRASH_FOLDER (${FLOW_EMAIL_TRASH_FOLDER:-not set: the account's trash folder})${_C_NC}
"
}

# ═══════════════════════════════════════════════════════════════════
# FLAG / UNFLAG
# ═══════════════════════════════════════════════════════════════════

_em_flag() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    if [[ $# -eq 0 ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em flag <ID> [<ID>...]${_C_NC}"
        return 1
    fi

    local -a flag_done flag_failed
    _em_flag_each add "$@"
    local msg_id
    for msg_id in "${flag_done[@]}"; do
        _flow_log_success "Flagged email #$msg_id"
    done
    [[ ${#flag_done} -gt 0 ]] && _em_undo_record "flag" "${flag_done[*]}" "${FLOW_EMAIL_FOLDER:-INBOX}"
    [[ ${#flag_failed} -eq 0 ]] && return 0
    _flow_log_error "Could not flag: ${flag_failed[*]}"
    return 1
}

_em_flag_each() {
    # Add or remove the Flagged flag, one email at a time
    # Args: add|remove, IDs...
    # Sets: flag_done and flag_failed, which the caller declares
    local action="$1" msg_id; shift
    for msg_id in "$@"; do
        if _em_hml_flags "$action" "$msg_id" Flagged; then
            flag_done+=("$msg_id")
        else
            flag_failed+=("$msg_id")
        fi
    done
}

_em_unflag() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    if [[ $# -eq 0 ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em unflag <ID> [<ID>...]${_C_NC}"
        return 1
    fi

    local -a flag_done flag_failed
    _em_flag_each remove "$@"
    local msg_id
    for msg_id in "${flag_done[@]}"; do
        _flow_log_success "Unflagged email #$msg_id"
    done
    [[ ${#flag_done} -gt 0 ]] && _em_undo_record "unflag" "${flag_done[*]}" "${FLOW_EMAIL_FOLDER:-INBOX}"
    [[ ${#flag_failed} -eq 0 ]] && return 0
    _flow_log_error "Could not unflag: ${flag_failed[*]}"
    return 1
}

# ═══════════════════════════════════════════════════════════════════
# UNDO — single-step undo of the last star/flag/move action
# ═══════════════════════════════════════════════════════════════════

_em_undo() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_undo_help; return 0; }
    _em_require_himalaya || return $?

    local raw
    raw=$(_em_undo_get)
    if [[ -z "$raw" ]]; then
        _flow_log_info "Nothing to undo"
        return 1
    fi

    local -a parts
    parts=("${(@s:|:)raw}")
    local action="${parts[1]}"
    local -a flag_done flag_failed

    if [[ "$action" == (star|flag|unflag) ]]; then
        # An ID means a message only within its own folder
        local ids="${parts[2]}"
        local FLOW_EMAIL_FOLDER="${(j:|:)parts[3,-1]}"
        if [[ -z "$FLOW_EMAIL_FOLDER" ]]; then
            _flow_log_error "Cannot tell which folder the last $action was in; nothing was changed"
            _em_undo_clear
            return 1
        fi
    fi

    case "$action" in
        star)
            _em_star_toggle ${=ids} >/dev/null || return $?
            [[ ${#flag_done} -gt 0 ]] && _flow_log_success "Undid star toggle in ${FLOW_EMAIL_FOLDER}: ${flag_done[*]}"
            ;;
        flag)
            _em_flag_each remove ${=ids}
            [[ ${#flag_done} -gt 0 ]] && _flow_log_success "Undid flag in ${FLOW_EMAIL_FOLDER}: unflagged ${flag_done[*]}"
            ;;
        unflag)
            _em_flag_each add ${=ids}
            [[ ${#flag_done} -gt 0 ]] && _flow_log_success "Undid unflag in ${FLOW_EMAIL_FOLDER}: re-flagged ${flag_done[*]}"
            ;;
        move)
            # A Message-ID may contain the separator
            local message_ids="${(j:|:)parts[4,-1]}"
            _em_undo_move "${parts[2]}" "${parts[3]}" ${=message_ids} || return $?
            ;;
        *)
            _flow_log_error "Unrecognized undo state: $action"
            return 1
            ;;
    esac

    # Keep what is left, so em undo can be run again
    if [[ ${#flag_failed} -gt 0 ]]; then
        _em_undo_record "$action" "${flag_failed[*]}" "$FLOW_EMAIL_FOLDER"
        _flow_log_error "Could not undo: ${flag_failed[*]}"
        return 1
    fi
    _em_undo_clear
}

_em_undo_help() {
    echo -e "
${_C_BOLD}em undo${_C_NC} — Undo the last star/flag/unflag/move action

${_C_CYAN}em undo${_C_NC}   Reverse the single most recent star, flag, unflag, or move

${_C_DIM}One-step only — no multi-level undo stack. Undo window: 1 hour.${_C_NC}
"
}

# ═══════════════════════════════════════════════════════════════════
# TODO / EVENT (AI extraction + macOS integration)
# ═══════════════════════════════════════════════════════════════════

_em_todo() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    if [[ $# -eq 0 ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em todo <ID> [<ID>...]${_C_NC}"
        return 1
    fi

    local msg_id
    for msg_id in "$@"; do
        local content
        content=$(_em_hml_read "$msg_id" plain)
        if [[ -z "$content" ]]; then
            _flow_log_error "Could not read email #$msg_id"
            continue
        fi

        # AI extract action items
        local items=""
        if [[ "${FLOW_EMAIL_AI:-claude}" != "none" ]]; then
            items=$(_em_ai_query "todo" "$(_em_ai_todo_prompt)" \
                "$content" "" "$(_em_cache_msg_id "$msg_id")" 2>/dev/null)
        fi

        # Fallback to subject line
        if [[ -z "$items" || "$items" == "NONE" ]]; then
            local subj=""
            if command -v jq &>/dev/null; then
                _em_validate_msg_id "$msg_id" || continue
                subj=$(_em_hml_list "${FLOW_EMAIL_FOLDER:-INBOX}" 100 \
                    | jq -r --argjson id "$msg_id" '.[] | select(.id == $id) | .subject' 2>/dev/null)
            fi
            if [[ -n "$subj" ]]; then
                items="Follow up on: $subj"
            else
                _flow_log_warning "No action items found in email #$msg_id"
                continue
            fi
        fi

        # Display extracted items
        echo ""
        echo -e "  ${_C_BOLD}Action items from email #$msg_id:${_C_NC}"
        local line_num=0
        while IFS= read -r item; do
            [[ -z "$item" ]] && continue
            (( line_num++ ))
            echo -e "    ${_C_CYAN}$line_num.${_C_NC} $item"

            # Feed into catch command
            if typeset -f catch &>/dev/null; then
                catch "Email #$msg_id: $item"
            fi
        done <<< "$items"

        # Reminders.app prompt (macOS only)
        if [[ "$(uname)" == "Darwin" ]]; then
            echo ""
            printf "  Add to Reminders.app? [y/N] "
            local response
            read -r response
            if [[ "$response" =~ ^[Yy]$ ]]; then
                while IFS= read -r item; do
                    [[ -z "$item" ]] && continue
                    _em_create_reminder "$item"
                done <<< "$items"
                _flow_log_success "Added to Reminders.app"
            fi
        fi
    done
}

_em_event() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    if [[ $# -eq 0 ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em event <ID> [<ID>...]${_C_NC}"
        return 1
    fi

    local msg_id
    for msg_id in "$@"; do
        local content
        content=$(_em_hml_read "$msg_id" plain)
        if [[ -z "$content" ]]; then
            _flow_log_error "Could not read email #$msg_id"
            continue
        fi

        # AI extract events
        local result=""
        if [[ "${FLOW_EMAIL_AI:-claude}" != "none" ]]; then
            result=$(_em_ai_query "schedule" "$(_em_ai_schedule_prompt)" \
                "$content" "" "$(_em_cache_msg_id "$msg_id")" 2>/dev/null)
        fi

        if [[ -z "$result" ]]; then
            _flow_log_warning "Could not extract events from email #$msg_id"
            continue
        fi

        # Parse events JSON
        local event_count
        event_count=$(print -r -- "$result" | jq '.events | length' 2>/dev/null)
        if [[ -z "$event_count" || "$event_count" -eq 0 ]]; then
            _flow_log_info "No events found in email #$msg_id"
            continue
        fi

        echo ""
        echo -e "  ${_C_BOLD}Events from email #$msg_id:${_C_NC}"
        local i title edate etime duration location etype
        for (( i=0; i < event_count; i++ )); do
            title=$(print -r -- "$result" | jq -r ".events[$i].title // \"(untitled)\"" 2>/dev/null)
            edate=$(print -r -- "$result" | jq -r ".events[$i].date // \"TBD\"" 2>/dev/null)
            etime=$(print -r -- "$result" | jq -r ".events[$i].time // \"\"" 2>/dev/null)
            duration=$(print -r -- "$result" | jq -r ".events[$i].duration_minutes // \"\"" 2>/dev/null)
            location=$(print -r -- "$result" | jq -r ".events[$i].location // \"\"" 2>/dev/null)
            etype=$(print -r -- "$result" | jq -r ".events[$i].type // \"event\"" 2>/dev/null)

            echo -e "    ${_C_CYAN}$((i+1)).${_C_NC} ${_C_BOLD}$title${_C_NC}"
            echo -e "       ${_C_DIM}Date: $edate${etime:+  Time: $etime}${duration:+  ($duration min)}${_C_NC}"
            [[ -n "$location" && "$location" != "null" ]] && echo -e "       ${_C_DIM}Location: $location${_C_NC}"
            echo -e "       ${_C_DIM}Type: $etype${_C_NC}"

            # Feed into catch command
            if typeset -f catch &>/dev/null; then
                catch "Email #$msg_id: $title on $edate${etime:+ at $etime}"
            fi
        done

        # Calendar.app prompt (macOS only)
        if [[ "$(uname)" == "Darwin" ]]; then
            echo ""
            printf "  Add to Calendar.app? [y/N] "
            local response
            read -r response
            if [[ "$response" =~ ^[Yy]$ ]]; then
                for (( i=0; i < event_count; i++ )); do
                    title=$(print -r -- "$result" | jq -r ".events[$i].title // \"(untitled)\"" 2>/dev/null)
                    edate=$(print -r -- "$result" | jq -r ".events[$i].date // \"\"" 2>/dev/null)
                    etime=$(print -r -- "$result" | jq -r ".events[$i].time // \"09:00\"" 2>/dev/null)
                    duration=$(print -r -- "$result" | jq -r ".events[$i].duration_minutes // 60" 2>/dev/null)
                    location=$(print -r -- "$result" | jq -r ".events[$i].location // \"\"" 2>/dev/null)
                    _em_create_calendar_event "$title" "$edate" "$etime" "$duration" "$location"
                done
                _flow_log_success "Added to Calendar.app"
            fi
        fi
    done
}

# ═══════════════════════════════════════════════════════════════════
# macOS INTEGRATION HELPERS
# ═══════════════════════════════════════════════════════════════════

_em_create_reminder() {
    # Create a reminder in macOS Reminders.app (default list)
    # Args: title
    local title="${1//\"/\'}"
    [[ "$(uname)" != "Darwin" ]] && return 1
    osascript -e "tell application \"Reminders\" to make new reminder with properties {name:\"$title\"}" 2>/dev/null
}

_em_create_calendar_event() {
    # Create an event in macOS Calendar.app (default calendar)
    # Args: title, date (YYYY-MM-DD), time (HH:MM), duration_minutes, location
    local title="$1" edate="$2" etime="${3:-09:00}" duration="${4:-60}" location="${5:-}"
    [[ "$(uname)" != "Darwin" ]] && return 1

    # Convert YYYY-MM-DD + HH:MM to component strings
    local month day year hour minute
    year="${edate%%-*}"
    local rest="${edate#*-}"
    month="${rest%%-*}"
    day="${rest#*-}"
    hour="${etime%%:*}"
    minute="${etime#*:}"

    local end_minute=$(( (10#$hour * 60 + 10#$minute + duration) % 1440 ))
    local end_hour=$(( end_minute / 60 ))
    end_minute=$(( end_minute % 60 ))

    # Security: pass all values as argv arguments (injection-safe)
    osascript - "$title" "$year" "$month" "$day" "$hour" "$minute" \
        "$end_hour" "$end_minute" "$location" <<'APPLESCRIPT' 2>/dev/null
on run argv
    set eventTitle to item 1 of argv
    set yr to item 2 of argv as integer
    set mo to item 3 of argv as integer
    set dy to item 4 of argv as integer
    set hr to item 5 of argv as integer
    set mn to item 6 of argv as integer
    set endHr to item 7 of argv as integer
    set endMn to item 8 of argv as integer
    set loc to item 9 of argv

    tell application "Calendar"
        set startDate to current date
        set year of startDate to yr
        set month of startDate to mo
        set day of startDate to dy
        set hours of startDate to hr
        set minutes of startDate to mn
        set seconds of startDate to 0
        set endDate to current date
        set year of endDate to yr
        set month of endDate to mo
        set day of endDate to dy
        set hours of endDate to endHr
        set minutes of endDate to endMn
        set seconds of endDate to 0
        tell (first calendar whose name is not missing value)
            set newEvent to make new event with properties {summary:eventTitle, start date:startDate, end date:endDate}
            if loc is not "" then
                set location of newEvent to loc
            end if
        end tell
    end tell
end run
APPLESCRIPT
}

_em_respond() {
    # Batch respond: classify → draft → edit in $EDITOR → confirm send
    # Same flow as `em reply` but loops through actionable emails

    # Help check before dependency gate (help should always work)
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_respond_help; return 0; }

    _em_require_himalaya || return $?
    local count=10
    local folder="$FLOW_EMAIL_FOLDER"
    local dry_run=false

    local review_mode=false

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --count|-n)    shift; count="$1"; shift ;;
            --folder|-f)   shift; folder="$1"; shift ;;
            --dry-run)     dry_run=true; shift ;;
            --review|-R)   review_mode=true; shift ;;
            --clear)       _em_cache_clear; return ;;
            *)             shift ;;
        esac
    done

    if [[ "$review_mode" == "true" ]]; then
        echo -e "${_C_BOLD}em respond --review${_C_NC} ${_C_DIM}— reviewing cached drafts in ${folder}${_C_NC}"
    else
        echo -e "${_C_BOLD}em respond${_C_NC} ${_C_DIM}— scanning ${count} emails in ${folder}${_C_NC}"
    fi
    echo -e "${_C_DIM}$(printf '%.0s━' {1..60})${_C_NC}"

    local messages rc
    messages=$(_em_hml_list "$folder" "$count"); rc=$?
    [[ -z "$messages" && $rc -ne 0 ]] && return $rc
    if [[ -z "$messages" || "$messages" == "[]" ]]; then
        _flow_log_info "No messages in $folder"
        return 0
    fi

    # Collect into arrays (avoids subshell variable loss)
    local -a msg_ids=() msg_subjects=() msg_froms=() msg_tos=()
    local msg_count
    msg_count=$(print -r -- "$messages" | jq 'length')

    local i
    for (( i=0; i < msg_count; i++ )); do
        msg_ids+=($(print -r -- "$messages" | jq -r ".[$i].id"))
        msg_subjects+=("$(print -r -- "$messages" | jq -r ".[$i].subject // \"(no subject)\"" | head -c 50)")
        msg_froms+=("$(print -r -- "$messages" | jq -r ".[$i].from.name // .[$i].from.addr // \"unknown\"" | head -c 25)")
        msg_tos+=("$(print -r -- "$messages" | jq -r ".[$i].to.addr // empty" 2>/dev/null)")
    done

    local -a actionable_ids=() actionable_cats=()
    local total=${#msg_ids[@]}

    # Declare all loop variables once to avoid ZSH local re-declaration leak
    local idx mid from subj content category icon cached_draft to_addrs
    local found=0 non_actionable=0 actionable_count=0 proceed
    local -a listserv_flags=()

    if [[ "$review_mode" == "true" ]]; then
        # Review mode: skip classification, find emails with cached drafts
        echo ""
        for (( idx=1; idx <= total; idx++ )); do
            mid="${msg_ids[$idx]}"
            from="${msg_froms[$idx]}"
            subj="${msg_subjects[$idx]}"

            cached_draft=$(_em_cache_get "drafts" "$(_em_cache_msg_id "$mid" "$folder")" 2>/dev/null)
            if [[ $? -eq 0 && -n "$cached_draft" ]]; then
                (( found++ ))
                echo -e "  ${_C_GREEN}✓${_C_NC} #${mid}  ${from}  ${_C_DIM}${subj:0:35}${_C_NC}"
                actionable_ids+=("$mid")
                actionable_cats+=("cached")
            fi
        done

        actionable_count=${#actionable_ids[@]}
        echo ""
        echo -e "${_C_DIM}$(printf '%.0s━' {1..60})${_C_NC}"
        echo -e "  ${_C_GREEN}${actionable_count} cached drafts${_C_NC} found in ${total} emails"

        if [[ $actionable_count -eq 0 ]]; then
            _flow_log_info "No cached drafts to review"
            _flow_log_info "Generate drafts first: ${_C_CYAN}em respond${_C_NC}"
            return 0
        fi

        if [[ "$dry_run" == "true" ]]; then
            _flow_log_info "Dry run — no drafts opened"
            return 0
        fi
    else
        # Normal mode: classify all emails (Phase 1)
        echo ""

        for (( idx=1; idx <= total; idx++ )); do
            mid="${msg_ids[$idx]}"
            from="${msg_froms[$idx]}"
            subj="${msg_subjects[$idx]}"
            to_addrs="${msg_tos[$idx]}"

            printf "  ${_C_DIM}[%d/%d]${_C_NC} %-25s " "$idx" "$total" "$from"

            # Skip listserv / campus-wide emails (never auto-respond)
            if [[ "$to_addrs" == *"@LIST."* || "$to_addrs" == *"@list."* || "$to_addrs" == *"-L@"* ]]; then
                echo -e "${_C_DIM}${_C_YELLOW}L${_C_NC} ${_C_DIM}listserv — skip${_C_NC}"
                (( non_actionable++ ))
                continue
            fi

            content=$(_em_hml_read "$mid" plain "$folder")
            if [[ -z "$content" ]]; then
                echo -e "${_C_DIM}(empty)${_C_NC}"
                continue
            fi

            category=$(_em_ai_query "classify" "$(_em_ai_classify_prompt)" "$content" "" "$(_em_cache_msg_id "$mid" "$folder")" 2>/dev/null)
            # Normalize AI response: first line, trimmed, lowercase
            category="${category%%$'\n'*}"
            category="${category## }"
            category="${category%% }"
            category="${(L)category}"
            icon=$(_em_category_icon "$category")

            case "$category" in
                newsletter|automated|admin-info|vendor|spam)
                    echo -e "${_C_DIM}${icon} ${category} — skip${_C_NC}"
                    (( non_actionable++ ))
                    ;;
                *)
                    echo -e "${_C_GREEN}${icon} ${category}${_C_NC} ${_C_DIM}${subj:0:30}${_C_NC}"
                    actionable_ids+=("$mid")
                    actionable_cats+=("$category")
                    # Track if To: was a listserv (for warning in Phase 2)
                    if [[ "$to_addrs" == *"LIST"* || "$to_addrs" == *"list"* ]]; then
                        listserv_flags+=("true")
                    else
                        listserv_flags+=("false")
                    fi
                    ;;
            esac
        done

        actionable_count=${#actionable_ids[@]}
        echo ""
        echo -e "${_C_DIM}$(printf '%.0s━' {1..60})${_C_NC}"
        echo -e "  ${_C_GREEN}${actionable_count} actionable${_C_NC}  ${_C_DIM}${non_actionable} skipped${_C_NC}  of ${total} total"

        if [[ $actionable_count -eq 0 ]]; then
            _flow_log_info "Nothing to respond to"
            return 0
        fi

        if [[ "$dry_run" == "true" ]]; then
            _flow_log_info "Dry run — no drafts generated"
            return 0
        fi
    fi

    # Phase 2: For each actionable email → draft → $EDITOR → confirm send
    echo ""
    if [[ "$review_mode" == "true" ]]; then
        printf "  Review ${actionable_count} cached drafts? [Y/n] "
    else
        printf "  Proceed to draft ${actionable_count} replies? [Y/n] "
    fi
    read -r proceed
    if [[ "$proceed" =~ ^[Nn]$ ]]; then
        return 0
    fi

    local sent=0 queued=0 skipped_drafts=0 queued_text=""
    local cat draft cont
    for (( idx=1; idx <= actionable_count; idx++ )); do
        mid="${actionable_ids[$idx]}"
        cat="${actionable_cats[$idx]}"
        icon=$(_em_category_icon "$cat")

        echo ""
        echo -e "${_C_BOLD}Reply ${idx}/${actionable_count}${_C_NC}  ${icon} ${cat}  ${_C_DIM}#${mid}${_C_NC}"
        echo -e "${_C_DIM}$(printf '%.0s─' {1..60})${_C_NC}"

        # Warn about listserv replies
        if [[ "${listserv_flags[$idx]}" == "true" ]]; then
            echo -e "  ${_C_YELLOW}⚠ WARNING: This email was sent to a mailing list${_C_NC}"
            echo -e "  ${_C_YELLOW}  Replying may go to ALL list members. Review carefully.${_C_NC}"
        fi

        # Show original email snippet
        content=$(_em_hml_read "$mid" plain "$folder")
        echo -e "${_C_DIM}$(print -r -- "$content" | head -5)${_C_NC}"
        echo -e "${_C_DIM}$(printf '%.0s─' {1..60})${_C_NC}"

        if [[ "$review_mode" == "true" ]]; then
            # Review mode: use cached draft (already verified to exist)
            draft=$(_em_cache_get "drafts" "$(_em_cache_msg_id "$mid" "$folder")" 2>/dev/null)
            _flow_log_success "Cached draft loaded — opening in \$EDITOR"
        else
            # Normal mode: generate AI draft
            _flow_log_info "Generating AI draft..."
            draft=$(_em_ai_query "draft" "$(_em_ai_draft_prompt)" "$content" "" "$(_em_cache_msg_id "$mid" "$folder")" 2>/dev/null)

            if [[ -z "$draft" ]]; then
                _flow_log_warning "AI draft unavailable — opening blank reply"
            else
                _flow_log_success "Draft ready — opening in \$EDITOR"
            fi
        fi

        # Open reply in $EDITOR (same as em reply)
        _em_draft_from_message reply "$mid" "$folder" "$draft" "" true
        rc=$?

        case $rc in
            0) _em_cache_invalidate "$(_em_cache_msg_id "$mid" "$folder")"
               if [[ "${_em_draft[queued]}" == true ]]; then (( ++queued )); else (( ++sent )); fi ;;
            2) (( ++skipped_drafts )) ;;
            130) return 130 ;;
            *) _flow_log_warning "Reply failed (rc=$rc)"
               (( ++skipped_drafts )) ;;
        esac

        # Continue prompt (unless last one)
        if [[ $idx -lt $actionable_count ]]; then
            echo ""
            printf "  Continue to next? [Y/n/q] "
            read -r cont
            if [[ "$cont" =~ ^[NnQq]$ ]]; then
                (( skipped_drafts += actionable_count - idx ))
                break
            fi
        fi
    done

    # Summary
    (( queued )) && queued_text="${queued} queued  "
    echo ""
    echo -e "${_C_DIM}$(printf '%.0s━' {1..60})${_C_NC}"
    echo -e "  ${_C_GREEN}${sent} replied${_C_NC}  ${queued_text}${_C_DIM}${skipped_drafts} skipped${_C_NC}"
}

_em_respond_help() {
    echo -e "
${_C_BOLD}em respond${_C_NC} — Batch reply to actionable emails

${_C_CYAN}em respond${_C_NC}              Classify → draft → edit in \$EDITOR → send
${_C_CYAN}em respond --review|-R${_C_NC}  Review/send cached drafts (skip classification)
${_C_CYAN}em respond -n 5${_C_NC}         Process 5 emails (default: 10)
${_C_CYAN}em respond --dry-run${_C_NC}    Classify only (no drafts, no \$EDITOR)
${_C_CYAN}em respond --clear${_C_NC}      Clear AI cache

${_C_DIM}Flow: scan → classify → [actionable?] → AI draft → \$EDITOR → confirm send${_C_NC}
${_C_DIM}Review: scan → find cached drafts → \$EDITOR → confirm send${_C_NC}
${_C_DIM}Non-actionable (auto-skipped): newsletter, automated, admin-info, vendor${_C_NC}
${_C_DIM}Listserv emails (*@LIST.*) are always skipped; warnings shown if actionable${_C_NC}
${_C_DIM}Safety: every send requires explicit [y/N] confirmation${_C_NC}
"
}

# ═══════════════════════════════════════════════════════════════════
# ORGANIZE — star, move, thread, snooze, digest
# ═══════════════════════════════════════════════════════════════════

_em_star() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    if [[ $# -eq 0 ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em star <ID> [<ID>...]${_C_NC}"
        return 1
    fi

    local -a flag_done flag_failed
    _em_star_toggle "$@" || return $?
    [[ ${#flag_done} -gt 0 ]] && _em_undo_record "star" "${flag_done[*]}" "${FLOW_EMAIL_FOLDER:-INBOX}"
    [[ ${#flag_failed} -eq 0 ]] && return 0
    _flow_log_error "Could not change: ${flag_failed[*]}"
    return 1
}

_em_star_toggle() {
    # Star the unstarred and unstar the starred
    # Args: IDs...
    # Sets: flag_done and flag_failed, which the caller declares
    # Returns: non-zero, with nothing changed, if the flags cannot be read

    # Fetch the folder's envelope list once so every ID toggles against the
    # same consistent snapshot (mixed starting states -> mixed correct end
    # states, independent of each other).
    local envelopes rc
    envelopes=$(_em_hml_list "${FLOW_EMAIL_FOLDER:-INBOX}" 100); rc=$?
    [[ -z "$envelopes" && $rc -ne 0 ]] && return $rc

    local msg_id flags
    for msg_id in "$@"; do
        flags=$(print -r -- "$envelopes" \
            | jq -r --arg id "$msg_id" '.[] | select(.id == ($id | tonumber)) | .flags | join(",")' 2>/dev/null)

        if [[ "$flags" == *"Flagged"* ]]; then
            _em_hml_flags remove "$msg_id" Flagged || { flag_failed+=("$msg_id"); continue }
            echo -e "  ${_C_DIM}☆${_C_NC} Unstarred #${msg_id}"
        else
            _em_hml_flags add "$msg_id" Flagged || { flag_failed+=("$msg_id"); continue }
            echo -e "  ${_C_YELLOW}★${_C_NC} Starred #${msg_id}"
        fi
        flag_done+=("$msg_id")
    done
    return 0
}

_em_starred() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local folder="${1:-INBOX}"

    echo -e "${_C_BOLD}★ Starred emails${_C_NC} ${_C_DIM}(${folder})${_C_NC}"
    echo -e "${_C_DIM}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_C_NC}"

    local json rc
    json=$(_em_hml_list "$folder" 100); rc=$?
    [[ -z "$json" && $rc -ne 0 ]] && return $rc
    json=$(print -r -- "$json" | jq '[.[] | select(.flags | contains(["Flagged"]))]')

    if [[ -z "$json" || "$json" == "[]" || "$json" == "null" ]]; then
        echo -e "  ${_C_DIM}No starred emails${_C_NC}"
        return 0
    fi

    print -r -- "$json" | _em_render_inbox_json

    local count
    count=$(print -r -- "$json" | jq 'length' 2>/dev/null)
    echo -e "\n  ${_C_DIM}${count:-0} starred${_C_NC}"
}

_em_thread() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local msg_id="$1"
    if [[ -z "$msg_id" ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em thread <ID>${_C_NC}"
        return 1
    fi

    local folder="${FLOW_EMAIL_FOLDER:-INBOX}"

    # Get headers of the target message
    local headers
    headers=$(_em_hml_headers "$msg_id" "$folder")
    if [[ -z "$headers" ]]; then
        _flow_log_error "Could not read headers for #${msg_id}"
        return 1
    fi

    # Extract threading headers (unfold RFC 822 continuation lines)
    local unfolded
    unfolded=$(print -r -- "$headers" | awk '
        /^[^ \t]/ { if (line) print line; line=$0; next }
        /^[ \t]/  { line=line " " substr($0, 2); next }
        END       { if (line) print line }
    ')
    local message_id in_reply_to references
    message_id=$(print -r -- "$unfolded" | grep -i '^Message-ID:' | head -1 | sed 's/^[^:]*: *//; s/\r$//')
    in_reply_to=$(print -r -- "$unfolded" | grep -i '^In-Reply-To:' | head -1 | sed 's/^[^:]*: *//; s/\r$//')
    references=$(print -r -- "$unfolded" | grep -i '^References:' | head -1 | sed 's/^[^:]*: *//; s/\r$//')

    # Build search set: all Message-IDs from References + current + In-Reply-To
    local -a thread_ids=()
    if [[ -n "$references" ]]; then
        # References contains space-separated Message-IDs
        local ref
        for ref in ${(z)references}; do
            thread_ids+=("$ref")
        done
    fi
    [[ -n "$in_reply_to" ]] && thread_ids+=("$in_reply_to")
    [[ -n "$message_id" ]] && thread_ids+=("$message_id")

    # Remove duplicates
    thread_ids=(${(u)thread_ids})

    if [[ ${#thread_ids[@]} -le 1 ]]; then
        echo -e "  ${_C_DIM}No thread found — this appears to be a standalone message${_C_NC}"
        return 0
    fi

    echo -e "${_C_BOLD}Thread for #${msg_id}${_C_NC}"
    echo -e "${_C_DIM}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_C_NC}"

    # Fetch all envelopes and match by subject similarity (fallback)
    # Since IMAP search by Message-ID is unreliable, we search by subject
    local subject
    subject=$(print -r -- "$unfolded" | grep -i '^Subject:' | head -1 | sed 's/^[^:]*: *//; s/\r$//')
    # Strip Re:/Fwd: prefixes for search
    local base_subject="${subject}"
    base_subject="${base_subject#Re: }"
    base_subject="${base_subject#RE: }"
    base_subject="${base_subject#Fwd: }"
    base_subject="${base_subject#FW: }"

    local json rc
    json=$(_em_hml_search "$base_subject" "$folder")

    # Filter search results to match exact subject (IMAP keyword search is broad)
    if [[ -n "$json" && "$json" != "[]" ]]; then
        json=$(print -r -- "$json" | jq --arg subj "$base_subject" '
            [.[] | select(.subject | ascii_downcase | contains($subj | ascii_downcase))]' 2>/dev/null)
    fi

    if [[ -z "$json" || "$json" == "[]" ]]; then
        # Fallback: list recent and filter
        json=$(_em_hml_list "$folder" 100); rc=$?
        [[ -z "$json" && $rc -ne 0 ]] && return $rc
        json=$(print -r -- "$json" | jq --arg subj "$base_subject" '
            [.[] | select(.subject | ascii_downcase | contains($subj | ascii_downcase))]')
    fi

    if [[ -z "$json" || "$json" == "[]" ]]; then
        echo -e "  ${_C_DIM}Could not find related messages${_C_NC}"
        return 0
    fi

    # Display thread as chronological list with current message highlighted
    print -r -- "$json" | jq -r '
        sort_by(.date) | .[] |
        [.id, .from.name // .from.addr // "unknown", .subject // "(no subject)", (.date | split(" ")[0] // .date)] | join("|")' \
    | while IFS='|' read -r tid tfrom tsubj tdate; do
        if [[ "$tid" == "$msg_id" ]]; then
            echo -e "  ${_C_YELLOW}→${_C_NC} ${_C_BOLD}#${tid}${_C_NC}  ${tfrom}  ${_C_DIM}${tdate}${_C_NC}"
            echo -e "    ${_C_BOLD}${tsubj}${_C_NC}"
        else
            echo -e "    ${_C_DIM}#${tid}${_C_NC}  ${tfrom}  ${_C_DIM}${tdate}${_C_NC}"
            echo -e "    ${_C_DIM}${tsubj}${_C_NC}"
        fi
    done

    local thread_count
    thread_count=$(print -r -- "$json" | jq 'length' 2>/dev/null)
    echo -e "\n  ${_C_DIM}${thread_count:-0} messages in thread${_C_NC}"
}

_em_snooze() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local msg_id="$1" time_spec="$2"

    if [[ -z "$msg_id" ]]; then
        _flow_log_error "Email ID and time required"
        echo "Usage: ${_C_CYAN}em snooze <ID> <time>${_C_NC}"
        echo "  Times: ${_C_DIM}2h, 4h, tomorrow, monday, 1d, 3d${_C_NC}"
        return 1
    fi

    if [[ -z "$time_spec" ]]; then
        _flow_log_error "Snooze time required"
        echo "  Times: ${_C_DIM}2h, 4h, tomorrow, monday, 1d, 3d${_C_NC}"
        return 1
    fi

    # Parse time spec → epoch timestamp
    local wake_epoch
    wake_epoch=$(_em_snooze_parse_time "$time_spec")
    if [[ -z "$wake_epoch" || "$wake_epoch" == "0" ]]; then
        _flow_log_error "Could not parse time: $time_spec"
        echo "  Valid: ${_C_DIM}2h, 4h, tomorrow, monday, tuesday, 1d, 3d, 1w${_C_NC}"
        return 1
    fi

    local folder="${FLOW_EMAIL_FOLDER:-INBOX}"
    local wake_display
    wake_display=$(date -r "$wake_epoch" "+%Y-%m-%d %H:%M" 2>/dev/null)

    # Get subject for display
    _em_validate_msg_id "$msg_id" || return 1
    local json subject
    json=$(_em_hml_list "$folder" 100) || return $?
    subject=$(print -r -- "$json" | jq -r --argjson id "$msg_id" '.[] | select(.id == $id) | .subject // "(no subject)"')

    # Write the reminder first, so a file problem stops this before the move
    local snooze_dir="${HOME}/.flow/email-snooze"
    local pending_file="${snooze_dir}/pending.json" now_epoch tmp_file
    now_epoch=$(date +%s)
    if ! mkdir -p "$snooze_dir" || ! tmp_file=$(mktemp "${snooze_dir}/pending-XXXXXX"); then
        _flow_log_error "Cannot write to $snooze_dir; email #${msg_id} was not snoozed"
        return 1
    fi
    setopt localoptions localtraps
    trap "command rm -f ${(q)tmp_file}" INT TERM
    [[ -s "$pending_file" ]] || echo '[]' > "$pending_file"
    # -s: a file with only blank lines counts as an empty list
    local -a add_reminder=(jq -s --arg id "$msg_id" --arg subject "$subject" --arg folder "$folder"
        --argjson wake "$wake_epoch" --argjson created "$now_epoch" --arg time_spec "$time_spec"
        'if length == 0 then [] elif length == 1 and (.[0] | type) == "array" then .[0] else error("not a list") end
         | . + [{id: $id, subject: $subject, folder: $folder, wake: $wake, created: $created, time_spec: $time_spec}]'
        "$pending_file")
    if ! "${add_reminder[@]}" > "$tmp_file"; then
        command rm -f "$tmp_file"
        _flow_log_error "Cannot update $pending_file; email #${msg_id} was not snoozed"
        return 1
    fi

    if ! _em_snooze_move "$folder" "$msg_id"; then
        command rm -f "$tmp_file"
        _flow_log_error "Email #${msg_id} was not snoozed"
        return 1
    fi
    # Add it again: another em snooze may have written the file during the move
    if ! "${add_reminder[@]}" > "$tmp_file" || ! command mv -f "$tmp_file" "$pending_file"; then
        command rm -f "$tmp_file"
        _flow_log_error "Email #${msg_id} was moved to Snoozed, but its reminder was not saved"
        return 1
    fi

    echo -e "  ${_C_MAGENTA}💤${_C_NC} Snoozed #${msg_id} until ${_C_CYAN}${wake_display}${_C_NC}"
    [[ -n "$subject" ]] && print -r -- "  ${(g::)_C_DIM}${subject}${(g::)_C_NC}"

    # Schedule notification (if terminal-notifier available)
    if command -v terminal-notifier &>/dev/null; then
        local delay=$(( wake_epoch - now_epoch ))
        if (( delay > 0 )); then
            # Sanitize subject: strip non-printable chars, truncate to 100 chars
            local safe_subject="${subject//[^[:print:]]/}"
            safe_subject="${safe_subject:0:100}"
            (sleep "$delay" && terminal-notifier \
                -title "Snoozed Email" \
                -message "${safe_subject:-Email #${msg_id}}" \
                -sound default) &>/dev/null &!
        fi
    fi
}

_em_snooze_move() {
    # Move an email to the Snoozed folder, creating the folder if it is missing
    # Args: folder, message_id
    local folder="$1" msg_id="$2" problem folders
    problem=$(_em_hml_move "$folder" "Snoozed" "$msg_id" 2>&1) && return 0
    if folders=$(_em_hml_folders 2>/dev/null) && [[ -z "${(M)${(@f)folders}:#Snoozed}" ]]; then
        _em_hml_folder_create "Snoozed" || return $?
        _em_hml_move "$folder" "Snoozed" "$msg_id"
        return $?
    fi
    print -r -- "$problem" >&2
    return 1
}

_em_snoozed() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    local snooze_dir="${HOME}/.flow/email-snooze"
    local pending_file="${snooze_dir}/pending.json"

    if [[ ! -f "$pending_file" ]]; then
        echo -e "  ${_C_DIM}No snoozed emails${_C_NC}"
        return 0
    fi

    local count
    count=$(jq 'length' "$pending_file" 2>/dev/null)

    if [[ -z "$count" || "$count" == "0" ]]; then
        echo -e "  ${_C_DIM}No snoozed emails${_C_NC}"
        return 0
    fi

    echo -e "${_C_BOLD}💤 Snoozed emails${_C_NC}"
    echo -e "${_C_DIM}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_C_NC}"

    local now_epoch
    now_epoch=$(date +%s)

    local wake_display
    jq -r '.[] | [.id, .subject // "(no subject)", (.wake | tostring), .time_spec] | join("|")' "$pending_file" \
    | while IFS='|' read -r sid ssubj swake stime; do
        wake_display=$(date -r "$swake" "+%Y-%m-%d %H:%M" 2>/dev/null)
        if (( swake <= now_epoch )); then
            echo -e "  ${_C_YELLOW}⏰${_C_NC} #${sid}  ${_C_BOLD}READY${_C_NC}  ${_C_DIM}${ssubj:0:40}${_C_NC}"
        else
            echo -e "  ${_C_MAGENTA}💤${_C_NC} #${sid}  ${wake_display}  ${_C_DIM}${ssubj:0:40}${_C_NC}"
        fi
    done

    echo -e "\n  ${_C_DIM}${count} snoozed${_C_NC}"
}

_em_digest() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local period="today" count=50
    local folder="${FLOW_EMAIL_FOLDER:-INBOX}"

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --week|-w)   period="week"; shift ;;
            --all|-a)    period="all"; shift ;;
            -n)          shift; count="$1"; shift ;;
            *)           shift ;;
        esac
    done

    echo -e "${_C_BOLD}em digest${_C_NC} ${_C_DIM}— ${period}'s email summary${_C_NC}"
    echo -e "${_C_DIM}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_C_NC}"

    # Fetch emails
    local json rc
    json=$(_em_hml_list "$folder" "$count"); rc=$?
    [[ -z "$json" && $rc -ne 0 ]] && return $rc

    if [[ -z "$json" || "$json" == "[]" ]]; then
        echo -e "  ${_C_DIM}No emails in ${folder}${_C_NC}"
        return 0
    fi

    # Filter by date if needed
    local today_str week_ago_str
    today_str=$(date "+%Y-%m-%d")
    week_ago_str=$(date -v-7d "+%Y-%m-%d" 2>/dev/null)

    if [[ "$period" == "today" ]]; then
        json=$(print -r -- "$json" | jq --arg today "$today_str" \
            '[.[] | select(.date | split(" ")[0] == $today)]' 2>/dev/null)
    elif [[ "$period" == "week" ]]; then
        json=$(print -r -- "$json" | jq --arg since "$week_ago_str" \
            '[.[] | select(.date | split(" ")[0] >= $since)]' 2>/dev/null)
    fi

    local total
    total=$(print -r -- "$json" | jq 'length' 2>/dev/null)

    if [[ -z "$total" || "$total" == "0" ]]; then
        echo -e "  ${_C_GREEN}No emails ${period}${_C_NC}"
        return 0
    fi

    # If AI is available, do AI-powered grouping
    if [[ "${FLOW_EMAIL_AI:-claude}" != "none" ]]; then
        # Build a summary of all emails for batch classification
        local email_list
        email_list=$(print -r -- "$json" | jq -r '.[] | "#\(.id) | \(.from.name // .from.addr) | \(.subject // "(no subject)")"')

        local ai_result
        ai_result=$(_em_ai_query "classify" \
            "Group these emails into exactly 3 categories. Output ONLY the grouping, no commentary.
Format each group as:
ACTION REQUIRED:
- #ID Subject
FYI:
- #ID Subject
LOW PRIORITY:
- #ID Subject

If a category is empty, omit it." \
            "$email_list" 2>/dev/null)

        if [[ -n "$ai_result" ]]; then
            echo ""
            print -r -- "$ai_result" | while IFS= read -r line; do
                case "$line" in
                    ACTION*)    echo -e "${_C_RED}${_C_BOLD}${line}${_C_NC}" ;;
                    FYI*)       echo -e "${_C_YELLOW}${_C_BOLD}${line}${_C_NC}" ;;
                    LOW*)       echo -e "${_C_DIM}${_C_BOLD}${line}${_C_NC}" ;;
                    -*)         echo -e "  ${line}" ;;
                    *)          echo -e "  ${line}" ;;
                esac
            done
            echo ""
            echo -e "${_C_DIM}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_C_NC}"
            echo -e "  ${_C_DIM}${total} emails ${period}${_C_NC}"
            return 0
        fi
    fi

    # Fallback: simple unread/read grouping (no AI)
    local unread_json read_json
    unread_json=$(print -r -- "$json" | jq '[.[] | select(.flags | contains(["Seen"]) | not)]' 2>/dev/null)
    read_json=$(print -r -- "$json" | jq '[.[] | select(.flags | contains(["Seen"]))]' 2>/dev/null)

    local unread_count read_count
    unread_count=$(print -r -- "$unread_json" | jq 'length' 2>/dev/null)
    read_count=$(print -r -- "$read_json" | jq 'length' 2>/dev/null)

    if [[ "${unread_count:-0}" -gt 0 ]]; then
        echo ""
        echo -e "${_C_YELLOW}${_C_BOLD}UNREAD (${unread_count}):${_C_NC}"
        print -r -- "$unread_json" | jq -r '.[] |
            "  - #\(.id) \(.from.name // .from.addr // "?") — \(.subject // "(no subject)")"' 2>/dev/null
    fi

    if [[ "${read_count:-0}" -gt 0 ]]; then
        echo ""
        echo -e "${_C_DIM}${_C_BOLD}READ (${read_count}):${_C_NC}"
        print -r -- "$read_json" | jq -r '.[] |
            "  - #\(.id) \(.from.name // .from.addr // "?") — \(.subject // "(no subject)")"' 2>/dev/null
    fi

    echo ""
    echo -e "${_C_DIM}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_C_NC}"
    echo -e "  ${_C_DIM}${total} emails ${period} (${unread_count:-0} unread)${_C_NC}"
}

_em_snooze_parse_time() {
    # Parse human-friendly time spec → epoch timestamp
    # Supports: Nh (hours), Nd (days), Nw (weeks), tomorrow, monday-sunday
    local spec="${(L)1}"  # lowercase
    local now_epoch
    now_epoch=$(date +%s)

    case "$spec" in
        tomorrow)
            # Tomorrow at 9am (must be before *w glob — "tomorrow" ends in 'w')
            date -v+1d -v9H -v0M -v0S +%s 2>/dev/null
            ;;
        monday|tuesday|wednesday|thursday|friday|saturday|sunday)
            # Next occurrence of that day at 9am
            local -A day_map=(monday 1 tuesday 2 wednesday 3 thursday 4 friday 5 saturday 6 sunday 7)
            local target_dow="${day_map[$spec]}"
            local current_dow
            current_dow=$(date +%u)
            local days_ahead=$(( (target_dow - current_dow + 7) % 7 ))
            (( days_ahead == 0 )) && days_ahead=7  # Next week if today
            date -v+${days_ahead}d -v9H -v0M -v0S +%s 2>/dev/null
            ;;
        *h)
            local hours="${spec%h}"
            echo $(( now_epoch + hours * 3600 ))
            ;;
        *d)
            local days="${spec%d}"
            echo $(( now_epoch + days * 86400 ))
            ;;
        *w)
            local weeks="${spec%w}"
            echo $(( now_epoch + weeks * 604800 ))
            ;;
        *)
            echo "0"
            ;;
    esac
}

# ═══════════════════════════════════════════════════════════════════
# QUICK INFO
# ═══════════════════════════════════════════════════════════════════

_em_unread() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local folder="${1:-INBOX}"
    local unread_count rc
    unread_count=$(_em_hml_unread_count "$folder"); rc=$?
    [[ -z "$unread_count" ]] && return $(( rc ? rc : 1 ))

    if [[ "$unread_count" -gt 0 ]]; then
        echo -e "${_C_YELLOW}${unread_count}${_C_NC} unread in ${folder}"
    else
        echo -e "${_C_GREEN}0${_C_NC} unread in ${folder}"
    fi
    return $rc
}

_em_dash() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?

    echo -e "${_C_BOLD}em${_C_NC} ${_C_DIM}— quick pulse${_C_NC}"
    echo -e "${_C_DIM}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_C_NC}"

    # Unread count (via adapter)
    local unread_count rc
    unread_count=$(_em_hml_unread_count); rc=$?
    [[ -z "$unread_count" ]] && return $(( rc ? rc : 1 ))
    if [[ "$unread_count" -gt 0 ]]; then
        echo -e "  ${_C_YELLOW}${unread_count} unread${_C_NC}"
    else
        echo -e "  ${_C_GREEN}Inbox zero${_C_NC}"
    fi

    echo ""

    # Latest 10 subjects (via adapter)
    echo -e "${_C_DIM}Recent:${_C_NC}"
    local json
    json=$(_em_hml_list INBOX 10); rc=$?
    [[ -z "$json" ]] && return $(( rc ? rc : 1 ))
    print -r -- "$json" | _em_render_inbox_json

    echo ""
    echo -e "${_C_DIM}Full inbox:${_C_NC} ${_C_CYAN}em i${_C_NC}  ${_C_DIM}Browse:${_C_NC} ${_C_CYAN}em p${_C_NC}  ${_C_DIM}Help:${_C_NC} ${_C_CYAN}em h${_C_NC}"

    # Background maintenance: prune expired cache entries
    _em_cache_prune &>/dev/null &
    # Cache warming (opt-in via config)
    [[ "$FLOW_EMAIL_CACHE_WARM" == "true" ]] && _em_cache_warm 10 &>/dev/null &
}

_em_folders() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    _em_hml_folders
}

# ═══════════════════════════════════════════════════════════════════
# UTILITIES
# ═══════════════════════════════════════════════════════════════════

_em_html() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local msg_id="$1"
    if [[ -z "$msg_id" ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em html <ID>${_C_NC}"
        return 1
    fi

    local html_content
    local rc
    html_content=$(_em_hml_read "$msg_id" html); rc=$?
    [[ -z "$html_content" && $rc -ne 0 ]] && return $rc
    if [[ -z "$html_content" ]]; then
        _flow_log_error "No HTML content for email $msg_id"
        echo "Try: ${_C_CYAN}em read ${msg_id}${_C_NC} for plain text"
        return 1
    fi

    _em_render "$html_content" "html" || return $?
    return $rc
}

_em_attach() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?

    # Subcommand dispatch
    case "$1" in
        list|ls)   shift; _em_attach_list "$@" ;;
        get|dl)    shift; _em_attach_get "$@" ;;
        *)
            # Default: download all attachments (legacy behavior)
            local msg_id="$1"
            if [[ -z "$msg_id" ]]; then
                _flow_log_error "Email ID required"
                echo "Usage: ${_C_CYAN}em attach <ID>${_C_NC}           Download all"
                echo "       ${_C_CYAN}em attach list <ID>${_C_NC}      List names, types and sizes"
                echo "       ${_C_CYAN}em attach get <ID> <file>${_C_NC} Download specific file"
                return 1
            fi

            _em_validate_msg_id "$msg_id" || return 1

            local download_dir="${2:-${HOME}/Downloads}"
            [[ -d "$download_dir" ]] || mkdir -p "$download_dir"

            _flow_log_info "Downloading attachments from email #${msg_id}..."
            local saved
            saved=$(_em_hml_attachments "$msg_id" "$download_dir") || return $?
            _flow_log_success "Attachments saved to: $download_dir"
            print -rl -- "${(@)${(@f)saved}/#/  }"
            ;;
    esac
}

_em_attach_list() {
    # em attach list <ID> — show table: filename, MIME type, size
    local msg_id="$1"
    if [[ -z "$msg_id" ]]; then
        _flow_log_error "Email ID required"
        echo "Usage: ${_C_CYAN}em attach list <ID>${_C_NC}"
        return 1
    fi

    _em_validate_msg_id "$msg_id" || return 1

    local json
    json=$(_em_hml_attachment_list "$msg_id") || return $?

    if [[ -z "$json" || "$json" == "[]" || "$json" == "null" ]]; then
        echo -e "  ${_C_DIM}No attachments on email #${msg_id}${_C_NC}"
        return 0
    fi

    echo -e "${_C_BOLD}Attachments for email #${msg_id}${_C_NC}"
    echo -e "${_C_DIM}$(printf '%.0s─' {1..60})${_C_NC}"

    local fname mime size hr_size
    print -r -- "$json" | jq -r '.[] | [.filename // "(unnamed)", .mime_type // "unknown", (.size // 0 | tostring)]
        | map(gsub("[[:cntrl:]]"; " ")) | @tsv' \
    | while IFS=$'\t' read -r fname mime size; do
        # Human-readable size
        hr_size="$size B"
        (( size > 1024 )) && hr_size="$(( size / 1024 )) KB"
        (( size > 1048576 )) && hr_size="$(( size / 1048576 )) MB"
        printf "  ${_C_CYAN}%-30s${_C_NC} %-25s %s\n" "$fname" "$mime" "$hr_size"
    done
}

_em_attach_get() {
    # em attach get <ID> <filename> [dir]
    # Download specific attachment by filename
    local msg_id="$1"
    local filename="$2"
    local out_dir="${3:-${HOME}/Downloads}"

    if [[ -z "$msg_id" || -z "$filename" ]]; then
        _flow_log_error "Email ID and filename required"
        echo "Usage: ${_C_CYAN}em attach get <ID> <filename> [dir]${_C_NC}"
        return 1
    fi

    _em_validate_msg_id "$msg_id" || return 1

    # The name only picks an attachment from the list; it is never used as a path.
    # himalaya names the saved file, and _em_hml_attachments rejects one that is
    # outside $out_dir.
    local shown="${filename//[[:cntrl:]]/ }"

    [[ -d "$out_dir" ]] || mkdir -p "$out_dir"

    _flow_log_info "Downloading '$shown' from email #${msg_id}..."
    local saved
    saved=$(_em_hml_attachment_download "$msg_id" "$filename" "$out_dir")
    if [[ $? -eq 0 && -n "$saved" ]]; then
        _flow_log_success "Saved: ${saved//[^[:print:]$'\n']/ }"
    else
        _flow_log_error "Could not save '$shown' from email #${msg_id}"
        echo "See its attachments: ${_C_CYAN}em attach list ${msg_id}${_C_NC}"
        return 1
    fi
}

# ═══════════════════════════════════════════════════════════════════
# FOLDER CRUD (v2.0)
# ═══════════════════════════════════════════════════════════════════

_em_create_folder() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local name="$1"
    if [[ -z "$name" ]]; then
        _flow_log_error "Folder name required"
        echo "Usage: ${_C_CYAN}em create-folder <name>${_C_NC}"
        return 1
    fi

    # Validate folder name (Wave 1 adapter security check)
    _em_validate_folder_name "$name" || return 1

    local rc
    if _em_hml_folder_create "$name"; then
        _flow_log_success "Folder created: $name"
    else
        rc=$?
        _flow_log_error "Failed to create folder: $name"
        return $rc
    fi
}

_em_delete_folder() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    _em_require_himalaya || return $?
    local name="$1"
    if [[ -z "$name" ]]; then
        _flow_log_error "Folder name required"
        echo "Usage: ${_C_CYAN}em delete-folder <name>${_C_NC}"
        return 1
    fi

    # Validate folder name
    _em_validate_folder_name "$name" || return 1

    # Type-to-confirm: user must type exact folder name
    echo -e "  ${_C_RED}Warning:${_C_NC} This will permanently delete folder ${_C_BOLD}${name}${_C_NC} and all its contents."
    printf "  Type folder name to confirm deletion: "
    local confirmation
    read -r confirmation

    if [[ "$confirmation" != "$name" ]]; then
        _flow_log_info "Deletion cancelled (name did not match)"
        return 2
    fi

    local rc
    if _em_hml_folder_delete "$name"; then
        _flow_log_success "Folder deleted: $name"
    else
        rc=$?
        _flow_log_error "Failed to delete folder: $name"
        return $rc
    fi
}

_em_cache_cmd() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    # Cache management subcommand
    case "$1" in
        stats|status)  _em_cache_stats ;;
        clear|flush)   _em_cache_clear ;;
        warm)          _em_cache_warm "${2:-10}" ;;
        prune)
            local pruned
            pruned=$(_em_cache_prune)
            if (( pruned > 0 )); then
                _flow_log_success "Pruned $pruned expired cache entries"
            else
                _flow_log_info "No expired entries to prune"
            fi
            ;;
        *)
            echo -e "${_C_BOLD}em cache${_C_NC} — AI Cache Management"
            echo ""
            echo -e "  ${_C_CYAN}em cache stats${_C_NC}    Show cache size, TTLs, expired count"
            echo -e "  ${_C_CYAN}em cache prune${_C_NC}    Remove expired entries only"
            echo -e "  ${_C_CYAN}em cache clear${_C_NC}    Clear all cached AI results"
            echo -e "  ${_C_CYAN}em cache warm${_C_NC}     Pre-warm cache for latest emails"
            ;;
    esac
}

# ═══════════════════════════════════════════════════════════════════
# DOCTOR — DEPENDENCY HEALTH CHECK
# ═══════════════════════════════════════════════════════════════════

_em_doctor() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    echo -e "${_C_BOLD}em doctor${_C_NC} — Email Dependency Check"
    echo -e "${_C_DIM}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_C_NC}"

    local ok=0 warn=0 fail=0

    # Required
    _em_doctor_check "himalaya"   "required" "Email CLI backend"   "brew install himalaya"
    _em_doctor_version_check "himalaya" "$_EM_HML_MIN_VERSION"
    _em_doctor_check "jq"         "required" "JSON processing"     "brew install jq"

    # Recommended
    _em_doctor_check "fzf"               "recommended" "Interactive picker"  "brew install fzf"
    _em_doctor_check "bat"               "recommended" "Syntax highlighting" "brew install bat"
    # HTML rendering fallback chain: w3m > lynx > pandoc > bat
    if command -v w3m &>/dev/null; then
        _em_doctor_check "w3m"     "recommended" "HTML rendering (primary)" "brew install w3m"
    elif command -v lynx &>/dev/null; then
        _em_doctor_check "lynx"    "recommended" "HTML rendering (fallback)" "brew install lynx"
    elif command -v pandoc &>/dev/null; then
        _em_doctor_check "pandoc"  "recommended" "HTML rendering (fallback)" "brew install pandoc"
    else
        _em_doctor_check "w3m"     "recommended" "HTML rendering"            "brew install w3m"
    fi
    _em_doctor_check "glow"              "recommended" "Markdown rendering"  "brew install glow"

    # Infrastructure
    _em_doctor_check "email-oauth2-proxy" "recommended" "OAuth2 IMAP/SMTP proxy" "pip install email-oauth2-proxy"
    _em_doctor_check "terminal-notifier"  "recommended" "Desktop notifications (em snooze reminders)"  "brew install terminal-notifier"

    # Optional (AI)
    if [[ "$FLOW_EMAIL_AI" == "claude" ]]; then
        _em_doctor_check "claude" "optional" "AI drafts (claude)" "npm install -g @anthropic-ai/claude-code"
    elif [[ "$FLOW_EMAIL_AI" == "agy" ]]; then
        _em_doctor_check "agy" "optional" "AI drafts (agy)" "brew install agy"
    elif [[ "$FLOW_EMAIL_AI" == "gemini" ]]; then
        _em_doctor_check "gemini" "optional" "AI drafts (gemini, legacy)" "pip install google-generativeai"
    fi

    echo -e "${_C_DIM}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${_C_NC}"
    echo -e "${_C_GREEN}$ok passed${_C_NC}  ${_C_YELLOW}$warn warnings${_C_NC}  ${_C_RED}$fail failed${_C_NC}"

    # Config info
    echo ""
    echo -e "${_C_DIM}Config:${_C_NC}"
    echo -e "  AI backend:  ${_C_CYAN}${FLOW_EMAIL_AI}${_C_NC}"
    echo -e "  AI timeout:  ${_C_CYAN}${FLOW_EMAIL_AI_TIMEOUT}s${_C_NC}"
    # Extra args
    local _agy_extra="${_EM_AI_BACKENDS[agy_extra_args]:-}"
    local _gemini_extra="${_EM_AI_BACKENDS[gemini_extra_args]:-}"
    if [[ -n "$_agy_extra" ]]; then
        echo -e "  Agy args:    ${_C_CYAN}${_agy_extra}${_C_NC}"
    fi
    if [[ -n "$_gemini_extra" ]]; then
        echo -e "  Gemini args: ${_C_CYAN}${_gemini_extra}${_C_NC} (legacy)"
    fi
    echo -e "  Page size:   ${_C_CYAN}${FLOW_EMAIL_PAGE_SIZE}${_C_NC}"
    echo -e "  Folder:      ${_C_CYAN}${FLOW_EMAIL_FOLDER}${_C_NC}"
    if [[ -f "${FLOW_CONFIG_DIR}/email.conf" ]]; then
        echo -e "  Config file: ${_C_GREEN}${FLOW_CONFIG_DIR}/email.conf${_C_NC}"
    else
        echo -e "  Config file: ${_C_DIM}(none — using env defaults)${_C_NC}"
    fi
}

_em_doctor_check() {
    local cmd="$1" level="$2" desc="$3" install="$4"

    if command -v "$cmd" &>/dev/null; then
        local ver
        ver=$("$cmd" --version 2>/dev/null | head -1)
        printf "  ${_C_GREEN}%-3s${_C_NC} %-20s ${_C_DIM}%s${_C_NC}\n" "ok" "$cmd" "$ver"
        (( ok++ ))
    elif [[ "$level" == "required" ]]; then
        printf "  ${_C_RED}%-3s${_C_NC} %-20s ${_C_DIM}%s${_C_NC}\n" "!!!" "$cmd ($desc)" "$install"
        (( fail++ ))
    else
        printf "  ${_C_YELLOW}%-3s${_C_NC} %-20s ${_C_DIM}%s${_C_NC}\n" "---" "$cmd ($desc)" "$install"
        (( warn++ ))
    fi
}

_em_doctor_version_check() {
    # Compare installed version against minimum required
    # Args: command, min_version (e.g., "1.0.0")
    # Prints warning if outdated, skips silently if command missing
    local cmd="$1" min_ver="$2"
    command -v "$cmd" &>/dev/null || return 0

    local raw_ver
    raw_ver=$("$cmd" --version 2>/dev/null | head -1)
    # First X.Y[.Z] in the line ("himalaya v3.0.0 +imap" -> "3.0.0")
    [[ "$raw_ver" =~ '[0-9]+(\.[0-9]+)+' ]] || return 0
    local cur_ver="$MATCH"

    if _em_semver_lt "$cur_ver" "$min_ver"; then
        printf "  ${_C_YELLOW}%-3s${_C_NC} %-20s ${_C_DIM}%s${_C_NC}\n" \
            "!!!" "$cmd version" "v${cur_ver} < v${min_ver} (upgrade: brew upgrade $cmd)"
        (( warn++ ))
    fi
}

_em_semver_lt() {
    # Returns 0 if $1 < $2 (semver comparison), 1 otherwise
    local a="$1" b="$2"
    local a_major a_minor a_patch b_major b_minor b_patch
    a_major="${a%%.*}"; a="${a#*.}"; a_minor="${a%%.*}"; a_patch="${a#*.}"
    b_major="${b%%.*}"; b="${b#*.}"; b_minor="${b%%.*}"; b_patch="${b#*.}"
    # Default missing components to 0
    : "${a_major:=0}" "${a_minor:=0}" "${a_patch:=0}"
    : "${b_major:=0}" "${b_minor:=0}" "${b_patch:=0}"

    (( a_major < b_major )) && return 0
    (( a_major > b_major )) && return 1
    (( a_minor < b_minor )) && return 0
    (( a_minor > b_minor )) && return 1
    (( a_patch < b_patch )) && return 0
    return 1
}
