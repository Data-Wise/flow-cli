#!/usr/bin/env zsh
# ══════════════════════════════════════════════════════════════════════════════
# Email AI Abstraction Layer — Backend selection, prompts, fallback
# ══════════════════════════════════════════════════════════════════════════════
#
# File:         lib/em-ai.zsh
# Version:      0.1
# Date:         2026-02-10
#
# Used by:      lib/dispatchers/email-dispatcher.zsh, lib/em-cache.zsh
#
# Backends:     claude CLI, agy CLI, gemini CLI (legacy) (extensible)
# Design:       Per-operation backend selection, timeout, fallback chain,
#               cache integration to avoid redundant AI calls.
#
# ══════════════════════════════════════════════════════════════════════════════

# ═══════════════════════════════════════════════════════════════════
# BACKEND CONFIGURATION
# ═══════════════════════════════════════════════════════════════════

typeset -gA _EM_AI_BACKENDS=(
    [claude_cmd]="claude"
    [claude_flags]="-p --output-format text"
    [claude_extra_args]=""
    [agy_cmd]="agy"
    [agy_flags]="-p"
    [agy_extra_args]="${FLOW_EMAIL_AGY_EXTRA_ARGS:-}"
    [gemini_cmd]="gemini"
    [gemini_flags]=""
    [gemini_extra_args]="${FLOW_EMAIL_GEMINI_EXTRA_ARGS:--e none}"
    [default]="${FLOW_EMAIL_AI:-claude}"
    [timeout]="${FLOW_EMAIL_AI_TIMEOUT:-15}"
)

# Per-operation defaults (timeout in seconds)
typeset -gA _EM_AI_OP_TIMEOUT=(
    [classify]=10
    [summarize]=15
    [draft]=30
    [schedule]=15
    [template]=20
    [todo]=15
)

# ═══════════════════════════════════════════════════════════════════
# CORE QUERY FUNCTION
# ═══════════════════════════════════════════════════════════════════

_em_ai_query() {
    # Core AI query function with cache, timeout, fallback
    # Args:
    #   $1 - operation: classify|summarize|draft|schedule|template
    #   $2 - prompt: the system/instruction prompt
    #   $3 - input: email content to process
    #   $4 - backend_override: force specific backend (optional)
    #   $5 - cache_key: message ID for caching (optional)
    #
    # Returns: AI response on stdout, exit code 0/1
    local operation="$1"
    local prompt="$2"
    local input="$3"
    local backend_override="$4"
    local cache_key="${5:-}"

    # --- Step 1: Cache check ---
    if [[ -n "$cache_key" ]] && typeset -f _em_cache_get &>/dev/null; then
        local cached
        cached=$(_em_cache_get "$operation" "$cache_key" 2>/dev/null)
        if [[ -n "$cached" ]]; then
            print -r -- "$cached"
            return 0
        fi
    fi

    # --- Step 2: Backend selection ---
    local backend
    if [[ -n "$backend_override" ]]; then
        backend="$backend_override"
    else
        backend=$(_em_ai_backend_for_op "$operation")
    fi

    # --- Step 3: Execute with timeout ---
    local timeout_s
    timeout_s=$(_em_ai_timeout_for_op "$operation")
    local result=""
    result=$(_em_ai_execute "$backend" "$prompt" "$input" "$timeout_s" "$operation")
    local exit_code=$?

    # --- Step 4: Fallback on failure ---
    if [[ $exit_code -ne 0 ]]; then
        local fallback
        for fallback in $(_em_ai_fallback_chain "$backend"); do
            _flow_log_debug "em-ai: trying fallback backend: $fallback" 2>/dev/null
            result=$(_em_ai_execute "$fallback" "$prompt" "$input" "$timeout_s" "$operation")
            exit_code=$?
            [[ $exit_code -eq 0 ]] && break
        done
    fi

    # --- Step 5: Cache result ---
    if [[ $exit_code -eq 0 && -n "$cache_key" && -n "$result" ]]; then
        if typeset -f _em_cache_set &>/dev/null; then
            _em_cache_set "$operation" "$cache_key" "$result"
        fi
    fi

    # --- Step 6: Log usage ---
    if typeset -f _flow_ai_log_usage &>/dev/null; then
        _flow_ai_log_usage "em" "em:$operation" \
            "$( [[ $exit_code -eq 0 ]] && echo true || echo false )" \
            "0" 2>/dev/null
    fi

    [[ $exit_code -eq 0 ]] && print -r -- "$result"
    return $exit_code
}

# ═══════════════════════════════════════════════════════════════════
# BACKEND EXECUTION
# ═══════════════════════════════════════════════════════════════════

_em_ai_validate_extra_args() {
    # Validate extra_args string against a strict allowlist (Finding 13)
    # Only permits: letters, digits, hyphens, underscores, spaces
    # Rejects: semicolons, pipes, backticks, $(), redirection, etc.
    # Args: args_string
    # Returns: 0 if safe, 1 if rejected
    local args="$1"

    # Empty args are always safe
    [[ -z "$args" ]] && return 0

    # Allowlist: flag-like tokens only (e.g. "--model claude-3-5-sonnet", "-e none")
    if [[ ! "$args" =~ ^[-a-zA-Z0-9_[:space:]]*$ ]]; then
        _flow_log_error "em-ai: extra_args contains disallowed characters: $args"
        _flow_log_error "Only letters, digits, hyphens, underscores and spaces are permitted"
        return 1
    fi
    return 0
}

_em_ai_execute() {
    # Execute a single AI backend call
    # Args: backend, prompt, input, timeout_seconds, operation (optional, for agy validation)
    # Security (Finding 13): extra_args validated via _em_ai_validate_extra_args
    local backend="$1" prompt="$2" input="$3" timeout_s="${4:-15}" operation="${5:-}"

    case "$backend" in
        claude)
            if ! command -v claude &>/dev/null; then
                return 1
            fi
            local extra="${_EM_AI_BACKENDS[claude_extra_args]:-}"
            # Finding 13: validate before word-splitting and interpolating into command
            if ! _em_ai_validate_extra_args "$extra"; then
                return 1
            fi
            print -r -- "$input" | timeout "$timeout_s" \
                claude -p "$prompt" --output-format text ${=extra} 2>/dev/null
            local rc=$?
            if [[ $rc -eq 124 ]]; then
                _flow_log_warning "AI timed out (claude, ${timeout_s}s)" 2>/dev/null
            fi
            return $rc
            ;;
        agy)
            if ! command -v agy &>/dev/null; then
                return 1
            fi
            local extra="${_EM_AI_BACKENDS[agy_extra_args]:-}"
            # Finding 13: validate before word-splitting and interpolating into command
            if ! _em_ai_validate_extra_args "$extra"; then
                return 1
            fi
            # IMPORTANT: capture agy's output via a temp file, NOT $(...) command
            # substitution. agy has been observed to spawn a process that keeps
            # the stdout pipe open after the main agy process exits/is killed —
            # $(...) then blocks forever (or dies silently) waiting for EOF on
            # that pipe, even though `timeout` correctly killed the direct agy
            # process. Redirecting to a real file sidesteps the pipe entirely.
            local tmpfile
            tmpfile=$(mktemp "${TMPDIR:-/tmp}/em-ai-agy.XXXXXX") || return 1
            print -r -- "$input" | timeout "$timeout_s" \
                agy -p "$prompt" ${=extra} >"$tmpfile" 2>/dev/null
            local rc=$?
            local raw
            raw=$(<"$tmpfile")
            rm -f "$tmpfile"
            if [[ $rc -eq 124 ]]; then
                _flow_log_warning "AI timed out (agy, ${timeout_s}s)" 2>/dev/null
                return $rc
            fi
            if [[ $rc -ne 0 ]]; then
                return $rc
            fi
            # agy has no clean-output flag and can exit 0 on degenerate input
            # (e.g. bad --model, ignored prompt) — never trust its exit code alone.
            local cleaned
            cleaned=$(_em_ai_agy_clean_output "$raw")
            if ! _em_ai_agy_looks_valid "$operation" "$cleaned"; then
                _flow_log_warning "em-ai: agy returned an unusable response, falling back" 2>/dev/null
                return 1
            fi
            print -r -- "$cleaned"
            return 0
            ;;
        gemini)
            if ! command -v gemini &>/dev/null; then
                return 1
            fi
            local extra="${_EM_AI_BACKENDS[gemini_extra_args]:-}"
            # Finding 13: validate before word-splitting and interpolating into command
            if ! _em_ai_validate_extra_args "$extra"; then
                return 1
            fi
            print -r -- "$input" | timeout "$timeout_s" \
                gemini ${=extra} "$prompt" 2>/dev/null
            local rc=$?
            if [[ $rc -eq 124 ]]; then
                _flow_log_warning "AI timed out (gemini, ${timeout_s}s)" 2>/dev/null
            fi
            return $rc
            ;;
        none|off)
            return 1
            ;;
        *)
            _flow_log_error "em-ai: unknown backend: $backend" 2>/dev/null
            return 1
            ;;
    esac
}

# ═══════════════════════════════════════════════════════════════════
# AGY OUTPUT VALIDATION
# ═══════════════════════════════════════════════════════════════════
# agy (Antigravity CLI) has no clean-output flag: it appends an
# unrequested markdown status block to every response, and has been
# observed to exit 0 with a canned "system operational" response on
# degenerate input (e.g. an invalid --model). These helpers strip the
# boilerplate and reject responses that look like the canned fallback,
# since agy's own exit code cannot be trusted to signal failure.

_em_ai_agy_clean_output() {
    # Strip agy's appended status block from its response.
    # Args: raw_output
    local raw="$1"
    # Cut everything from the first "---" separator line or a
    # "**🟢 DONE" / "⏭️ NEXT" style marker onward.
    print -r -- "$raw" | sed -E '/^---[[:space:]]*$/,$d; /\*\*?(🟢|⏭️|⚠️|🔗)/,$d'
}

_em_ai_agy_looks_valid() {
    # Sanity-check an agy response beyond its (untrustworthy) exit code.
    # Args: operation, cleaned_output
    # Returns: 0 if the response looks like a real answer, 1 if it looks
    # like agy's canned "system operational" boilerplate.
    local operation="$1" output="$2"

    [[ -z "$output" ]] && return 1

    # Known canned-response phrases observed when agy ignores the prompt.
    if [[ "$output" == *"system is operational"* || "$output" == *"System is operational"* \
        || "$output" == *"what are we working on"* || "$output" == *"What are we working on"* \
        || "$output" == *"ready for causal inference"* ]]; then
        return 1
    fi

    # classify/summarize expect a short single line/word — a suspiciously
    # long response for these operations is more likely boilerplate than
    # a real answer.
    case "$operation" in
        classify)
            [[ ${#output} -gt 40 ]] && return 1
            ;;
        summarize)
            [[ ${#output} -gt 200 ]] && return 1
            ;;
    esac

    return 0
}

# ═══════════════════════════════════════════════════════════════════
# BACKEND SELECTION HELPERS
# ═══════════════════════════════════════════════════════════════════

_em_ai_backend_for_op() {
    # Get configured backend for an operation
    # Reads live FLOW_EMAIL_AI env var (not frozen default)
    local operation="$1"
    echo "${FLOW_EMAIL_AI:-${_EM_AI_BACKENDS[default]}}"
}

_em_ai_timeout_for_op() {
    # Get timeout for an operation
    local operation="$1"
    echo "${_EM_AI_OP_TIMEOUT[$operation]:-${_EM_AI_BACKENDS[timeout]}}"
}

_em_ai_fallback_chain() {
    # Return fallback backends (excluding the one that just failed)
    # agy is preferred over gemini (legacy, kept for existing configs).
    local failed_backend="$1"
    local -a chain=(claude agy gemini)
    local fb
    for fb in "${chain[@]}"; do
        [[ "$fb" != "$failed_backend" ]] && command -v "$fb" &>/dev/null && echo "$fb"
    done
}

_em_ai_available() {
    # Check which AI backends are available
    # Returns: space-separated list of available backends
    local -a available=()
    command -v claude &>/dev/null && available+=(claude)
    command -v agy &>/dev/null && available+=(agy)
    command -v gemini &>/dev/null && available+=(gemini)
    echo "${available[*]}"
}

# ═══════════════════════════════════════════════════════════════════
# OPERATION-SPECIFIC PROMPTS
# ═══════════════════════════════════════════════════════════════════

_em_ai_classify_prompt() {
    cat <<'PROMPT'
You are classifying emails for a university professor (statistics department).
Classify this email into exactly ONE category. Return ONLY the category name.

Categories:
- student (student email: absence notice, question, grade inquiry, assignment help, accommodation follow-up)
- colleague (faculty/staff discussion: hiring committee, departmental business, research collaboration, CC'd threads)
- admin-action (requires YOUR specific action: accommodation letter, review request, form to complete, deadline addressed to you)
- scheduling (meeting request, event RSVP, calendar invite, office hours — directed at you personally)
- admin-info (FYI only: university-wide blast, mailing list announcement, policy notice, graduation ceremony info)
- newsletter (professional journal, academic association digest, APA/AMS updates)
- vendor (commercial marketing, textbook promotion, EdTech sales pitch, cold outreach from companies like Wiley, Pearson, JoVE, SaaS tools)
- automated (CI/CD, GitHub, system alerts, delivery receipts, password resets)
- urgent (deadline today, emergency, escalation, time-sensitive action required)

Hints:
- Emails to *-L@LIST.UNM.EDU are mailing lists (usually admin-info or colleague)
- Emails from *@info.*.com, *@*.ai, *e-service@* are almost always vendor
- A faculty hiring discussion CC'd to you = colleague (not personal)
- Student absence or accommodation = student (not admin-info)
- ARC accommodation letter = admin-action (requires follow-up with student)

Return only the category name, nothing else.
PROMPT
}

_em_ai_summarize_prompt() {
    cat <<'PROMPT'
You are summarizing emails for a university professor (statistics department).
Summarize this email in exactly ONE line (max 80 characters).
Focus on: who wants what and by when.
No greeting, no pleasantries. Just the core ask or information.

Academic shortcuts:
- Student absence → "Student [name]: absent [date], requests notes"
- ARC accommodation → "ARC letter for [student]: [accommodation type]"
- Committee thread → "[committee]: [decision/question]"
- Mailing list blast → "[topic] — FYI only"

Return only the summary line, nothing else.
PROMPT
}

_em_ai_draft_prompt() {
    local context_file="$1"
    local template_content="$2"

    local base_prompt='You are drafting replies for a university professor in the statistics department.
Draft a reply to this email. Be professional, concise, and helpful.

Category-specific guidance:
- student: Warm but professional. Address by first name. Acknowledge their situation.
- colleague: Faculty peer tone. Brief, collegial. Match their formality level.
- admin-action: Acknowledge receipt, confirm you will complete the action, give timeline.
- scheduling: Accept/decline clearly. Suggest alternatives if declining.
- urgent: Prioritize the action. Be direct about what you will do and when.'

    # Inject project context if available
    if [[ -n "$context_file" && -f "$context_file" ]]; then
        base_prompt+="

Context about the sender/topic (use this to personalize the reply):
$(cat "$context_file")"
    fi

    # Inject template structure if provided
    if [[ -n "$template_content" ]]; then
        base_prompt+="

Use this template structure (adapt tone and specifics to the email):
$template_content"
    fi

    base_prompt+='

Rules:
- Match the formality level of the original email
- Be direct and helpful
- If the email asks a question, answer it
- If the email requests action, acknowledge and commit to timeline
- Keep it under 200 words unless the topic requires more detail
- Do NOT add a subject line. Return only the reply body.'

    echo "$base_prompt"
}

_em_ai_prompt_with_instructions() {
    # Build draft prompt enhanced with user instructions
    # Mirrors himalaya.nvim pattern: appends "User instructions: ..." to base prompt
    # Args: $1 = user instruction text
    local instructions="$1"
    local base_prompt
    base_prompt=$(_em_ai_draft_prompt)

    echo "${base_prompt}

User instructions: ${instructions}

IMPORTANT: Follow the user's instructions above as the primary guide for tone,
content, and intent. The category-specific guidance is secondary."
}

_em_ai_schedule_prompt() {
    cat <<'PROMPT'
Extract any dates, times, deadlines, or meeting information from this email.

Return JSON (and ONLY JSON, no markdown fences) in this format:
{
  "events": [
    {
      "title": "Brief event title",
      "date": "YYYY-MM-DD",
      "time": "HH:MM" or null,
      "duration_minutes": number or null,
      "location": "string" or null,
      "type": "meeting|deadline|event|office-hours"
    }
  ]
}

If no dates/times found, return: {"events": []}
PROMPT
}

_em_ai_todo_prompt() {
    cat <<'PROMPT'
Extract action items from this email. Return ONLY a plain text list, one item per line.

Rules:
- Maximum 5 action items
- Each item is a single concise sentence (imperative form)
- Only include actionable tasks (not FYI items)
- If no action items found, return exactly: NONE

Example output:
Review attached syllabus draft by Friday
Submit travel reimbursement form
Schedule meeting with department chair
PROMPT
}

# ═══════════════════════════════════════════════════════════════════
# CATEGORY DISPLAY
# ═══════════════════════════════════════════════════════════════════

_em_category_icon() {
    # Map AI classification to display icon
    local category="$1"
    case "$category" in
        student)           echo "${_C_BLUE}S${_C_NC}" ;;
        colleague)         echo "${_C_GREEN}C${_C_NC}" ;;
        admin-action)      echo "${_C_RED}!${_C_NC}" ;;
        admin-info)        echo "${_C_DIM}i${_C_NC}" ;;
        scheduling)        echo "${_C_CYAN}@${_C_NC}" ;;
        newsletter)        echo "${_C_DIM}N${_C_NC}" ;;
        vendor)            echo "${_C_DIM}V${_C_NC}" ;;
        automated)         echo "${_C_DIM}A${_C_NC}" ;;
        urgent)            echo "${_C_RED}U${_C_NC}" ;;
        *)                 echo " " ;;
    esac
}


# ═══════════════════════════════════════════════════════════════════
# RUNTIME BACKEND SWITCHING
# ═══════════════════════════════════════════════════════════════════

_em_ai_cmd() {
    [[ "$1" == "--help" || "$1" == "-h" || "$1" == "help" ]] && { _em_help; return 0; }
    case "${1:-}" in
        "")       _em_ai_status ;;
        toggle)   _em_ai_toggle ;;
        auto)     _em_ai_switch "auto" ;;
        *)        _em_ai_switch "$1" ;;
    esac
}

_em_ai_switch() {
    local backend="$1"

    # Validate backend
    case "$backend" in
        claude|agy|gemini|none|auto) ;;  # known backends
        *)
            if ! command -v "$backend" &>/dev/null; then
                _flow_log_error "Unknown backend: $backend"
                echo "Available: $(_em_ai_available)"
                echo "Valid: claude, agy, gemini, none, auto"
                return 1
            fi
            ;;
    esac

    # Mutate the live environment
    export FLOW_EMAIL_AI="$backend"
    _EM_AI_BACKENDS[default]="$backend"

    _flow_log_success "AI backend → $backend"
}

_em_ai_toggle() {
    local avail_str="$(_em_ai_available)"
    local -a available=( ${=avail_str} )
    [[ ${#available} -eq 0 ]] && { _flow_log_error "No AI backends available"; return 1; }

    local current="${FLOW_EMAIL_AI:-claude}"
    local idx=1
    local i
    for (( i=1; i<=${#available}; i++ )); do
        [[ "${available[$i]}" == "$current" ]] && { idx=$i; break; }
    done
    local next_idx=$(( (idx % ${#available}) + 1 ))
    _em_ai_switch "${available[$next_idx]}"
}

_em_ai_status() {
    echo -e "${_C_BOLD}Email AI Backend${_C_NC}"
    echo ""
    echo -e "  Current:     ${_C_CYAN}${FLOW_EMAIL_AI:-claude}${_C_NC}"
    echo -e "  Available:   ${_C_DIM}$(_em_ai_available)${_C_NC}"
    echo -e "  Timeout:     ${_C_DIM}${FLOW_EMAIL_AI_TIMEOUT:-30}s${_C_NC}"

    # Show extra_args if set
    local gemini_extra="${_EM_AI_BACKENDS[gemini_extra_args]:-}"
    local claude_extra="${_EM_AI_BACKENDS[claude_extra_args]:-}"
    local agy_extra="${_EM_AI_BACKENDS[agy_extra_args]:-}"
    if [[ -n "$claude_extra" ]]; then
        echo -e "  Claude args: ${_C_DIM}${claude_extra}${_C_NC}"
    fi
    if [[ -n "$agy_extra" ]]; then
        echo -e "  Agy args:    ${_C_DIM}${agy_extra}${_C_NC}"
    fi
    if [[ -n "$gemini_extra" ]]; then
        echo -e "  Gemini args: ${_C_DIM}${gemini_extra}${_C_NC} (legacy)"
    fi

    echo ""
    echo -e "  ${_C_DIM}Switch: em ai claude | em ai agy | em ai gemini | em ai toggle${_C_NC}"
}
