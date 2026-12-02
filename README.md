# codex-as

English | [繁體中文](README.zh-TW.md)

Use OpenAI Codex CLI with more than one account on the same computer, and switch between them
by name.

## What is this for?

The `codex` command signs in to **one** ChatGPT account at a time. If you have two accounts (say,
one for work and one personal), switching means logging out and logging in again every time.

codex-as gives every account its own sign-in, while all accounts keep sharing the same settings
and conversation history. Think of it as one desk with a separate key for each person: the key
decides who you are, the desk stays the same.

```bash
codex-as add work     # sign in a second account and call it "work"
codex-as work         # start codex as "work"
codex                 # plain codex still uses your original account, as before
```

## Install

```bash
git clone https://github.com/ijustwanthighergrade/codex-as.git
./codex-as/install.sh
```

Requires `bash`, `python3` (3.9 or newer) and `codex` on `PATH`. Linux and macOS only:
on Windows (Git Bash / MSYS / Cygwin) `codex-as` exits immediately without touching anything.
Tab completion needs bash-completion. The script runs on macOS's stock bash 3.2.

`install.sh` puts a link to the cloned folder in `~/.local/bin`, so keep the cloned folder where
it is. On macOS, `install.sh` also installs a zsh completion: if Homebrew is present it lands in
its `site-functions`; otherwise it goes to `~/.local/share/zsh/site-functions` and that
directory has to be put on `fpath` in `~/.zshrc`:

```bash
export PATH="$HOME/.local/bin:$PATH"     # if ~/.local/bin is not on PATH yet
fpath=(~/.local/share/zsh/site-functions $fpath)
autoload -Uz compinit && compinit
```

## Quick start

1. **Check what you already have.** Your existing `codex` login becomes the *default account*,
   listed under your login name:

   ```bash
   codex-as list
   ```

2. **Add another account.** Pick a short name (letters, digits, `.`, `_`, `-`). codex's own
   sign-in then starts, normally in your web browser; on a machine without a browser (for
   example over SSH) add `--device-auth`:

   ```bash
   codex-as add work
   codex-as add work --device-auth
   ```

3. **Start codex as that account.** Everything after the name is passed to codex unchanged:

   ```bash
   codex-as work
   codex-as work resume
   ```

4. **See how much of each account's limit is used:**

   ```bash
   codex-as usage
   ```

   Each line shows the account name, its plan, then the used percentage and reset time of
   each limit window, for example:

   ```text
   work                 plus    codex 5h 12% (reset 12/03 14:00) / weekly 3% (reset 12/08 09:00)
   ```

## Commands

| Command | What it does |
|---|---|
| `codex-as list` (or just `codex-as`) | Show every account and whether it is signed in. Reads files only, no network. |
| `codex-as usage [name...]` | Show the 5-hour and weekly limit usage and reset time of each account. |
| `codex-as add <name> [login options]` | Create an account and sign in. Run it again to sign in again. |
| `codex-as <name> [codex options]` | Start codex as that account, e.g. `codex-as work resume`. |
| `codex-as rename [-y] <old> <new>` | Rename an account (not the default one). |
| `codex-as default` | Show which account is the default (the one plain `codex` uses). |
| `codex-as logout <name>` | Sign the account out but keep it. |
| `codex-as rm [-y] <name>` | Remove the account completely. Asks first unless `-y` is given. |

Short forms: `ls` = `list`, `u` = `usage`, `mv` = `rename`, `remove` = `rm`. Tab completion
covers subcommands and account names. Changing which account plain `codex` uses
(`codex-as default <name>`) is **not** supported in this version.

## Everyday tasks

- **Use two accounts at the same time**: open two terminals and run `codex-as <one>` in the first
  and `codex-as <other>` in the second.
- **Continue a conversation that another account started**: use its conversation ID, for example
  `codex-as work resume <ID>`. The resume menu only lists conversations started by the current
  account (see Caveats).
- **Log in to an MCP server** (a tool server that codex can use, such as an issue tracker) for
  one account: `codex-as work mcp login <server>`. Each account logs in separately.
- **Sign in to `codex` itself**: always through `codex-as add <name>`; `codex-as <name> login` is
  refused so that a login never lands in the wrong account.
- **Close codex windows first** before `rename`, `logout` or `rm`; the tool reminds you.
- **Uninstall**: remove your extra accounts with `codex-as rm <name>`, then delete the links
  that `install.sh` listed when it finished (`installed: ...`: `~/.local/bin/codex-as` and the
  completion files) and the cloned folder. Do not delete things inside `~/.codex-accounts`
  by hand: the default account's entry there points to your real `~/.codex`.

## How it works

You do not need this section to use codex-as; it is for when you want to know what happens.

- One folder per account under `~/.codex-accounts/<name>/`, selected by setting `CODEX_HOME`
  to it. Only an explicit allow-list is shared (symlinks into `~/.codex`): `config.toml`,
  `*.config.toml`, `.env`, `environments.toml`, `AGENTS.md`, `AGENTS.override.md`, `hooks.json`,
  `rules`, `agents`, `skills`, `themes`, `sessions`, `archived_sessions`, `history.jsonl`,
  `thread-writer-locks`. Everything else (`auth.json`, `.credentials.json`, `*.sqlite*`,
  `plugins`, `worktrees`, `session_index.jsonl`, attachments, daemon files) stays per account,
  so a file codex adds in the future is private by default.
- codex-as never copies or moves credentials. Each account logs in on its own
  (`codex-as add <name>`).
- The **default account** is whatever entry in `~/.codex-accounts/` is the same folder as
  `~/.codex` (checked with `os.path.samefile`, never by name). Initially a symlink named after
  `$USER` (or `CODEX_AS_DEFAULT`) is created. It runs plain `codex` semantics: no `CODEX_HOME`,
  no extra `-c`. It cannot be renamed, logged out or removed through this tool
  (use `codex logout` for the default).
- Every call to `codex` goes through one function that builds the environment:
  `CODEX_API_KEY`, `CODEX_ACCESS_TOKEN`, `CODEX_SQLITE_HOME`, `OPENAI_FEDERATION_RULE_ID`,
  `OPENAI_IDENTITY_TOKEN_FILE`, `OPENAI_IDENTITY_TOKEN_SOURCE`, `OPENAI_SPIFFE_AUDIENCE` and
  `OPENAI_SPIFFE_ID` are removed (they would take precedence over the account's `auth.json`);
  `OPENAI_API_KEY` is left alone. Non-default accounts get `CODEX_HOME=<account folder>`,
  `-c cli_auth_credentials_store=file` and `-c mcp_oauth_credentials_store=file`.
- Starting an account adds `--no-daemon` (except for `queue`, `app-server`, `remote-control`),
  so a background codex daemon that was started in some other environment is never reused.
  Non-default accounts do not use the daemon anyway because of the `-c` flags.
- `login` / `logout` are refused in `codex-as <name> ...` arguments (`codex-as alice -c x=y login`
  too): use `codex-as add` / `codex-as logout`. MCP server login must be written `mcp login <server>`.
- `rename`, `logout`, `rm` and re-login (`add` on an existing account) stop that account's daemon
  first (`codex app-server daemon stop`) and ask you to close its codex windows.
- Every account has a lock (`~/.codex-accounts/.lock-<name>`, the default account always
  `.lock-@default`). `add`, `rename`, `logout`, `rm` take it; starting an account only checks it;
  `usage` prints `locked` for a locked account. A stale lock (its process is gone) is reported but
  never removed automatically.
- `usage` starts one `codex app-server` per account and calls `account/rateLimits/read`
  (codex's own app-server method, not a separate web endpoint that codex-as calls itself). Each account has 20 seconds.
- More detail and the flow charts: [docs/architecture.md](docs/architecture.md).

## Caveats

Things that may surprise you, and what to do about them.

- **Resuming other accounts' conversations**: conversation files are shared, but the resume
  picker (and `resume --last`) only lists conversations created by the current account (plus
  old ones without an account mark). Resume another account's conversation by its **ID**:
  `codex-as bob resume <ID>`; this works across accounts. Looking a conversation up by *name*
  is not reliable across accounts (measured with codex 0.172.0): a name given to a
  conversation is stored only in the creating account's own `session_index.jsonl`, so other
  accounts never find it, and the default name (the first message) is found only if the
  conversation is already in the current account's own database.
- **MCP logins** are stored per account (`-c mcp_oauth_credentials_store=file` →
  `<account>/.credentials.json`) because the OS keyring is shared by all `CODEX_HOME`s. Log in
  once per account: `codex-as alice mcp login <server>`. MCP logins that already live in the
  keyring are not visible to non-default accounts. `logout` keeps `.credentials.json`; clear it with
  `codex-as <name> mcp logout <server>`.
- **Default account and keyring**: for the default account `list` only reads
  `~/.codex/auth.json` (marked `(file only)`); if its credentials live in the keyring it shows
  `NOT logged in (or stored in keyring)` or a stale file. `add <default>` decides "logged in?"
  with `codex login status`, not with the file.
- **Closing windows**: `logout`, `rm`, `rename` and re-login cannot stop codex windows that are
  already open; their in-memory state may outlive the change, and a window opened on an account
  that is then renamed/removed may recreate the old path (so new conversations land outside the
  shared history). Close them first (the tool reminds you; `-y` does not skip the reminder).
  Re-logging in as a different person of the same ChatGPT workspace may be accepted silently by
  windows that stay open.
- **Worktrees**: `codex --worktree` creates worktrees under the account's own `worktrees/`.
  `rename` and `rm` refuse while that folder is non-empty (git records absolute paths and
  uncommitted work may live there); `-y` does not override this.
- **Hooks**: the trust record for a hook includes the file path, so each account may have to
  trust shared hooks once.
- **Importing another agent's setup**: in a non-default account the account-level
  `AGENTS.md` and `hooks.json` are links to the files in `~/.codex`, and codex skips any
  import target that is not a plain, empty file, so it neither offers nor performs those
  imports there (measured with codex 0.172.0). Run the import from plain `codex` (the default
  account); every account then sees the result through the shared files. Other import items
  (config, skills, MCP servers, ...) were not checked against links, so import them from the
  default account too.
- **Shared `config.toml` effects**: `forced_chatgpt_workspace_id` / `forced_login_method` make
  codex delete logins that do not match; a custom `model_provider` uses that provider's key
  whatever account is chosen; `sqlite_home` makes all accounts share one database;
  `OPENAI_FEDERATION_RULE_ID`-style variables set in `~/.codex/.env` are read by codex itself and
  cannot be cleaned by codex-as. `codex logout` on a Bedrock setup edits the shared `config.toml`.
- **Plain `codex`** (not through codex-as) is not protected: a daemon started in a dirty
  environment can keep serving the wrong identity; run `codex app-server daemon stop` if in doubt.
  If `CODEX_HOME` is set in your shell, plain `codex` uses it; codex-as ignores it and prints a note
  when it points outside `~/.codex-accounts`.
- **`usage`** relies on the experimental app-server interface and may break when codex changes.
  Rate-limit contents of a *logged-in* account were only checked against the protocol schema,
  not against real data. The "not logged in" answer is recognised by the server's error text
  (`authentication required` and similar).
- **Linux / macOS differences** are handled in `python3` (timeouts, process groups, real paths,
  file modes); shell code uses only POSIX tools. Behaviour on macOS has not been verified.
- **Terms of use**: codex-as only switches which login data codex reads on this machine. It does not check whether your usage complies with OpenAI's terms. OpenAI's Terms of Use forbid making your account available to anyone else and forbid attempts to circumvent rate limits. Please check them yourself, and do not rotate between several accounts to get around your usage quota. Terms of Use: https://openai.com/policies/row-terms-of-use/
- `rm` lists the number of attachments and generated images that disappear with the account
  folder; shared history and config in `~/.codex` are never touched.

## License

MIT, see [LICENSE](LICENSE).
