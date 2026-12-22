# SPEC: Make `em` work on himalaya v3 (and v2.2.1)

**Status:** revision 5, 2026-12-20 (after two adversarial reviews, two code reviews and a grill of the open questions)
**Issue:** #542 | **Target:** v7.18.x

## Objective

`em` is written for himalaya v1. On himalaya v2.2.1 and v3.0.0 most of its calls fail with
`unrecognized subcommand` or `unexpected argument`. Homebrew ships 3.0.0, so that is the version users
get today. Success: `em` reads, writes, flags, moves and manages folders on v3, works on v2.2.1 where the
CLI allows it, tells v1 users to upgrade, and fails loudly (never silently) for features himalaya no
longer has.

CI never notices: it has no himalaya, so the e2e suite skips, and the existing tests define a
`himalaya()` shell function that echoes any arguments, so stale v1 flags pass.

## Assumptions

1. v3.0.0 is primary. v2.2.1 is best effort, with the differences in table B gated.
2. v1 is dropped: not tested, and `em` refuses to run on it with an upgrade message.
3. Verified with `<binary> <subcommand> --help` and `--version` only. Nothing was run against a mail
   account, so `--json` field shapes (including flag-name case), exit codes and the rendering of
   HTML-only mail are **unverified**. Slice 2 starts by checking them (see Slices).
4. The inventory comes from grep over `lib/`, `commands/`, `completions/`, `hooks/`, `scripts/` and
   `tests/`, including heredocs and `sh -c` strings. `tests/cli/*.sh` and `*.lua` were listed but
   not read line by line; slice 4 owns them.

## Inventory (verified 2026-12-20)

Status is v2.2.1 / v3.0.0. On both: `--json` replaces `--output json`; there is no `--output` or `-o`;
`-a/--account` and `-b/--backend` are global.

### A. Calls that must change

| Call site | v1 call as written | Status | v2/v3 replacement |
|---|---|---|---|
| `em-himalaya.zsh:209` | `envelope list -f $f --page-size N --output json` | differs / differs | `-m $f -s N --json` |
| `em-himalaya.zsh:416-417` (keyword search) | `envelope list -f $f --output json subject KW` | MISSING / MISSING | `envelope search -m $f --json <query>`. **Query grammar differs:** v2 `subject <pattern>`, v3 `subject:<pattern>` (pimdir language). Needs a per-version query builder that quotes or escapes the user keyword for each grammar (a keyword such as `re: invoice`, or one containing `is:`, `and`, quotes or spaces, must match literally); tests use hostile keywords |
| `em-himalaya.zsh:465` (unread count) | `envelope list -f $f --output json` then jq on `.flags` containing `Seen` | differs / differs | `-m $f --json`; the `Seen` match depends on the JSON flag spelling (unverified) |
| `em-himalaya.zsh:253` | `message read -f $f ID` | differs / differs | `-m $f ID`. Reads leave flags alone unless `--seen` is passed, so `em read` passes `--seen` and the fzf preview does not. Default output is a header plus one summary line per MIME part, not the body: use `--raw` or `--json` |
| `email-dispatcher.zsh:1337` (fzf preview heredoc) | `message read --no-headers --preview ID` | differs / differs | neither flag exists. Preview needs a redesign on `--raw` or `--json` and must not pass `--seen` |
| `em-himalaya.zsh:268,270` | `message write` | alias kept / alias kept | `message compose` (`write` still works). Prints RFC 5322 to stdout and does not open `$EDITOR`: use `--body`/`--body-file` |
| `em-himalaya.zsh:310,313` | `message reply [--all] ID`, body on stdin | differs / differs | stdin body is not read: use `--body-file`. `--all`/`-A` is v3 only; the ID argument is `<ID>` (v2) vs `<MESSAGE-ID>` (v3) |
| `em-himalaya.zsh:349,352` | `message forward ID`, body on stdin | differs / differs | `--body-file`; v3 adds `--no-attachments` |
| `em-himalaya.zsh:376-399`, dispatcher ~855, ~889 | `template reply/write/forward/send` | MISSING / MISSING | `message compose/reply/forward` without `--send` print RFC 5322 to stdout; pipe to `message send` |
| `em-himalaya.zsh:427` | `folder list` | MISSING / MISSING | `mailbox list` (`--counts`) |
| `em-himalaya.zsh:575` | `folder create -- NAME` | MISSING / renamed | v3 `mailbox create NAME`; v2 `imap create NAME` (IMAP only) |
| `em-himalaya.zsh:586` | `folder delete -- NAME` | MISSING / renamed | v3 `mailbox delete NAME`; v2 `imap delete NAME` (IMAP only) |
| `em-himalaya.zsh:520` | `folder expunge $f` | MISSING / MISSING | `imap expunge $f` on both (IMAP only; `mailbox expunge` does not exist) |
| `em-himalaya.zsh:489,490`; dispatcher 1467, 1695, 1744, 1984 | `flag add\|remove ID Seen/Flagged/Deleted` | differs / differs | `flag add\|remove -f FLAG [-m $f] IDS`. FLAG is a **lowercase enum**: `seen answered flagged draft` (v3 adds `important junk`). There is **no `deleted`** (see Decision 7) |
| `em-himalaya.zsh:505` | `message delete -f $f IDS` | differs / differs | `-m $f IDS` |
| `em-himalaya.zsh:513` | `message move -f SRC DST IDS` | differs / differs | `--from SRC --to DST IDS`. `-f` means `--from` on move and copy but `--flag` on flag commands. A missing `--to` fails at parse time, so the old form errors rather than misdirecting |
| `email-dispatcher.zsh:2788` | `_em_hml_move "$msg_id" "Snoozed" "$folder"` | latent bug | arguments are swapped relative to `_em_hml_move SRC DST IDS`; fix in slice 2 |
| `em-himalaya.zsh:603,605` | `attachment list [--output json] ID` | differs / differs | `--json`; `-i` (v2) vs `--inline` (v3) |
| `em-himalaya.zsh:477,616` | `attachment download ID --dir D` | ok / ok | add `-m $f` where a folder is set |
| `email-dispatcher.zsh:801` | `message send` with piped MIME | ok / ok | usage `[-- <MESSAGE>...]` (v2) vs `[MESSAGE]...` (v3). Pipe on stdin on both |
| `em-himalaya.zsh:33`; `commands/doctor.zsh:1446,1654` | `envelope list --page-size 1` | ok / ok | none; cover in the stub |
| `commands/doctor.zsh:1434,1650` | `account list` | ok / ok | first-token parsing takes the table header: parse `--json` instead |
| `tests/e2e-em-dispatcher.zsh:340` | `account list --output json \| jq .[0].email` | differs / differs | `--json`; row shape unverified |
| `tests/cli/*.sh` | `message list` | MISSING / MISSING | does not exist on either; slice 4 |

### B. v2.2.1 vs v3.0.0 deltas

| Item | v2.2.1 | v3.0.0 |
|---|---|---|
| Search language (`envelope search`) | shared: `subject <pattern>` | pimdir: `subject:<pattern>`, `is:unread` |
| `flag` values | `seen answered flagged draft` | adds `important junk` |
| `message reply --all` / `-A` | missing | present |
| `message forward --no-attachments` | missing | present |
| `mailbox create/delete` | missing | present |
| IDs on `message delete/move`, `flag add/remove/set` | optional `[IDS]...` | required `<IDS>...` |
| Reply/forward ID argument | `<ID>` | `<MESSAGE-ID>` |
| `-w/--max-width` on `envelope list/search`, `mailbox list` | present | missing |
| `--page-token`, `envelope search --sort` | missing | present |
| `attachment list` inline flag | `-i` | `--inline` |
| `attachment download` `--inline`, `--stdout` | missing | present |
| `message send` usage | `[-- <MESSAGE>...]` | `[MESSAGE]...` |
| `configure` wizard | present | missing |
| `account capability` | missing | present |
| Partial-failure exit code | n/a | 3 |

### C. Missing on both (no direct replacement)

`message watch`, `envelope watch` (`lib/em-watch.zsh:110`, `em-himalaya.zsh:531,628`), `flag list`,
`imap idle`, and `template *`. `message export` is also missing, but it **is replaceable**:
`message read --raw` covers the raw read (`em-himalaya.zsh:241`) and the header read that feeds
`em thread` (`:441`), and `message read --json` returns decoded text and HTML, so `em html` can be
rebuilt on it. Export sites: `em-himalaya.zsh:232,243,441` and `email-dispatcher.zsh:1357`.

### D. Version string and parsing

- v2 line 1: `himalaya v2.2.1 +jmap +gmail ...`; v3 line 1: `himalaya v3.0.0 +gmail +imap ...`.
- Parse rule: line 1, field 2, strip the leading `v`.
- `_em_hml_version` takes the last token of the whole multi-line output (`${raw##* }`), which is a git
  hash or `unknown`, and rejects it: **every version gate fails on both versions**.
- `commands/doctor.zsh:1349` parses line 1 and works. `_em_doctor_version_check`
  (`email-dispatcher.zsh:~3380`) strips non-digits from line 1 and breaks on a feature token containing a
  digit (such as `+m2dir`).

### E. Documentation and help text citing removed commands

`docs/guides/HIMALAYA-SETUP.md:252` (`account doctor`), `docs/guides/EMAIL-TUTORIAL.md:89`,
`docs/getting-started/faq.md:510`, `docs/reference/REFCARD-EMAIL-DISPATCHER.md:780,861` (`account add`),
`docs/guides/EMAIL-DISPATCHER-GUIDE.md:154,1927` (`account configure`),
`docs/tutorials/46-em-v2-features.md:244` (`envelope watch`), `docs/reference/MASTER-API-REFERENCE.md:6579`
(version parsing), `lib/em-himalaya.zsh:11,35,127` ("v1.0+", `himalaya 1.2.0`), `lib/em-render.zsh:321`
(comment, `--output json`), `email-dispatcher.zsh:3139,3296` and `commands/doctor.zsh:1354-1356` (the 1.0.0
threshold), `man/man1/em.1`. `completions/_em` has no himalaya calls, but its `create-folder`, `html`
and `watch` entries follow the decisions below.

## Decisions

1. **Versions.** v3.0.0 primary, v2.2.1 best effort, v1 unsupported. The version is checked once per
   run; v1 prints "himalaya 2.0 or newer is required" and exits 69. Output that cannot be parsed, or no
   himalaya on `PATH`, also exits 69 with a message naming the cause; it is never treated as v1 and never
   as supported. The cached version is per shell session and keyed on the binary path and its
   modification time, so `brew upgrade himalaya` in a live shell is picked up. The doctor threshold
   moves from 1.0.0 to 2.0.0.
2. **Folder management.** v3 uses `mailbox create/delete`; v2 uses `imap create/delete`; expunge is
   `imap expunge` on both. With no IMAP backend, the v2 calls and expunge report "not supported on
   this backend". *Confirmed 2026-12-20; it amends the earlier "IMAP only" decision.*
   **Amended 2026-12-21 (delete):** both versions first run `imap delete -- NAME`. v3's
   `mailbox delete NAME` looks the name up in the config's `mailbox.alias` and the server's roles before
   the folder names: on a throwaway maildir with `archive = "AllMail"`, `mailbox delete Archive` deleted
   `AllMail`. Without IMAP, v3 lists the mailboxes, needs an exact name match, and deletes by id; if the
   id equals the name it refuses with exit 69.
3. **Exit codes.** "Not available" and "not supported" use **exit 69** (EX_UNAVAILABLE), because the
   dispatcher already uses 2 for "discarded or cancelled" (`gate_result -eq 2`, callers return 0) and
   himalaya v3 uses 3 for partial errors. Existing callers are audited so none treats 69 as success.
4. **Surface errors.** Wrappers stop using `2>/dev/null` and `2>&1 | jq` in ways that hide a missing
   subcommand. Stderr from himalaya is passed through on failure, with the wrapper's own message.
   One deliberate exception: snooze (`email-dispatcher.zsh:2788`) used to swallow a move failure as "best
   effort, folder may not exist". It now creates the `Snoozed` folder first, and on any remaining failure
   prints one clean warning and does not print the success line.
   **Amended 2026-12-21 (snooze):** it moves first and creates `Snoozed` only if the move fails and the
   folder is missing, then retries. Creating first costs an extra IMAP call on every snooze.
5. **Disabled features.** `message watch`, `envelope watch` (so `em watch` and `lib/em-watch.zsh`) and
   `flag list` print "not available on himalaya v2/v3" and exit 69. `flag list` stays disabled: nothing
   in `lib/` calls `_em_hml_flags` with `list` (only add and remove are used).
   **As built (slice 4):** `em watch start` exits 69; `stop`, `status` and `log` stay, so a watcher from an
   older version can be stopped. The `flow doctor` setup wizard and the sample configs wrote himalaya 1
   keys; both now use keys that 2 and 3 accept.
6. **Export consumers:** `em read` raw output, `_em_hml_headers` and `em thread` move to
   `message read --raw`; `em html` and the fzf HTML fallback move to `message read --json` (decoded
   HTML). If real-account checks show the output unusable, that consumer is disabled with exit 69 and
   rebuilt later.
7. **Purge (`em rm --purge`).** The old path sets a `Deleted` flag and expunges, and there is no
   `deleted` flag. Purge works only on messages already in the trash folder, through
   `message delete -m <Trash> IDS`, which removes them for good (per himalaya's help; **unverified**,
   and checked in slice 2, see Decision 12). The trash folder is found the way himalaya finds it: the
   configured `mailbox.alias.trash`, else the backend's trash role, read from `account list --json` once
   `json-schema` pins its shape, with `FLOW_EMAIL_TRASH_FOLDER` as the override. From any other folder it prints
   "move to Trash first" and exits 69. A raw `imap store` plus expunge rebuild is rejected: it works on
   sequence numbers and raw flags, so a mistake purges the wrong mail.
   **Amended 2026-12-21 (slice 2 findings):**
   - `account list --json` has no aliases or roles. The trash folder is `FLOW_EMAIL_TRASH_FOLDER`, else the
     folder with role `trash` in `mailbox list --json`, else one named exactly `Trash`, else exit 69. The
     variable's old default, `Trash`, is gone: it was wrong on Exchange ("Deleted Items").
   - `--folder` must name that folder exactly. IDs belong to one folder, so treating a separate `Trash`
     as "Deleted Items" would erase other mail.
   - `message delete` replies `action: "deleted"` inside the trash and `"moved-to-trash"` elsewhere (seen on
     throwaway maildirs with both versions). `em` reports a purge only for `"deleted"`.
   - On IMAP, v2.2.1 exits 0 when no ID matches. `message move` says so in its reply, which `em` checks;
     `flag add` replies the same either way, so `em flag` on a missing ID still reports success.
   - Not verified on a real IMAP account: a move between two folders, delete and purge.
   - v3.0.0 rejects the config keys `message.delete.style` and `message.read.headers`.
8. **Flag names.** `em` lowercases flag names before calling himalaya, and its JSON consumers (`jq`
   matching `Seen`) are checked against the real `--json` flag spelling in slice 2.
9. **Compose and reply flow.** Himalaya prints plain RFC 5322 and does not compile MML
   (`<#part>`) or open an editor. `em send` already opens `$EDITOR` itself (dispatcher 788-801); reply and
   forward do the same: write a temp file, open the editor, pass `--body-file`. This replaces the
   `script(1)` "Discard" detection and the `return 2` contract of `_em_hml_reply`/`_em_hml_forward`
   (callers at dispatcher ~954, ~1101); that replacement is designed in slice 3, and the header `sed`
   rewrite and `_em_mml_inject_body` are re-examined against the new output.
   **Amended 2026-12-21 (slice 3 design):**
   - himalaya's `--json` draft becomes a plain-text file: From, To, Cc, Bcc and Subject lines, a blank line,
     the body. The user edits it, sees the preview and answers `[y/N/e]`. The copy that was shown is parsed
     and sent as flags, with `--posting-style none` so the original is not quoted twice. Any other header
     is refused.
   - Exit codes: 0 sent, 1 not sent (draft kept), 2 canceled (draft saved), 130 interrupted.
   - himalaya exits non-zero when the mail went out but the Sent copy failed. `em` warns and counts it as
     sent.
   - v3 forwards attachments and flags the original as answered or forwarded. v2 does neither, and the
     preview says how many attachments are left out.
   - himalaya adds its configured signature only when it sends, so the preview does not show it.
10. **Reply-all on v2.** v2 has no `--all`. `em reply --all` on v2 prints "not available on himalaya
    v2: upgrade to v3" and exits 69.
    **As built (slice 3):** it exits before any himalaya call, so no draft is made.
11. **Backend detection.** Prefer pinning with `-b imap` and reading himalaya's own error over parsing
    `account list`, whose row shape (name, backends with a config block, default marker) is unverified
    and does not say which backend a command uses. `himalaya json-schema` (offline, prints schemas only)
    is approved for slice 2 to pin the `--json` shapes. Detection rule, tested in slice 1 with the stub:
    a call pinned with `-b imap` that exits non-zero with himalaya's "backend not configured" class of
    error (exact text recorded from the real binary in slice 2) maps to "not supported on this backend";
    every other failure (auth, network, parse) passes himalaya's own stderr through unchanged and is
    never relabeled.
12. **Verification on a real account.** List, search and header reads run on the real INBOX without
    `--seen`, and the check compares flags before and after to prove nothing changed. Anything that can
    change state runs only on a message the check itself created in the throwaway folder
    `flow-em-test` (created and deleted with `em`): `em read` (it passes `--seen`, which marks mail as
    read), flag, move, delete, reply, send and **purge**. The purge check also confirms the trash-folder
    discovery rule and that the message is really gone afterward, using a Trash-like folder
    for the test. The e2e suite is gated on that folder and may write only inside it.

## Test strategy

- **PATH stub only.** One `himalaya` script on `PATH` replaces the `himalaya()` echo functions, because a
  shell function shadows a PATH stub and the fzf preview heredoc runs in a child shell where only a PATH
  stub applies. The stub is POSIX `sh` (CI is Linux) and avoids `script -q` and `timeout` differences.
- **Per-version trees.** `tests/fixtures/himalaya/v2.2.1.tree` and `v3.0.0.tree` list each subcommand's
  accepted flags, required positionals, value enums (such as flag names) and stdin behavior, taken from
  `--help`. The stub rejects any subcommand, flag, arity or enum value outside the tree for the version
  under test, and logs the call.
- **Semantics.** Per-call tests assert the argument vector, including `move --from --to`, `flag add
  --flag <lowercase>`, `--seen` on `em read` and not on the preview, and `--body-file` for reply.
- **Inventory check.** The check runs the wrapper paths under the stub and diffs the logged calls
  against the tree. It does not grep the source, which would hit echo hints, comments and escaped
  heredoc variables.
- **Registration.** The converted `test-em-v2-*` suites currently run only in `tests/run-extended.sh`
  (the soak job), not in `run-all.sh`. They are registered in `run-all.sh`, and the stub suite must
  pass there on Linux.
- **Quality gate.** New suites follow the standalone `run_check` harness and pass
  `tests/dogfood-test-quality.zsh` (no inline frameworks).
- **Version parsing.** Tests use the real three-line v2 and v3 `--version` text.
- **Fixture regeneration.** A manual script in `scripts/` rebuilds the trees from `--help`. It is never
  run in CI.
- **Real binary, opt-in.** `FLOW_TEST_REAL_HIMALAYA=1` plus a sandbox account name enables read-only
  smoke runs.
- **Safety.**
  - `tests/e2e-em-dispatcher.zsh` (registered in `run-all.sh`) runs live and its flag/unflag round-trip
    would change the first message of the real mailbox once the wrapper works on v3. The e2e suite is
    gated on `FLOW_TEST_REAL_HIMALAYA` and a sandbox account, and skips with exit 77 otherwise.
  - Destructive and send calls (`imap delete`, expunge, `message delete`, `message send`, himalaya's
    `--send`) are stub-only, except inside `flow-em-test` under the gating above. The guard is a wrapper
    named `himalaya` that is the only copy on `PATH` for test runs, and it aborts a destructive or send
    subcommand unless `FLOW_TEST_REAL_HIMALAYA` and the sandbox folder variable are both set. A test
    that resets `PATH` or runs `sh -c`/`zsh -f` children is covered by a dedicated test that proves the
    guard trips. (Distinct from the e2e script's own `--send` option.)

## Slices

1. **Version gate and folders.** Fix `_em_hml_version` and its tests (D), v1 rejection with the upgrade
   message, doctor threshold and `_em_doctor_version_check`, the PATH stub and trees, `em folders`
   (`mailbox list`), create/delete/expunge per Decision 2, exit-code audit (Decision 3), test
   registration and the e2e gating. Testable with the stub and no account.
2. **Read and flag path.** First, check on the real v3 install, read-only: the `--json` flag spelling,
   the `account list` shape, and how HTML-only mail renders under `message read --raw` and `--json`.
   Then: `envelope list/search` (per-version query builder), `message read` with `--seen`, flag
   lowercasing and the unread `jq`, `flag add/remove`, `message move/delete`, the snooze argument fix,
   `attachment`, the fzf preview, export consumers (Decision 6), purge (Decision 7). Needs an account
   to verify, and its PR body records the manual run.
3. **Write path.** `message compose/reply/forward/send`, the editor flow and discard contract
   (Decision 9), `template *` removal, reply-all on v2 (Decision 10). Needs an account and a
   throwaway recipient.
4. **Disabled features, docs and the rest.** Watch and `flag list` (Decision 5), the documentation and
   help text in section E, `completions/_em`, `man/man1/em.1`, and the `tests/cli/*` call sites.

Each slice is its own PR. Slice 1 ships alone. On v2 and v3 it passes the version gate and fixes the folder commands. Read and
write still fail, and slice 1 lists the gated paths whose failure mode changes once the parser works,
for example attachment listing (`lib/em-himalaya.zsh:602`, gated on version 1.2.0), which now takes the
v1 `--output json` branch and fails with a different error than today. Each such path is either converted in slice 1
or made to print the "not available" message. The gate runs on commands that never call himalaya
(`em dash`, `em doctor`) only where the command needs himalaya. On v1 users get a clear upgrade message.

## Boundaries

- **Always:** run the stub suite and `tests/run-all.sh` before a PR; add any new himalaya spelling to
  the trees; send himalaya's stderr to the user when a call fails.
- **Ask first:** changing the supported himalaya range; enabling a disabled feature with a new
  design; any write against the real account outside `flow-em-test`.
- **Never:** run a destructive, send or flag-changing call from a test against anything other than a
  message that test created inside `flow-em-test`; call `message read --seen` on real INBOX mail; hide a
  missing subcommand behind `2>/dev/null`; commit `.claude/settings.local.json`.

## Success criteria

- On v3.0.0 and v2.2.1 (stub): every call in table A passes the stub's subcommand, flag, arity and enum
  checks, and the logged call matches the argument vector in the tests.
- With v1-style `--version` output, `em` prints the upgrade message once and exits non-zero without
  making any other himalaya call.
- Disabled features exit 69 with the stated message on both versions, and no caller treats 69 as
  success.
- `tests/run-all.sh` passes in CI (no himalaya) and locally, including the registered stub suites.
- Slice 2 and 3 PR bodies record a manual run on a real v3 account in a sandbox mailbox: list folders,
  read a message, flag, move, reply to a throwaway message.

## Out of scope (deferred)

- Rebuilding watch (no himalaya command, needs polling design).
- Non-IMAP folder expunge.
- Moving `em` to himalaya's MCP or `repl` features (v3 only).
- Atlas debug noise (atlas #122) and shell-state test fixes (#541).

## Open questions

None blocking. Decided in the grill on 2026-12-20: folder management (Decision 2), `flag list`
(Decision 5), purge (Decision 7), `json-schema` permission and real-account verification (Decisions
11 and 12).
