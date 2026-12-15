# OpenCode V1 -> V2 migration notes

OpenCode 2 is published on npm as **`@opencode/cli`** (the 1.x line stays on
`opencode-ai`). Both provide the `opencode` command and do not install side by
side; `80_opencode.sh` removes the V1 package before installing V2.

Official guide: <https://opencode.ai/docs/migrate-v1/>
Changelog: <https://github.com/anomalyco/opencode/blob/dev/CHANGELOG.md>

## What actually breaks

V2 reads the existing V1 configuration unchanged (it normalizes V1 fields in
memory, no source rewrite). Only three areas are intentional breaking changes:

1. **Plugins** use a new plugin API; V1 plugin implementations do not run on V2.
2. **Server API** has new contracts (integrations calling the V1 HTTP API must
   move to `@opencode/client`; `OPENCODE_SERVER_USERNAME` is gone, the username
   is always `opencode`, the password comes from `OPENCODE_PASSWORD`).
3. **Terminal client config** moves from `tui.json` to a single global
   `~/.config/opencode/cli.json` (auto-migrated on the first V2 TUI start;
   afterwards edits to `tui.json` are ignored).

## Steps for this sandbox (config lives on the host share `~/bin/ai/opencode/`)

1. Back up sessions while still on V1. There is no `export --all` flag, and
   `opencode session list` only shows the sessions of the current project. The
   session IDs are however global (exportable from any directory), so enumerate
   every ID in the storage database. The loop is idempotent (existing files are
   skipped), and the target `~/.config/opencode/sessions` lives on the
   host-backed share, so the exports survive a box recreation:

   ```bash
   dest=/home/vagrant/.config/opencode/sessions
   mkdir -p "$dest"
   python3 -c 'import sqlite3, sys; [print(i) for (i,) in sqlite3.connect(sys.argv[1], uri=True).execute("select id from session")]' \
     "file:/home/vagrant/.local/share/opencode/opencode.db?mode=ro" |
   while read -r id; do
     [ -s "$dest/$id.json" ] || opencode export "$id" > "$dest/$id.json"
   done
   ```

   The `file:` prefix is mandatory: with `uri=True`, SQLite otherwise takes the
   whole string literally and silently opens a fresh empty `opencode.db?mode=ro`
   file instead of the real database.

   (`where directory = '<project>'` scopes the query to one project; the
   `session` table also has `title` and `time_updated` to pick what matters.)

   Add `--sanitize` to strip sensitive transcript/file data. This is only needed
   for portable copies of important sessions: the data dir
   (`~/.local/share/opencode`, host share `~/Documents Stéphane/ai/opencode`) is
   reused by V2 and is already backed up on the host. Rollback is
   `npm uninstall -g @opencode/cli && npm install -g opencode-ai@1.19.6`
   (`opencode uninstall` keeps config and sessions).
2. Provision / reinstall as above (`@opencode/cli`, pinned in `80_opencode.sh`).
3. Port the plugins (the real work):
   - `plugins/rtk.ts`: the checked-in file is the V1-only API and silently never
     loads on V2. Upgrade rtk (>= 0.52.0) and regenerate it with
     `rtk init --global --opencode`; the template it writes is dual-shape
     (works on V1 >= 1.18.29 and V2).
   - `opencode-mem`: move to the V2-compatible major, pinned, e.g.
     `"plugins": ["opencode-mem@3.1.0"]`. Do not use `@latest`: OpenCode
     hot-reloads range wrappers across majors. The 3.x line does not run on V1,
     so switch the host copy at the same time as the box.
4. Start the V2 TUI once so `tui.json` is migrated to `cli.json`, then maintain
   `cli.json` from now on (also fix the old `ctrl+dowm` keybind typo there).
5. Verify: `opencode --version` (2.x), `opencode plugin list`,
   `opencode mcp list` (cq, chrome-devtools, paperless), the custom `qwencloud`
   provider models/auth, the `plan` / `build` / `non-interactive` agents, skills.

## Config items that need no change (V2 accepts the V1 shape)

- Flat `mcp.<name>` entries with `type` / `command` array / `environment`
  (the shape `cq install --target opencode` writes stays valid).
- `provider` (singular) with `npm` / `options` / `variants` objects.
- `permission` map, including `external_directory` — note V2 allows
  external directories by default, so keeping the current allow rules changes
  nothing; if you ever drop them, add
  `{ "action": "external_directory", "resource": "*", "effect": "ask" }` to the
  V2 `permissions` list to restore the V1 prompt behavior.
- `agent` map, `default_agent`, file-based `agents/`, `commands/`, `skills/`,
  `AGENTS.md` — same locations, still discovered.

## Optional: native V2 config shape

Conversion is not required and can be done incrementally (`~/.config/opencode/`
files may mix V1 and native V2 keys; a valid native V2 value wins). The main
renames: `plugin` -> `plugins`, `provider` -> `providers`, `command` ->
`commands`, `agent` -> `agents` (`prompt` -> `system`, `disable` -> `disabled`,
`variant` joined as `provider/model#variant`), `mcp` -> `mcp.servers`
(`enabled` -> `disabled`), single ordered `permissions` array (`bash` ->
`shell`, `task` -> `subagent`, `write`/`patch` -> `edit`),
`compaction.preserve_recent_tokens` -> `compaction.keep.tokens`,
`compaction.reserved` -> `compaction.buffer`. V2 does not run LSP servers;
`autoupdate` -> `update`, `small_model` -> `agents.title.model`.
The recommended path is to ask OpenCode itself:

```text
Migrate my OpenCode configuration, including file-based definitions,
from the V1 format to the native V2 format. Preserve its behavior and
all unrelated settings.
```

Do this only after V2 runs correctly, and never point a V1 install at a
converted file (V1 does not read the native V2-only shapes).
