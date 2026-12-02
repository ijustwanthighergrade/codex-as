# codex-as

[English](README.md) | 繁體中文

在同一台電腦上用多個帳號使用 OpenAI Codex CLI，用帳號名稱切換。

## 這是做什麼用的？

`codex` 指令一次只能登入**一個** ChatGPT 帳號。如果你有兩個帳號（例如一個工作用、一個個人用），每次切換都得登出再登入。

codex-as 讓每個帳號有各自的登入資料，但所有帳號共用同一份設定和對話紀錄。可以想成同一張辦公桌、每個人一把自己的鑰匙：鑰匙決定你是誰，桌上的東西大家共用。

```bash
codex-as add work     # 登入第二個帳號，取名 work
codex-as work         # 用 work 的身分開 codex
codex                 # 直接打 codex 還是用你原本的帳號，跟以前一樣
```

## 安裝

```bash
git clone https://github.com/ijustwanthighergrade/codex-as.git
./codex-as/install.sh
```

需要 `bash`、`python3`（3.9 以上），而且 `codex` 要在 `PATH` 裡（打 `codex` 找得到）。只支援 Linux 與 macOS：在 Windows（Git Bash／MSYS／Cygwin）上 `codex-as` 會直接結束，不碰任何檔案。Tab 補全（按 Tab 自動補指令和帳號名）需要 bash-completion。macOS 內建的舊版 bash 3.2 也能跑。

`install.sh` 會在 `~/.local/bin` 放一個指向 clone 下來那個資料夾的捷徑，所以 clone 下來的資料夾不要移走或刪掉。在 macOS 上 `install.sh` 也會裝 zsh 的補全：有 Homebrew 就裝到 Homebrew 的 `site-functions`；沒有的話裝到 `~/.local/share/zsh/site-functions`，要在 `~/.zshrc` 把它加進 `fpath`：

```bash
export PATH="$HOME/.local/bin:$PATH"     # ~/.local/bin 還不在 PATH 裡才需要
fpath=(~/.local/share/zsh/site-functions $fpath)
autoload -Uz compinit && compinit
```

## 快速開始

1. **看看現在有什麼。** 你原本 `codex` 登入的帳號會變成「**預設帳號**」，以你的電腦登入名顯示：

   ```bash
   codex-as list
   ```

2. **加一個帳號。** 取一個短名字（英文字母、數字、`.`、`_`、`-`）。接著會進入 codex 自己的登入流程，通常是在瀏覽器裡登入；沒有瀏覽器的機器（例如用 SSH 連進去的）加上 `--device-auth`：

   ```bash
   codex-as add work
   codex-as add work --device-auth
   ```

3. **用那個帳號開 codex。** 名字後面的東西會原封不動交給 codex：

   ```bash
   codex-as work
   codex-as work resume
   ```

4. **看每個帳號的用量用了多少：**

   ```bash
   codex-as usage
   ```

   每行依序是帳號名、方案，然後是每個額度區間用掉的百分比與重置時間，例如：

   ```text
   work                 plus    codex 5h 12% (reset 12/03 14:00) / weekly 3% (reset 12/08 09:00)
   ```

   `5h` 是 5 小時的額度、`weekly` 是每週的額度。

## 指令一覽

| 指令 | 做什麼 |
|---|---|
| `codex-as list`（或只打 `codex-as`） | 列出所有帳號與是否已登入。只讀檔案，不連網路。 |
| `codex-as usage [名字...]` | 顯示每個帳號 5 小時與每週額度的用量和重置時間。 |
| `codex-as add <名字> [登入選項]` | 建立帳號並登入。對已存在的帳號再跑一次＝重新登入。 |
| `codex-as <名字> [codex 選項]` | 用那個帳號開 codex，例如 `codex-as work resume`。 |
| `codex-as rename [-y] <舊名> <新名>` | 帳號改名（預設帳號不行）。 |
| `codex-as default` | 顯示哪個是預設帳號（直接打 `codex` 用的那個）。 |
| `codex-as logout <名字>` | 登出，但保留帳號。 |
| `codex-as rm [-y] <名字>` | 整個刪掉帳號。沒加 `-y` 會先問。 |

簡寫：`ls`＝`list`、`u`＝`usage`、`mv`＝`rename`、`remove`＝`rm`。按 Tab 可以補全子指令與帳號名。這一版**不支援**更換預設帳號（`codex-as default <名字>`）。

## 常見用法

- **同時用兩個帳號**：開兩個終端機，一個跑 `codex-as <甲>`，另一個跑 `codex-as <乙>`。
- **接著別的帳號開始的對話**：用對話 ID（每段對話的編號），例如 `codex-as work resume <ID>`。恢復對話的選單只列出目前帳號開始的對話（見「注意事項」）。
- **登入 MCP 伺服器**（MCP＝讓 codex 使用外部工具的介面，例如讀 issue 系統）：`codex-as work mcp login <伺服器>`。每個帳號要各自登入一次。
- **登入 codex 本身**：一律用 `codex-as add <名字>`；`codex-as <名字> login` 會被擋下，避免登入資料寫錯帳號。
- **先關掉 codex 視窗**再 `rename`、`logout` 或 `rm`；工具會提醒你。
- **移除 codex-as**：先用 `codex-as rm <名字>` 刪掉你加的帳號，再刪掉 `install.sh` 結束時列出的連結（`installed: ...` 那行：`~/.local/bin/codex-as` 和補全檔）以及 clone 下來的資料夾。不要手動刪 `~/.codex-accounts` 裡的東西：裡面預設帳號那一項是指向你真正 `~/.codex` 的捷徑。

## 運作方式

只是要用 codex-as 的話不用看這段；想知道背後發生什麼再看。

- 每個帳號一個資料夾 `~/.codex-accounts/<名字>/`，用環境變數 `CODEX_HOME`（告訴 codex 資料放哪的設定）指過去。只有明確列出的項目會共用（以 symlink，也就是捷徑，指回 `~/.codex`）：`config.toml`、`*.config.toml`、`.env`、`environments.toml`、`AGENTS.md`、`AGENTS.override.md`、`hooks.json`、`rules`、`agents`、`skills`、`themes`、`sessions`、`archived_sessions`、`history.jsonl`、`thread-writer-locks`。其他東西（`auth.json`、`.credentials.json`、`*.sqlite*`、`plugins`、`worktrees`、`session_index.jsonl`、附件、daemon 檔案）各帳號各自一份，所以 codex 以後新增的檔案預設也是各自獨立。
- codex-as 從不複製或搬動登入資料。每個帳號自己登入（`codex-as add <名字>`）。
- **預設帳號**＝`~/.codex-accounts/` 裡和 `~/.codex` 是同一個資料夾的那一項（用 `os.path.samefile` 判斷，不看名字）。一開始會建一個以 `$USER`（或 `CODEX_AS_DEFAULT`）命名的捷徑。它的行為和直接打 `codex` 一樣：不設 `CODEX_HOME`、不加額外的 `-c`。不能用這個工具改名、登出或刪除（預設帳號要登出請用 `codex logout`）。
- 每次呼叫 `codex` 都經過同一個函式準備環境：會移除 `CODEX_API_KEY`、`CODEX_ACCESS_TOKEN`、`CODEX_SQLITE_HOME`、`OPENAI_FEDERATION_RULE_ID`、`OPENAI_IDENTITY_TOKEN_FILE`、`OPENAI_IDENTITY_TOKEN_SOURCE`、`OPENAI_SPIFFE_AUDIENCE`、`OPENAI_SPIFFE_ID`（它們會蓋過帳號的 `auth.json`）；`OPENAI_API_KEY` 不動。非預設帳號會加上 `CODEX_HOME=<帳號資料夾>`、`-c cli_auth_credentials_store=file`、`-c mcp_oauth_credentials_store=file`。
- 啟動帳號時會加 `--no-daemon`（daemon＝codex 在背景常駐的程式；`queue`、`app-server`、`remote-control` 除外），所以不會連上在別的環境啟動的背景 daemon。非預設帳號因為帶了 `-c`，本來就不會用 daemon。
- `codex-as <名字> ...` 的參數裡有 `login`／`logout` 會被擋（`codex-as alice -c x=y login` 也一樣）：請用 `codex-as add`／`codex-as logout`。MCP 伺服器登入要寫成 `mcp login <伺服器>`。
- `rename`、`logout`、`rm` 和重新登入（對已存在的帳號 `add`）會先停掉該帳號的 daemon（`codex app-server daemon stop`），並請你關掉它的 codex 視窗。
- 每個帳號有一把鎖（`~/.codex-accounts/.lock-<名字>`，預設帳號固定是 `.lock-@default`），防止兩個操作同時改同一個帳號。`add`、`rename`、`logout`、`rm` 會拿鎖；啟動帳號只檢查；`usage` 對上鎖的帳號顯示 `locked`。殘留的鎖（拿鎖的程式已經不在）會提示，但不會自動刪掉。
- `usage` 對每個帳號啟動一個 `codex app-server`，呼叫 `account/rateLimits/read`（codex 自己 app-server 的方法，不是 codex-as 另外去打的網址）。每個帳號最多等 20 秒。
- 更多細節與流程圖：[docs/architecture.md](docs/architecture.md)。

## 注意事項

可能會讓你意外的地方，以及該怎麼做。

- **恢復別的帳號的對話**：對話檔是共用的，但恢復對話的選單（以及 `resume --last`）只列出目前帳號建立的對話（加上沒有帳號標記的舊對話）。要恢復別的帳號的對話請用 **ID**：`codex-as bob resume <ID>`，跨帳號可用。用**名稱**找對話跨帳號不可靠（codex 0.172.0 實測）：替對話取的名字只存在建立它的帳號自己的 `session_index.jsonl`，其他帳號永遠找不到；預設名稱（第一句話）只有在那段對話已經在目前帳號自己的資料庫裡時才找得到。
- **MCP 登入**各帳號各自存（`-c mcp_oauth_credentials_store=file` → `<帳號>/.credentials.json`），因為作業系統的 keyring（密碼保管箱，例如 macOS 的鑰匙圈）是所有 `CODEX_HOME` 共用的。每個帳號登入一次：`codex-as alice mcp login <伺服器>`。原本存在 keyring 的 MCP 登入，非預設帳號看不到。`logout` 會保留 `.credentials.json`；要清掉用 `codex-as <名字> mcp logout <伺服器>`。
- **預設帳號與 keyring**：預設帳號那行 `list` 只讀 `~/.codex/auth.json`（標 `(file only)`）；如果它的登入資料在 keyring，會顯示 `NOT logged in (or stored in keyring)` 或舊檔的內容。`add <預設帳號>` 用 `codex login status` 判斷「有沒有登入」，不看檔案。
- **關掉視窗**：`logout`、`rm`、`rename` 和重新登入停不掉已經開著的 codex 視窗；視窗記憶體裡的狀態可能在改完後還留著，而且在被改名或刪掉的帳號上開著的視窗，可能把舊路徑重新建出來（新對話就跑到共用紀錄以外）。請先關掉（工具會提醒；`-y` 也不會跳過提醒）。開著的視窗若被換成同一個 ChatGPT workspace 的另一個人重新登入，可能不聲不響地接受。
- **Worktree**：`codex --worktree` 會把 worktree（git 的額外工作目錄）建在帳號自己的 `worktrees/` 底下。那個資料夾不是空的時候，`rename` 和 `rm` 會拒絕（git 記的是絕對路徑，裡面也可能有還沒 commit 的工作）；`-y` 也不能跳過。
- **Hooks**：hook 的信任紀錄包含檔案路徑，所以每個帳號可能都要信任共用的 hook 一次。
- **匯入其他 AI 工具的設定**：非預設帳號裡，帳號層的 `AGENTS.md`、`hooks.json` 是指回 `~/.codex` 的捷徑，而 codex 遇到不是「一般的空檔案」的匯入目標就會跳過，所以在那裡既不會提示可以匯入、也不會真的匯入（codex 0.172.0 實測）。要匯入請直接打 `codex`（預設帳號）來做；所有帳號都會透過共用的檔案看到結果。其他匯入項目（設定、skills、MCP 伺服器⋯）遇到捷徑會怎樣沒有驗證過，所以也請在預設帳號匯入。
- **共用 `config.toml` 的影響**：`forced_chatgpt_workspace_id`／`forced_login_method` 會讓 codex 刪掉不符合的登入；自訂的 `model_provider` 不管選哪個帳號都用那個 provider 的金鑰；`sqlite_home` 會讓所有帳號共用一個資料庫；寫在 `~/.codex/.env` 的 `OPENAI_FEDERATION_RULE_ID` 這類變數由 codex 自己讀，codex-as 清不掉。在 Bedrock 設定下 `codex logout` 會改到共用的 `config.toml`。
- **直接打 `codex`**（不透過 codex-as）沒有這些保護：在環境變數不乾淨時啟動的 daemon 可能一直用錯的身分服務；有疑慮就跑 `codex app-server daemon stop`。如果你的 shell 設了 `CODEX_HOME`，直接打 `codex` 會用它；codex-as 會忽略它，並在它指向 `~/.codex-accounts` 以外時印出提示。
- **`usage`** 依賴 codex 實驗性的 app-server 介面，codex 改版可能會壞。*已登入*帳號的額度內容只對照過協定定義，沒有用真實資料驗證。「沒登入」是靠伺服器的錯誤訊息（`authentication required` 之類）判斷的。
- **Linux／macOS 的差異**交給 `python3` 處理（逾時、行程群組、真實路徑、檔案權限）；shell 部分只用 POSIX 工具。macOS 上的行為還沒驗證過。
- **使用條款**：codex-as 只是切換這台電腦上 codex 讀哪一份登入資料，不會檢查你的用法是否符合 OpenAI 的條款。OpenAI 的使用條款禁止把帳號給任何其他人使用，也禁止試圖規避用量限制（rate limit）。請自行確認，不要用多個帳號輪流來規避用量額度。使用條款：https://openai.com/policies/row-terms-of-use/
- `rm` 會列出隨帳號資料夾一起消失的附件與產生圖片的數量；`~/.codex` 裡共用的紀錄和設定一律不動。

## 授權

MIT，見 [LICENSE](LICENSE)。
