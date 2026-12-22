#!/usr/bin/env zsh
# ══════════════════════════════════════════════════════════════════════════════
# himalaya Adapter Layer — Isolates all himalaya CLI specifics
# ══════════════════════════════════════════════════════════════════════════════
#
# File:         lib/em-himalaya.zsh
# Version:      0.1
# Date:         2026-02-10
#
# Used by:      lib/dispatchers/email-dispatcher.zsh
# Backend:      himalaya CLI v3; v2.2.1 best effort; v1 refused
# Exit codes:   69 = not available or not supported here
#
# Design:       All himalaya-specific command syntax lives HERE.
#               The dispatcher and helpers call _em_hml_* functions only.
#               If himalaya changes CLI args, fix only this file.
#
# ══════════════════════════════════════════════════════════════════════════════

# ═══════════════════════════════════════════════════════════════════
# CONNECTION CHECK
# ═══════════════════════════════════════════════════════════════════

_em_hml_check() {
    # Verify himalaya is installed and can connect
    # Returns: 0 on success, 1 on failure
    if ! command -v himalaya &>/dev/null; then
        _flow_log_error "himalaya not installed"
        echo "Install: ${_C_CYAN}brew install himalaya${_C_NC} or ${_C_CYAN}cargo install himalaya${_C_NC}"
        return 1
    fi

    # Quick connectivity test (list 1 message)
    if ! command himalaya envelope list --page-size 1 &>/dev/null; then
        _flow_log_error "himalaya cannot connect to mailbox"
        echo "Check config: ${_C_CYAN}himalaya account list${_C_NC}"
        return 1
    fi
    return 0
}

# ═══════════════════════════════════════════════════════════════════
# INPUT VALIDATION — MESSAGE ID & FOLDER NAME
# ═══════════════════════════════════════════════════════════════════

_em_validate_msg_id() {
    # Validate message ID is numeric only (Finding 2 — prevents arg injection)
    # Args: message_id
    # Returns: 0 if valid, 1 if invalid
    local msg_id="$1"
    if [[ -z "$msg_id" ]]; then
        _flow_log_error "Message ID is required"
        return 1
    fi
    if [[ ! "$msg_id" =~ ^[0-9]+$ ]]; then
        _flow_log_error "Invalid message ID: must be numeric only"
        return 1
    fi
    return 0
}

_em_validate_folder_name() {
    # Validate folder name to prevent argument injection (Finding 7)
    # Rejects: empty, leading dash, path separators, control chars, >255 chars
    # Args: folder_name
    # Returns: 0 if valid, 1 if invalid
    local name="$1"

    if [[ -z "$name" ]]; then
        _flow_log_error "Folder name cannot be empty"
        return 1
    fi

    if [[ "${#name}" -gt 255 ]]; then
        _flow_log_error "Folder name too long (max 255 chars)"
        return 1
    fi

    # Reject leading dash (would be interpreted as a flag)
    if [[ "$name" == -* ]]; then
        _flow_log_error "Folder name cannot start with a dash"
        return 1
    fi

    # Reject path separators and control characters
    if [[ "$name" == */* || "$name" == *\\* ]]; then
        _flow_log_error "Folder name cannot contain path separators"
        return 1
    fi

    # Reject null bytes (0x00)
    if [[ "$name" == *$'\x00'* ]]; then
        _flow_log_error "Folder name cannot contain control characters"
        return 1
    fi

    # Reject control characters (0x01–0x1F) by checking each byte
    # ZSH regex alternation with literal $'...' requires a variable
    local _ctrl_re=$'[\x01-\x1f]'
    if [[ "$name" =~ $_ctrl_re ]]; then
        _flow_log_error "Folder name cannot contain control characters"
        return 1
    fi

    return 0
}

# ═══════════════════════════════════════════════════════════════════
# VERSION DETECTION — PROGRESSIVE ENHANCEMENT
# ═══════════════════════════════════════════════════════════════════

# Oldest himalaya em works with
typeset -g _EM_HML_MIN_VERSION="2.0.0"

# Session-scoped cache, valid while the binary's path and file time are the same
typeset -g _EM_HML_VERSION=""
typeset -g _EM_HML_VERSION_KEY=""

_em_hml_parse_version() {
    # Read the version out of `himalaya --version` text
    # Args: text, e.g. "himalaya v3.0.0 +imap +smtp" (first line counts)
    # Returns: version on stdout; 1 if the text is not himalaya's
    local line="${1%%$'\n'*}"
    [[ "$line" =~ '^himalaya v?([0-9]+(\.[0-9]+)*)([-+ ]|$)' ]] || return 1
    print -r -- "${match[1]}"
}

_em_hml_version_load() {
    # Set $_EM_HML_VERSION for the himalaya on PATH, asking it only when the
    # binary changed. Call directly, not in $(...), or the cache is lost.
    # Returns: 0 on success, 1 if himalaya is missing, 2 if its version is unreadable
    local bin
    bin=$(whence -p himalaya) || { _em_hml_version_clear_cache; return 1; }

    zmodload -F zsh/stat b:zstat 2>/dev/null
    local -a mtime
    zstat -A mtime +mtime -- "$bin" 2>/dev/null
    local key="${bin}:${mtime[1]}"
    [[ -n "$_EM_HML_VERSION" && "$_EM_HML_VERSION_KEY" == "$key" ]] && return 0

    _em_hml_version_clear_cache
    local version
    version=$(_em_hml_parse_version "$("$bin" --version 2>/dev/null)") || return 2
    _EM_HML_VERSION="$version"
    _EM_HML_VERSION_KEY="$key"
}

_em_hml_version() {
    # Returns: version string (e.g. "3.0.0") on stdout
    _em_hml_version_load || return 1
    echo "$_EM_HML_VERSION"
}

_em_hml_version_gte() {
    # Compare current himalaya version >= min_version (semver, numeric)
    # Correctly handles 1.9.0 vs 1.10.0 (numeric comparison per segment)
    # Args: min_version (e.g. "1.2.0")
    # Returns: 0 if installed version >= min_version, 1 otherwise
    local min_version="$1"
    _em_hml_version_load || return 1
    local current="$_EM_HML_VERSION"

    # Split on '.' into arrays
    local -a cur_parts=( ${(s:.:)current} )
    local -a min_parts=( ${(s:.:)min_version} )

    # Pad shorter array with zeros
    local max_len=$(( ${#cur_parts} > ${#min_parts} ? ${#cur_parts} : ${#min_parts} ))
    local i
    for (( i=1; i<=max_len; i++ )); do
        local cur_seg="${cur_parts[$i]:-0}"
        local min_seg="${min_parts[$i]:-0}"
        if (( cur_seg > min_seg )); then
            return 0
        elif (( cur_seg < min_seg )); then
            return 1
        fi
    done

    # All segments equal — versions are identical, satisfies >=
    return 0
}

_em_require_version() {
    # Gate a feature behind a minimum version requirement
    # Args: min_version, feature_name (for user-friendly error)
    # Returns: 0 if requirement met, 69 with error message if not
    local min_version="$1" feature="$2"
    if ! _em_hml_version_gte "$min_version"; then
        _flow_log_error "em: '$feature' requires himalaya >= $min_version (installed: ${_EM_HML_VERSION:-unknown})"
        echo "Upgrade: ${_C_CYAN}brew upgrade himalaya${_C_NC} or ${_C_CYAN}cargo install --force himalaya${_C_NC}"
        return 69
    fi
    return 0
}

_em_hml_version_clear_cache() {
    # Clear the cached version (called by em doctor --fix or after upgrade)
    _EM_HML_VERSION=""
    _EM_HML_VERSION_KEY=""
}

# ═══════════════════════════════════════════════════════════════════
# ERRORS
# ═══════════════════════════════════════════════════════════════════

# himalaya's two ways to say the account has no IMAP settings
typeset -g _EM_HML_NO_IMAP='has no `imap` block|IMAP config is missing'

_em_hml_problems() {
    # Args: himalaya's JSON output
    # Returns: its error messages, one per line; nothing if it reports none.
    #          `error` + `sources` on failure, `errors` for a partial reply
    print -r -- "$1" | jq -r '
        [.error // empty, (.sources[]?), (.errors[]? | if type == "string" then . else (.error // tojson) end)]
        | .[]' 2>/dev/null
}

_em_hml_run() {
    # Run a himalaya command that changes something. himalaya prints its errors
    # on stdout, so show that output on stderr when the command fails.
    # Args: himalaya arguments...
    # Returns: himalaya's exit code, or 69 (silently) if the account has no IMAP
    local out rc problems
    out=$(command himalaya "$@"); rc=$?
    (( rc == 0 )) && return 0
    [[ "$out" =~ $_EM_HML_NO_IMAP ]] && return 69
    problems=$(_em_hml_problems "$out")
    [[ -n "$out" ]] && print -r -- "${problems:-$out}" >&2
    return $rc
}

_em_hml_no_backend() {
    # Args: what was attempted
    # Returns: 69
    _flow_log_error "$1 is not supported on this backend (it needs IMAP)" >&2
    return 69
}

# ═══════════════════════════════════════════════════════════════════
# MESSAGE LISTING
# ═══════════════════════════════════════════════════════════════════

_em_hml_json() {
    # Run a himalaya command with --json and print its reply. himalaya puts
    # errors on stdout too; they go to stderr here, so a caller never mistakes
    # a failure for an empty reply.
    # Args: jq test that a good reply passes, himalaya arguments...
    # Returns: himalaya's exit code (3 = some backends failed, reply is partial),
    #          or 1 if the reply is not what was expected
    local good="$1"; shift
    if ! command -v jq &>/dev/null; then
        _flow_log_error "em needs jq to read himalaya's replies" >&2
        return 1
    fi

    local json rc
    json=$(command himalaya "$@"); rc=$?

    local problems
    problems=$(_em_hml_problems "$json")
    [[ -n "$problems" ]] && print -r -- "$problems" >&2

    if ! print -r -- "$json" | jq -e "$good" &>/dev/null; then
        if (( rc == 0 )); then
            _flow_log_error "unexpected output from himalaya $1 $2" >&2
            return 1
        fi
        [[ -z "$problems" && -n "$json" ]] && print -r -- "$json" >&2
        return $rc
    fi
    print -r -- "$json"
    return $rc
}

# Envelopes in the shape the rest of em reads. v2 writes has-attachment and
# message-id, v3 hasAttachment and messageId.
typeset -g _EM_HML_JQ_ENVELOPES='
    def pick(a; b): if has(a) then .[a] else .[b] end;
    [.envelopes[] | {
        id: (.id | tonumber? // .),
        flags: [.flags[]? | (.iana // .raw // "") | ltrimstr("\\") | ltrimstr("$") | select(. != "")
                | (.[:1] | ascii_upcase) + .[1:]],
        subject: (.subject // ""),
        from: {name: .from[0]?.name, addr: .from[0]?.email},
        to: {name: .to[0]?.name, addr: .to[0]?.email},
        date: ((.date // "") | sub("T"; " ")),
        has_attachment: (pick("hasAttachment"; "has-attachment") // false),
        message_id: pick("messageId"; "message-id")
    }]'

_em_hml_envelopes() {
    # Args: himalaya arguments of an envelope command
    # Returns: JSON array of envelopes; exit code of _em_hml_json
    local json rc
    json=$(_em_hml_json '.envelopes | type == "array"' "$@"); rc=$?
    [[ -n "$json" ]] && { print -r -- "$json" | jq "$_EM_HML_JQ_ENVELOPES" || return 1; }
    return $rc
}

_em_hml_list() {
    # List messages in a folder
    # Args: folder (default: INBOX), count (default: 25)
    # Returns: JSON array of envelope objects
    local folder="${1:-INBOX}" count="${2:-25}"
    _em_hml_envelopes envelope list -m "$folder" -s "$count" --has-attachment --json
}

# ═══════════════════════════════════════════════════════════════════
# MESSAGE READING
# ═══════════════════════════════════════════════════════════════════

# Parts of a `message read --json` reply. v3 gives decoded text and html; v2
# gives the MIME tree. No single quotes in here: the fzf preview script puts it
# between single quotes.
typeset -g _EM_HML_JQ_MESSAGE='
    def part(ids; kind): [ids[] as $i | .parts[$i].body | objects | .[kind] // empty] | join("\n");
    def text: if has("text_body") then part(.text_body; "Text") else (.text // "") end;
    def html: if has("text_body") then part(.html_body; "Html") else (.html // "") end;
    def people: map((.email // .address // "") as $a
        | if (.name // "") == "" then $a else "\(.name) <\($a)>" end) | join(", ");
    def two: tostring | if length < 2 then "0" + . else . end;
    def field(n): first(.parts[0].headers[]? | select(.name == n) | .value) // {};
    def head:
        if has("text_body") then {
            from: (field("from") | .Address?.List? // [] | people),
            to: (field("to") | .Address?.List? // [] | people),
            subject: (field("subject") | .Text? // ""),
            date: (field("date") | .DateTime? // null
                | if . then "\(.year)-\(.month | two)-\(.day | two) \(.hour | two):\(.minute | two)" else "" end)
        } else {
            from: (.headers.from // [] | people),
            to: (.headers.to // [] | people),
            subject: (.headers.subject // .subject // ""),
            date: (.headers.date // .date // "" | sub("T"; " "))
        } end;
    def headers: head | "From: \(.from)\nTo: \(.to)\nSubject: \(.subject)\nDate: \(.date)\n";
    def reply: head | if .date == "" then "\(.from) wrote:" else "On \(.date), \(.from) wrote:" end;
    def forward: "---------- Forwarded message ----------\n" + headers;
    def strip: gsub("<(?<t>script|style|head)\\b.*?</\\k<t>>"; ""; "gix")
        | gsub("<br[^>]*>|</(p|div|tr|li|h[1-6])>"; "\n"; "i") | gsub("<[^>]*>"; "")
        | gsub("&nbsp;"; " ") | gsub("&lt;"; "<") | gsub("&gt;"; ">") | gsub("&quot;"; "\"")
        | gsub("&#39;"; "\u0027") | gsub("&amp;"; "&");
'

_em_hml_html_to_text() {
    # Convert HTML on stdin to plain text on stdout
    if command -v w3m &>/dev/null; then
        w3m -dump -T text/html -I UTF-8 -O UTF-8
    elif command -v lynx &>/dev/null; then
        lynx -stdin -dump -nolist -assume_charset=UTF-8 -display_charset=UTF-8
    elif command -v pandoc &>/dev/null; then
        pandoc -f html -t plain
    else
        jq -Rrs "$_EM_HML_JQ_MESSAGE strip"
    fi
}

_em_hml_raw() {
    # Print a message's source, byte for byte
    # Args: message_id, folder
    local out rc
    # The dot keeps $(...) from dropping the last newlines
    out=$(command himalaya message read -m "$2" --raw -- "$1"; rc=$?; print -n .; exit $rc); rc=$?
    if (( rc != 0 )); then
        print -r -- "${out%.}" >&2
        return $rc
    fi
    print -rn -- "${out%.}"
}

_em_hml_read() {
    # Read a single message
    # Args: message_id, format, folder (default: the current one), "seen" to
    #       mark it as read
    #   text   body only; HTML-only mail is converted
    #   plain  From, To, Subject and Date lines, then the same body
    #   html   HTML part, empty if there is none
    #   raw    message source
    # Returns: message content on stdout; himalaya's exit code (3 with content:
    #          the reply was partial)
    local msg_id="$1" fmt="${2:-plain}" folder="${3:-${FLOW_EMAIL_FOLDER:-INBOX}}"
    if [[ "$fmt" == raw ]]; then
        _em_hml_raw "$msg_id" "$folder"
        return
    fi

    local -a seen=()
    [[ "$4" == seen ]] && seen=(--seen)
    local json rc
    json=$(_em_hml_json 'has("text_body") or has("text")' \
        message read -m "$folder" "${seen[@]}" --json -- "$msg_id"); rc=$?
    [[ -z "$json" ]] && return $rc

    if [[ "$fmt" == html ]]; then
        print -r -- "$json" | jq -r "$_EM_HML_JQ_MESSAGE html" || return 1
        return $rc
    fi
    if [[ "$fmt" == plain ]]; then
        print -r -- "$json" | jq -r "$_EM_HML_JQ_MESSAGE headers" || return 1
    fi
    local body
    body=$(print -r -- "$json" | jq -r "$_EM_HML_JQ_MESSAGE text") || return 1
    if [[ -z "${body//[[:space:]]/}" ]]; then
        body=$(print -r -- "$json" | jq -r "$_EM_HML_JQ_MESSAGE html") || return 1
        body=$(print -r -- "$body" | _em_hml_html_to_text)
    fi
    print -r -- "$body"
    return $rc
}

# ═══════════════════════════════════════════════════════════════════
# COMPOSE, REPLY & FORWARD
# ═══════════════════════════════════════════════════════════════════
#
# himalaya builds the draft (recipients, subject, quoted text) without sending
# it. The user edits and approves a plain-text copy. The parsed copy then goes
# back to `message compose|reply|forward --send` as flags, so himalaya writes
# the threading headers, the encoding, the signature and the attachments.

# A draft reply from himalaya, as "To:", "Cc:", "Subject:", a blank line and the
# body. v2 gives addresses as text, v3 as {name, email}.
typeset -g _EM_HML_JQ_DRAFT='
    def addr:
        if type == "string" then .
        elif (.name // "") == "" then (.email // "")
        elif (.name | test("[\"(),.:;<>@\\[\\]\\\\]"))
            then "\"\(.name | gsub("(?<c>[\"\\\\])"; "\\\(.c)"))\" <\(.email)>"
        else "\(.name) <\(.email)>" end;
    def list: map(addr) | join(", ");
    def line: gsub("[\r\n]+"; " ");
    "To: \(.to // [] | list | line)",
    (if (.cc // []) == [] then empty else "Cc: \(.cc | list | line)" end),
    "Subject: \(.subject // "" | line)",
    "",
    (.body // "" | gsub("\r"; ""))
'

# What the user should know about the draft that _em_hml_draft just wrote
typeset -g _EM_HML_DRAFT_NOTE=""
# The message that _em_hml_draft last forwarded, to compare before sending
typeset -g _EM_HML_DRAFT_SOURCE=""

_em_hml_source() {
    # Args: a reply of `message read --json`
    # Returns: the message in a form that can be compared (flags may change)
    print -r -- "$1" | jq -cS 'del(.flags)'
}

_em_hml_can_reply_all() {
    # Returns: 0 if `message reply --all` exists, 69 with a message if not
    _em_hml_version_gte "3.0.0" && return 0
    _flow_log_error "reply-all is not available on himalaya v2: upgrade to v3, or add the addresses to the draft yourself" >&2
    return 69
}

_em_hml_draft() {
    # Write a reply or forward draft to stdout. Nothing is sent.
    # Call directly, not in $(...), or the $_EM_HML_DRAFT_* values are lost.
    # Args: reply|forward, message_id, folder, text to put above the quoted
    #       message, extra himalaya flags (--all, --to=...)
    # Returns: 0, or himalaya's exit code
    local kind="$1" msg_id="$2" folder="$3" text="$4"; shift 4
    _EM_HML_DRAFT_NOTE="" _EM_HML_DRAFT_SOURCE=""
    _em_validate_msg_id "$msg_id" || return 1
    [[ " $* " == *" --all "* ]] && { _em_hml_can_reply_all || return $?; }

    local source json rc headline
    source=$(_em_hml_json 'has("text_body") or has("text")' \
        message read -m "$folder" --json -- "$msg_id"); rc=$?
    [[ -z "$source" ]] && return $rc
    headline=$(print -r -- "$source" | jq -r "$_EM_HML_JQ_MESSAGE $kind")
    [[ "$kind" == forward ]] && headline+=$'\n\n'

    json=$(_em_hml_json 'has("body") and has("to")' message "$kind" --json -m "$folder" \
        --body-file =(print -rn -- "$text") "--quote-headline=$headline" "$@" -- "$msg_id"); rc=$?
    [[ -z "$json" ]] && return $rc

    if [[ "$kind" == forward ]]; then
        local names count
        _EM_HML_DRAFT_SOURCE=$(_em_hml_source "$source") || return 1
        if _em_hml_version_gte "3.0.0"; then
            names=$(print -r -- "$json" | jq -r '[.attachments[]?.filename // "(unnamed)"] | join(", ")')
            [[ -n "$names" ]] && _EM_HML_DRAFT_NOTE="Attached from the original: $names"
        else
            count=$(print -r -- "$source" | jq -r '.attachments // [] | length')
            (( count > 0 )) && _EM_HML_DRAFT_NOTE="NOT forwarded: $count attachment(s). himalaya v2 leaves them out; v3 sends them"
        fi
    fi
    print -r -- "$json" | jq -r "$_EM_HML_JQ_DRAFT"
}

_em_hml_submit() {
    # Send the draft in $_em_draft (see _em_draft_parse)
    # Args: compose|reply|forward, message_id, folder (the last two for a reply
    #       or forward)
    # Returns: 0 if the mail went out, or was queued (sets $_em_draft[queued]);
    #          130 if interrupted, so it may have gone out; 1 if not sent
    local kind="$1" msg_id="$2" folder="$3"
    local json rc problems

    # himalaya v3 attaches the original's files as it sends, and an ID can come
    # to mean another message. Send only what the preview described.
    if [[ "$kind" == forward ]]; then
        json=$(_em_hml_json 'has("text_body") or has("text")' message read -m "$folder" --json -- "$msg_id")
        if [[ -z "$json" || "$(_em_hml_source "$json")" != "$_EM_HML_DRAFT_SOURCE" ]]; then
            _flow_log_error "Email #${msg_id} in ${folder} is no longer the message you previewed" >&2
            return 1
        fi
    fi

    local -a args=(message "$kind" --send --json) target=()
    local field
    for field in from to cc bcc; do
        [[ -n "${_em_draft[$field]}" ]] && args+=("--$field=${_em_draft[$field]}")
    done
    args+=("--subject=${_em_draft[subject]}")
    # The body already holds the quoted text the user approved
    [[ "$kind" != compose ]] && target=(--posting-style none -m "$folder" -- "$msg_id")

    json=$(command himalaya "${args[@]}" --body-file =(print -rn -- "${_em_draft[body]}") "${target[@]}"); rc=$?
    problems=$(_em_hml_problems "$json")
    if (( rc == 0 )); then
        [[ "$(print -r -- "$json" | jq -r '.queued // false' 2>/dev/null)" == true ]] \
            && _em_draft[queued]=true
        return 0
    fi
    # Both versions exit non-zero when the mail went out but the copy for the
    # Sent folder failed. Calling that a failure would get the mail sent twice.
    if [[ "$problems" == "Message sent"* ]] \
        || print -r -- "$json" | jq -e '.sent == true' &>/dev/null; then
        _flow_log_warning "The message was sent, but its copy was not saved:" >&2
        print -r -- "$problems" >&2
        return 0
    fi
    [[ -n "$json" ]] && print -r -- "${problems:-$json}" >&2
    (( rc == 130 )) && return 130
    return 1
}

# ═══════════════════════════════════════════════════════════════════
# SEARCH
# ═══════════════════════════════════════════════════════════════════

_em_hml_search() {
    # Search message subjects on the server
    # Args: query (matched as one phrase), folder (default: INBOX)
    # Returns: JSON array of matching envelopes, 100 at most
    local query="${1//$'\n'/ }" folder="${2:-INBOX}"
    query="${query//\\/\\\\}"
    query="${query//\"/\\\"}"
    if _em_hml_version_gte "3.0.0"; then
        query="subject:\"$query\""
    else
        # v2 reads a lowercase "order by" as its sort clause, even in quotes
        query="subject \"${query//order by/Order by}\""
    fi
    # The query goes last: v2 takes any option after it as part of the query
    _em_hml_envelopes envelope search -m "$folder" -s 100 --has-attachment --json "$query"
}

# ═══════════════════════════════════════════════════════════════════
# FOLDER MANAGEMENT
# ═══════════════════════════════════════════════════════════════════

_em_hml_mailboxes() {
    # List mailboxes as himalaya's JSON; exit code of _em_hml_json
    _em_hml_json '.mailboxes | type == "array"' mailbox list --json
}

_em_hml_folders() {
    # List available mail folders
    # Returns: folder names on stdout, one per line; exit code of _em_hml_mailboxes
    local json rc
    json=$(_em_hml_mailboxes); rc=$?
    [[ -n "$json" ]] && print -r -- "$json" | jq -r '.mailboxes[].name'
    return $rc
}

# ═══════════════════════════════════════════════════════════════════
# HEADERS
# ═══════════════════════════════════════════════════════════════════

_em_hml_headers() {
    # Print a message's headers, without the body
    # Args: message_id, folder (default: INBOX)
    local raw rc
    raw=$(_em_hml_raw "$1" "${2:-INBOX}"); rc=$?
    (( rc == 0 )) || return $rc
    # Mail from a server ends its lines with CRLF
    print -r -- "$raw" | awk '{ sub(/\r$/, "") } /^$/ { exit } { print }'
}

# ═══════════════════════════════════════════════════════════════════
# QUICK COUNTS
# ═══════════════════════════════════════════════════════════════════

_em_hml_unread_count() {
    # Get unread count for a folder
    # Args: folder (default: INBOX)
    # Returns: integer count on stdout (1000 at most); nothing on failure
    local folder="${1:-INBOX}" json rc
    local query="not flag seen"
    _em_hml_version_gte "3.0.0" && query="is:unread"
    json=$(_em_hml_envelopes envelope search -m "$folder" -s 1000 --json "$query"); rc=$?
    [[ -n "$json" ]] && print -r -- "$json" | jq length
    return $rc
}

# ═══════════════════════════════════════════════════════════════════
# ATTACHMENTS
# ═══════════════════════════════════════════════════════════════════

_em_hml_attachments() {
    # Download attachments from a message in the current folder
    # Args: message_id, output_dir (default: .), attachment ids (default: all)
    # Returns: the saved paths, one per line; 1 if there was nothing to save.
    #          himalaya renames a file whose name is taken ("a (1).pdf").
    local msg_id="$1" out_dir="${2:-.}"; shift; (( $# )) && shift
    _em_validate_msg_id "$msg_id" >&2 || return 1
    out_dir="${out_dir:A}"

    local json rc
    json=$(_em_hml_json '.attachments | type == "array"' \
        attachment download -m "${FLOW_EMAIL_FOLDER:-INBOX}" -d "$out_dir" --json -- "$msg_id" "$@"); rc=$?
    [[ -n "$json" ]] || return $rc

    local -a saved
    saved=("${(@f)$(print -r -- "$json" | jq -r '.attachments[].path // empty')}")
    saved=("${(@)saved:#}")
    if [[ ${#saved} -eq 0 ]]; then
        (( rc )) && return $rc
        _flow_log_error "No attachments on email #${msg_id}" >&2
        return 1
    fi
    # The names come from the sender
    local file
    for file in "${saved[@]}"; do
        if [[ "${file:A}" != "${out_dir%/}"/* ]]; then
            _flow_log_error "himalaya saved a file outside $out_dir: $file" >&2
            return 1
        fi
    done
    print -rl -- "${saved[@]}"
    return $rc
}

# ═══════════════════════════════════════════════════════════════════
# FLAGS
# ═══════════════════════════════════════════════════════════════════

_em_hml_flags() {
    # Add or remove a flag on a message in the current folder
    # Args: action (add|remove), message_id, flag
    # Returns: himalaya's exit code (its error goes to stderr), or 69 for list
    local action="$1" msg_id="$2" flag="${(L)3}"
    if [[ "$action" == list ]]; then
        _flow_log_error "Listing flags is not available on himalaya v2/v3" >&2
        return 69
    fi
    _em_validate_msg_id "$msg_id" >&2 || return 1
    _em_hml_run flag "$action" -m "${FLOW_EMAIL_FOLDER:-INBOX}" -f "$flag" -- "$msg_id"
}

# ═══════════════════════════════════════════════════════════════════
# DELETE / MOVE / EXPUNGE
# ═══════════════════════════════════════════════════════════════════

_em_hml_message_ids_ok() {
    # himalaya hands ids to the server as given, and there "1:*" means every message
    # Args: IDs...
    [[ $# -gt 0 ]] || return 1
    local id
    for id in "$@"; do
        _em_validate_msg_id "$id" >&2 || return 1
    done
}

_em_hml_trash_folder() {
    # Find the account's trash folder: $FLOW_EMAIL_TRASH_FOLDER, else the folder
    # the server marks as trash, else one named "Trash"
    # Returns: name on stdout; 69 if there is none to be found
    if [[ -n "$FLOW_EMAIL_TRASH_FOLDER" ]]; then
        print -r -- "$FLOW_EMAIL_TRASH_FOLDER"
        return 0
    fi
    local json name
    json=$(_em_hml_mailboxes) || return $?
    name=$(print -r -- "$json" | jq -r '
        [(.mailboxes[] | select((.role // "" | ascii_downcase) == "trash")),
         (.mailboxes[] | select(.name == "Trash"))][0].name // empty')
    if [[ -z "$name" ]]; then
        _flow_log_error "Cannot tell which folder is the trash" >&2
        echo "Set it: export FLOW_EMAIL_TRASH_FOLDER=\"<folder>\" (em folders lists them)" >&2
        return 69
    fi
    print -r -- "$name"
}

_em_hml_delete() {
    # Move message(s) to the trash folder. Not `himalaya message delete`: that
    # erases for good when the message is already in the trash.
    # Args: folder, IDs...
    local folder="$1" trash; shift
    _em_hml_message_ids_ok "$@" || return 1
    if [[ "$folder" == "INBOX" && -z "$FLOW_EMAIL_TRASH_FOLDER" ]] && _em_hml_version_gte "3.0.0"; then
        # v3 finds the trash itself, which saves a call; v2 needs the name
        trash="trash"
    else
        trash=$(_em_hml_trash_folder) || return $?
        if [[ "$folder" == "$trash" ]]; then
            _flow_log_error "Already in the trash. To erase for good: em delete --folder \"$trash\" --purge" >&2
            return 1
        elif [[ "${(L)folder}" == "${(L)trash}" || "${(L)folder}" == "trash" ]]; then
            # Same folder or another one? IDs differ between folders, so do not
            # suggest a purge
            _flow_log_error "Not deleted: the trash folder is \"$trash\", and \"$folder\" may be another name for it" >&2
            return 1
        fi
    fi
    _em_hml_move "$folder" "$trash" "$@"
}

_em_hml_purge() {
    # Erase message(s) in the trash folder for good
    # Args: trash folder, IDs...
    # Returns: 0 only if himalaya says it deleted them. Outside the trash it
    #          moves them there instead.
    local folder="$1" json rc action; shift
    _em_hml_message_ids_ok "$@" || return 1
    json=$(_em_hml_json 'has("action")' message delete -m "$folder" --json -- "$@"); rc=$?
    (( rc == 0 )) || return $rc
    action=$(print -r -- "$json" | jq -r .action)
    if [[ "$action" == "deleted" ]]; then
        _em_hml_all_done "Erased" "$folder" "$json" "$@"
        return $?
    fi
    _flow_log_error "Not erased: himalaya reports \"$action\" for $folder" >&2
    return 1
}

_em_hml_all_done() {
    # himalaya exits 0 on IMAP even when no ID matched; its reply has the count
    # (v3 `count`, v2 only the sentence "2 messages successfully moved")
    # Args: verb, folder, reply, IDs...
    # Returns: 1 if the count is known and is 0, 3 if only some were done
    local verb="$1" folder="$2" count; shift 2
    count=$(print -r -- "$1" | jq -r '
        .count // (.message // "" | if startswith("No message") then 0 else (capture("^(?<n>[0-9]+) ").n // empty) end)'); shift
    local -aU ids; ids=("$@")
    [[ "$count" == <-> ]] && (( count < ${#ids} )) || return 0
    _flow_log_error "$verb $count of ${#ids} email(s); the others are not in $folder" >&2
    (( count == 0 )) && return 1
    return 3
}

_em_hml_move() {
    # Move message(s) between folders
    # Args: source_folder, target_folder, IDs...
    # Returns: 0 only if himalaya moved all of them; 3 if it moved some
    local src="$1" dst="$2" json rc; shift 2
    _em_hml_message_ids_ok "$@" || return 1
    json=$(_em_hml_json '(.message // .count) != null' message move -f "$src" -t "$dst" --json -- "$@"); rc=$?
    # v3 exits 3 whether it moved some or none; only the count tells
    (( rc == 0 || rc == 3 )) || return $rc
    [[ -n "$json" ]] || return 1
    _em_hml_all_done "Moved" "$src" "$json" "$@" || return $?
    return $rc
}

_em_hml_expunge() {
    # Permanently remove ALL messages flagged as Deleted from a folder,
    # including those another mail client flagged
    # Args: folder
    # Returns: 69 if the account has no IMAP
    local folder="$1" rc
    _em_hml_run imap expunge -- "$folder"; rc=$?
    (( rc == 69 )) && _em_hml_no_backend "Expunge"
    return $rc
}

# ═══════════════════════════════════════════════════════════════════
# FOLDERS
# ═══════════════════════════════════════════════════════════════════

_em_hml_folder_create() {
    # Create a new mail folder
    # Args: folder_name
    # Security: validates name, uses -- terminator before user-supplied name
    local name="$1"
    if ! _em_validate_folder_name "$name"; then
        return 1
    fi
    local rc
    if _em_hml_version_gte "3.0.0"; then
        _em_hml_run mailbox create -- "$name"; rc=$?
    else
        _em_hml_run imap create -- "$name"; rc=$?
    fi
    (( rc == 69 )) && _em_hml_no_backend "Creating a folder"
    return $rc
}

_em_hml_folder_delete() {
    # Delete a mail folder
    # Args: folder_name
    # Security: validates name, uses -- terminator before user-supplied name
    #
    # Never pass the name to `himalaya mailbox delete`: it looks the name up in
    # the config's mailbox.alias and the server's roles first, so with
    # alias.archive = "All Mail" deleting "Archive" deletes "All Mail".
    # `imap delete` takes the exact name. Without IMAP, v3 deletes by id.
    local name="$1"
    if ! _em_validate_folder_name "$name"; then
        return 1
    fi

    local rc
    _em_hml_run imap delete -- "$name"; rc=$?
    (( rc == 69 )) || return $rc
    if ! _em_hml_version_gte "3.0.0"; then
        _em_hml_no_backend "Deleting a folder"
        return 69
    fi

    local json
    json=$(_em_hml_mailboxes) || return $?
    local -a found
    found=("${(@f)$(print -r -- "$json" | jq -r --arg n "$name" '.mailboxes[] | select(.name == $n) | .id')}")
    if [[ -z "${found[1]}" ]]; then
        _flow_log_error "Folder not found: $name" >&2
        return 1
    fi
    # Two folders with this name, or an id that could be read as an alias
    # (himalaya ignores case when it looks up aliases)
    if (( ${#found} > 1 )) || [[ "${(L)found[1]}" == "${(L)name}" ]]; then
        _flow_log_error "Cannot tell himalaya exactly which folder to delete: $name" >&2
        echo "Delete it in your mail client instead." >&2
        return 69
    fi
    _em_hml_run mailbox delete -- "${found[1]}"
}

# ═══════════════════════════════════════════════════════════════════
# ATTACHMENT OPERATIONS
# ═══════════════════════════════════════════════════════════════════

_em_hml_attachment_list() {
    # List attachments of a message in the current folder
    # Args: message_id
    # Returns: JSON array of {id, filename, mime_type, size}; exit code of _em_hml_json
    local msg_id="$1" json rc
    _em_validate_msg_id "$msg_id" >&2 || return 1
    json=$(_em_hml_json '.attachments | type == "array"' \
        attachment list -m "${FLOW_EMAIL_FOLDER:-INBOX}" --json -- "$msg_id"); rc=$?
    [[ -n "$json" ]] && print -r -- "$json" | jq -c '[.attachments[] | {id, filename, mime_type: .mime, size}]'
    return $rc
}

_em_hml_attachment_download() {
    # Download the attachment(s) with this name to a directory
    # Args: message_id, filename (exact, or as `em attach list` prints it, with
    #       control characters shown as spaces, if only one fits), output_dir
    # Returns: the saved paths, one per line; 1 if the message has no such file
    local msg_id="$1" file="$2" out_dir="${3:-.}" json
    json=$(_em_hml_attachment_list "$msg_id") || return $?
    local -a found
    found=("${(@f)$(print -r -- "$json" | jq -r --arg f "$file" '
        [.[] | select(.filename == $f)] as $same
        | if $same != [] then $same else [.[] | select(.filename // "" | gsub("[[:cntrl:]]"; " ") == $f)] | select(length == 1) end
        | .[].id')}")
    found=("${(@)found:#}")
    [[ ${#found} -gt 0 ]] || return 1
    _em_hml_attachments "$msg_id" "$out_dir" "${found[@]}"
}

# ═══════════════════════════════════════════════════════════════════
# WATCH (turned off)
# ═══════════════════════════════════════════════════════════════════

_em_hml_watch() {
    # himalaya 1 had `envelope watch` and `message watch`; 2 and 3 have neither
    # Returns: 69
    _flow_log_error "Watching a folder is not available on himalaya v2/v3" >&2
    return 69
}
