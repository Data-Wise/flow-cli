#!/usr/bin/env zsh
# ══════════════════════════════════════════════════════════════════════════════
# Email Helpers — Config, safety gate, draft file utilities
# ══════════════════════════════════════════════════════════════════════════════
#
# File:         lib/email-helpers.zsh
# Version:      0.5 (Phase 4+5 — AI pipeline + config + doctor)
# Date:         2026-02-10
#
# Used by:      lib/dispatchers/email-dispatcher.zsh
# Backend:      himalaya CLI
#
# ══════════════════════════════════════════════════════════════════════════════

# ═══════════════════════════════════════════════════════════════════
# CONFIGURATION LOADER
# ═══════════════════════════════════════════════════════════════════
#
# Loads .flow/email.conf (shell key=value format) from project root.
# Falls back to env vars which are already set by email-dispatcher.zsh.
#
# Example .flow/email.conf:
#   FLOW_EMAIL_AI=claude         # claude | gemini | none
#   FLOW_EMAIL_PAGE_SIZE=25      # Inbox page size
#   FLOW_EMAIL_FOLDER=INBOX      # Default folder
#   FLOW_EMAIL_AI_TIMEOUT=30     # AI draft timeout in seconds

_em_load_config() {
    # Safe config loader: parses key=value files WITHOUT sourcing them.
    # Replaces the previous `source "$config_file"` approach which allowed
    # arbitrary shell code execution from user-controlled config files (Finding 3).
    #
    # Allowlisted keys only. Unknown keys are silently ignored.
    # Values may be single- or double-quoted (quotes are stripped).
    # Comments (#) and blank lines are skipped.
    local config_file="${FLOW_CONFIG_DIR}/email.conf"
    local project_config=""

    # Project-level config takes priority
    if typeset -f _flow_find_project_root &>/dev/null; then
        local proj_root
        proj_root=$(_flow_find_project_root 2>/dev/null)
        if [[ -n "$proj_root" && -f "${proj_root}/.flow/email.conf" ]]; then
            project_config="${proj_root}/.flow/email.conf"
        fi
    fi

    # Parse global config first, then project override (project wins)
    [[ -f "$config_file" ]] && _em_parse_config_file "$config_file"
    [[ -n "$project_config" ]] && _em_parse_config_file "$project_config"
}

_em_parse_config_file() {
    # Parse a key=value config file using an allowlist (Finding 3)
    # Never sources the file — reads line-by-line with pure ZSH builtins.
    #
    # Allowed keys and their target variables:
    #   FLOW_EMAIL_AI              -> FLOW_EMAIL_AI
    #   FLOW_EMAIL_PAGE_SIZE       -> FLOW_EMAIL_PAGE_SIZE
    #   FLOW_EMAIL_FOLDER          -> FLOW_EMAIL_FOLDER
    #   FLOW_EMAIL_TRASH_FOLDER    -> FLOW_EMAIL_TRASH_FOLDER
    #   FLOW_EMAIL_AI_TIMEOUT      -> FLOW_EMAIL_AI_TIMEOUT
    #   FLOW_EMAIL_CACHE_MAX_MB    -> FLOW_EMAIL_CACHE_MAX_MB
    #   FLOW_EMAIL_CACHE_WARM      -> FLOW_EMAIL_CACHE_WARM
    local config_path="$1"

    # Allowlist: only these keys will be set
    local -A _ALLOWED_KEYS=(
        [FLOW_EMAIL_AI]=1
        [FLOW_EMAIL_PAGE_SIZE]=1
        [FLOW_EMAIL_FOLDER]=1
        [FLOW_EMAIL_TRASH_FOLDER]=1
        [FLOW_EMAIL_AI_TIMEOUT]=1
        [FLOW_EMAIL_CACHE_MAX_MB]=1
        [FLOW_EMAIL_CACHE_WARM]=1
    )

    local line key value
    while IFS= read -r line || [[ -n "$line" ]]; do
        # Skip blank lines and comments
        [[ -z "$line" || "$line" == \#* ]] && continue

        # Must match KEY=VALUE (no spaces around =)
        # KEY: alphanumeric + underscore only
        if [[ ! "$line" =~ ^([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]]; then
            continue
        fi

        key="${match[1]}"
        value="${match[2]}"

        # Reject any key not in the allowlist
        [[ -z "${_ALLOWED_KEYS[$key]}" ]] && continue

        # Strip surrounding single or double quotes from value
        if [[ "$value" == \"*\" ]]; then
            value="${value#\"}"
            value="${value%\"}"
        elif [[ "$value" == \'*\' ]]; then
            value="${value#\'}"
            value="${value%\'}"
        fi

        # Strip inline comments (# not inside quotes — already unquoted above)
        value="${value%%  #*}"   # double-space before # is comment
        value="${value%% }"      # trim trailing space
        value="${value%%	}"     # trim trailing tab

        # Export the allowlisted key
        export "$key"="$value"
    done < "$config_path"
}

# ═══════════════════════════════════════════════════════════════════
# TEMP FILE HELPERS
# ═══════════════════════════════════════════════════════════════════

_em_open_in_editor() {
    # Args: file
    # Returns: the editor's exit code
    local -a editor=("${EDITOR:-nvim}")
    # $EDITOR may hold flags ("code --wait"), or be a path with spaces
    command -v "$editor[1]" &>/dev/null || editor=("${(@Q)${(z)EDITOR}}")
    # A modeline in the file would be mailed with it
    [[ "${editor[1]:t}" == (|n|m|g)vim ]] && editor+=(-c 'set ft=mail')
    "${editor[@]}" "$1"
}
