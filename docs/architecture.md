# codex-as 架構與流程

> 本文說明 codex-as 的原理與流程；程式行為以 `codex-as` 為準（見文末「實作說明」）。
> 標記：［實測］＝跑過；［原始碼］＝讀過沒跑；［設計］＝我們自己決定的；［未查證］＝還不知道。
> codex 路徑省略 `codex-rs/` 前綴，版本對照 codex 0.172.0（`rust-v0.172.0`）。
> 程式裡的訊息是英文；本文用中文說明。

## 1.1 為什麼需要它

Codex 是在終端機打 `codex` 使用的 AI 程式助理，一次只認一個登入帳號。你有兩個帳號時，換帳號就要登出再登入；想同時開兩個視窗用不同帳號則做不到。

codex-as 讓你打 `codex-as alice` 就用 alice 的身分開 codex，打 `codex-as bob` 就用 bob 的。

## 1.2 原理：換抽屜

先認識這些詞：

| 詞 | 意思 | 比喻 |
|---|---|---|
| 環境變數 | 啟動程式時交給它的小紙條，例如 `CODEX_HOME=/某資料夾` | 進門時遞給櫃台的紙條 |
| `CODEX_HOME` | codex 看的紙條：「我的資料放在這個資料夾」。沒有紙條就用 `~/.codex` | 指定用哪個抽屜 |
| token／`auth.json` | 登入成功後拿到的憑證，codex 存在 `auth.json` | 門禁卡。誰拿到誰就能冒用你 |
| symlink（符號連結） | 看起來是檔案，其實指到別處；刪掉它不會刪到本體 | 桌面捷徑 |
| daemon（背景伺服器） | codex 在背後常駐的程式，會把登入記在記憶體。互動畫面**預設會自動啟動它**（`features/src/lib.rs:1174-1176`） | 一直坐在櫃台、已經認得你的人 |
| keyring | 作業系統的密碼保險箱，codex 可以把憑證改存在這裡 | 櫃台的保險箱 |
| worktree | 同一個 git repo 的另一份工作資料夾 | 同一份文件的另一張書桌，桌上可能有沒存檔的東西 |
| workspace | ChatGPT 的團隊空間；codex 用它的編號當帳號編號（`account_id`） | 同一家公司的門牌號碼 |
| realpath（實際路徑） | 把捷徑一路追到底之後真正的位置 | 轉接電話最後接起來的那支 |
| `-c key=value` | 啟動 codex 時臨時改一個設定，不寫進設定檔 | 進門時口頭交代「今天這樣做」 |
| commit | git 的一次存檔紀錄。「沒 commit 的程式」＝改了但還沒存進 git，刪掉就找不回 | 文件按下「存版本」 |
| `hooks.json`、`rules`、`agents`、`skills`、`themes` | 你對 codex 的個人化：事件觸發的指令、允許執行的指令規則、自訂助手角色、技能包、配色 | 你在辦公桌上的習慣設定 |
| app-server | codex 內建、給其他程式呼叫的服務窗口。`initialize` 是打招呼，`initialized` 是告知「我準備好了」 | 櫃台窗口：先報到，再辦事 |
| process group（行程群組） | 一個程式和它開出來的子程式算同一組，可以一次全部結束 | 一家人一起叫回家 |
| junction | Windows 的「資料夾捷徑」，不需要管理員權限。這台建不了真的 symlink，實驗只能用它代替 | Windows 版的資料夾捷徑 |

整個工具只做一件事：**每個帳號一個抽屜，抽屜裡放自己的門禁卡，其他東西放捷徑指回共用的 `~/.codex`，然後用 `CODEX_HOME` 告訴 codex 開哪個抽屜。**

codex-as 自己不碰 AI 對話，也不代替 codex 連線。準備好抽屜後，它用 `exec`（把自己換成另一支程式）變成 codex；同一個視窗接著就是 codex，codex-as 這支程式不再存在。

三個重點：

| 項目 | codex-as 的做法 |
|---|---|
| 怎麼換帳號 | 只換 `CODEX_HOME` 一個環境變數，不必換掉整個 `HOME` |
| 查額度 | 用 codex 自帶的 `account/rateLimits/read`，不呼叫非官方網址 |
| 同步 MCP 設定 | 不需要：MCP 設定就在共用的 `config.toml` |

［實測］空的 `CODEX_HOME` 顯示 `Not logged in`，不影響原本登入；指到不存在的路徑會報錯。

## 1.2.1 抽屜裡有什麼

原則［設計］：**只有下表列出的才共用，其他一律各自獨立。** codex 以後多出新檔案時，預設是安全的那一邊。

| 共用（捷徑） | 為什麼 |
|---|---|
| `config.toml`、`*.config.toml`、`.env`、`environments.toml`、`AGENTS.md`、`AGENTS.override.md`、`hooks.json`、`rules`、`agents`、`skills`、`themes` | 你的設定，每個帳號要一樣。codex 改 `config.toml` 時先追到本體（`utils/path-utils/src/lib.rs:81`）再換檔（`156-171`），捷徑不會斷［原始碼］ |
| `sessions`、`archived_sessions`、`history.jsonl` | 對話與輸入紀錄 |
| `thread-writer-locks` | 同一段對話的「使用中」鎖。鎖放在各自抽屜（`rollout/src/writer_lock.rs:40`），不共用就擋不住兩個帳號同時寫同一段對話［原始碼］ |

| 各自獨立的例子 | 為什麼 |
|---|---|
| `auth.json`、`.credentials.json`、`secrets` | 門禁卡（第二個是 MCP 的登入，MCP＝讓 AI 使用外部工具的介面，例如登入 GitHub）。MCP 登入預設放 keyring，而 keyring 是所有帳號共用的，所以一般帳號要強制寫成檔案才真的各自獨立（1.2.5） |
| `*.sqlite*` | 資料庫，像索引卡櫃。卡片上寫的是完整路徑（例如 `/home/me/.codex-accounts/alice/...`），換了抽屜路徑就對不上，所以不能共用 |
| `plugins` | codex 會刪掉「不在目前帳號清單」的遠端外掛快取（`core-plugins/src/remote/remote_installed_plugin_sync.rs:341`、`448-463`），共用會互刪［原始碼］ |
| `session_index.jsonl` | 刪對話時用換檔寫入（`rollout/src/session_index.rs:112`），會把捷徑換成真檔［原始碼］ |
| `worktrees` | `codex --worktree` 建的工作資料夾（`worktree/src/settings.rs:44`），可能有沒 commit 的程式［原始碼］ |
| `attachments`、`generated_images`、`visualizations` | 貼上的附件與產生的圖（`tui/src/attachment_files.rs:9`、`ext/image-generation/src/artifact.rs:5`［原始碼］；`visualizations` 只看到名稱，沒附行號）。刪帳號會一起消失，所以 `rm` 會先列出來 |
| `app-server-control` 等 daemon 檔 | 依 `CODEX_HOME` 分開（`app-server-transport/src/transport/mod.rs:68-74`）［原始碼］ |

## 1.2.2 預設帳號

`~/.codex-accounts/me` 是一個指回 `~/.codex` 的捷徑，代表「直接打 `codex`」的那個身分（名稱預設是你的登入名 `$USER`，本文用 `me` 舉例）。

**怎麼認出預設帳號：看結構，不看名字**［設計］。`~/.codex-accounts` 底下的某個項目，只要它跟 `~/.codex` 是磁碟上的同一個資料夾，它就是預設帳號，不管叫什麼。比對的是「是不是同一個實體」（`os.path.samefile`），不是路徑字串，這樣連 bind mount（把同一個資料夾掛到另一個路徑）也認得出來。名字（`$USER` 或 `CODEX_AS_DEFAULT`）只用在「一個預設捷徑都沒有時，補建要取什麼名」。

為什麼不能看名字：假設看名字，`rename me carol` 之後，下次執行會再補一個 `me` 捷徑；`carol` 雖然指回 `~/.codex`，卻被當成一般帳號，codex-as 就會在 `~/.codex` **裡面**補共用捷徑，把真的 `config.toml`、`sessions` 改名藏起來，換成指向自己的捷徑。設計時用假檔重現過這個結果（Windows junction，不是真 symlink）。所以另加兩道防線：一般帳號的資料夾必須是真資料夾、而且不能跟 `~/.codex` 是同一個資料夾；`rename` 不接受預設帳號。

例外：你自己的環境本來就設了 `CODEX_HOME` 時，直接打 `codex` 會用你設的那個；在 `codex-as alice` 裡面開的 shell 打 `codex`，也會是 alice［推論：子程式會繼承環境變數］。codex-as 偵測到前一種會提醒。

## 1.2.3 為什麼每個帳號要獨立登入，不能複製 auth.json

token 會過期，codex 會自動換新並存回 `auth.json`。換之前先確認檔案裡還是同一個 `account_id`（`login/src/auth/manager.rs:2981-3003`、`3507-3520`）［原始碼］。如果同一張卡有兩份副本，一份換新後另一份可能失效［未查證，取決於 OpenAI 伺服器］。所以每個帳號只留一份，codex-as 也**從不複製或搬移憑證**［設計］。

## 1.2.4 daemon：一般帳號本來就不用，預設帳號靠 `--no-daemon`

daemon 記得的是「第一次啟動它的那個環境」的身分。如果有人在設了別的 token 的視窗開過 `codex`，daemon 就帶著那個身分；之後 `codex-as me` 連上去，畫面是 me，實際是別人（`app-server-daemon/src/backend/pid_start.rs:109-111` 啟動時只移除一個變數）［推論，沒跑完整流程］。

codex 在下面兩種情況會改成「自己帶一份伺服器」（內嵌），既不連既有的 daemon，也不自動啟動新的［原始碼］：

| 情況 | 誰會遇到 | 依據 |
|---|---|---|
| 帶了 `features.*` 以外的 `-c` | **一般帳號**：codex-as 固定帶 `-c cli_auth_credentials_store=file`（1.2.5） | `tui/src/daemon_startup.rs:95-115` 回傳排除理由；`tui/src/startup_orchestration.rs:223` 有排除理由就不連；`577-578` 有排除理由就不自動啟動 |
| 帶了 `--no-daemon` | **預設帳號**：它不帶 `-c`，只能靠這個 | `tui/src/daemon_startup.rs:69-70` |

所以**一般帳號本來就不會用到 daemon**；`--no-daemon` 實際上只對預設帳號有作用（為了身分正確，預設帳號從 codex-as 開時一律帶）。codex-as 對一般帳號仍加 `--no-daemon`：多一道保險，成本是零。

代價：從 codex-as 開的預設帳號視窗，不和「直接打 `codex`」的視窗共用背景伺服器。`codex queue` 拒絕 `--no-daemon`（`tui/src/session_queue_commands.rs:39-42`），所以 `queue`、`app-server`、`remote-control` 三個子指令不加。一般帳號跑 `queue` 時因為 `-c` 走內嵌伺服器，只有該帳號正好有 daemon 在跑時才會被 codex 拒絕（`54-55`）。

## 1.2.5 為什麼一般帳號強制用檔案存憑證（含 MCP 登入）

共用的 `config.toml` 若把憑證設成放 keyring，抽屜裡的 `auth.json` 可能只是舊檔。所以一般帳號固定帶 `-c cli_auth_credentials_store=file`。［實測］設定檔寫 `keyring` 時 `login status` 顯示 `Not logged in`，加上這個參數就讀到 `auth.json`。預設帳號不加，要跟直接打 `codex` 一致。

副作用：預設帳號的憑證若在 keyring，`~/.codex/auth.json` 又剛好留著舊檔，`list` 只讀檔案，會顯示舊檔的 email（`auto` 模式先讀 keyring：`login/src/auth/storage.rs:599`）［原始碼］。所以 `list` 的預設帳號那行固定加註 `(file only)`。

MCP 登入（`codex mcp login github` 這類）是另一套憑證，設定也是另一個：`mcp_oauth_credentials_store`，預設 `auto`＝能用 keyring 就用（`config/src/types.rs:155-160`）［原始碼］。keyring 裡的鍵只用伺服器網址算，不含 `CODEX_HOME`（`rmcp-client/src/oauth.rs:1209`），codex 自己的註解也寫「The OS keyring is shared across homes」（`1212`，那段是企業版才另外加 home）［原始碼］。所以在有 keyring 的機器（macOS 鑰匙圈、有 Secret Service 的 Linux 桌面），alice 透過 MCP 用 GitHub 時，用的可能是預設帳號（例如 me）登入的 GitHub 身分。沒有 keyring 的 Linux 主機會退回檔案，本來就各自一份［推論，沒在有 keyring 的機器跑過］。

做法：一般帳號再固定帶 `-c mcp_oauth_credentials_store=file`，MCP 登入寫進各自抽屜的 `.credentials.json`（`config/src/types.rs:161`）。［實測］codex 0.172.0 接受這個參數，`mcp list` 回 0；給不合法的值會被拒絕（`unknown variant`、回 1）。代價：每個帳號要各自 `mcp login` 一次；以前存在 keyring 的 MCP 登入，一般帳號看不到。預設帳號不加，跟直接打 `codex` 一致。

## 1.3 流程圖

## 圖 1 打 `codex-as alice` 之後發生什麼

```mermaid
flowchart TD
  A["你輸入 codex-as alice"] --> W{"是 Windows<br/>或沒裝 codex 嗎"}
  W -- 是 --> X0["報錯結束，什麼都不建"]
  W -- 否 --> B{"是子指令嗎<br/>list、add、usage 等"}
  B -- 是 --> C["走該指令的流程"]
  B -- 否 --> V{"名稱合法嗎"}
  V -- 否 --> X5["報錯：名稱不合法"]
  V -- 是 --> D{"帳號存在嗎"}
  D -- 否 --> X1["報錯：先執行 add"]
  D -- 是 --> Q{"這個帳號正在被<br/>rm、rename 等操作嗎"}
  Q -- 是 --> X4["報錯：等它做完"]
  Q -- 否 --> L{"參數裡有 login 或 logout 嗎<br/>login status、mcp login／logout 除外"}
  L -- 是 --> X2["擋下，提示用 codex-as add<br/>或 codex-as logout"]
  L -- 否 --> F["清掉會搶走身分的環境變數"]
  F --> G{"是預設帳號嗎<br/>跟 ~/.codex 是同一個資料夾"}
  G -- 是 --> H["拿掉 CODEX_HOME"]
  G -- 否 --> T{"是真資料夾嗎"}
  T -- 否 --> X3["報錯，什麼都不動"]
  T -- 是 --> I["補齊共用捷徑<br/>設 CODEX_HOME<br/>強制檔案憑證"]
  H --> N["加 --no-daemon"]
  I --> N
  N --> K["exec：變成 codex"]
  K --> E["codex 讀這個抽屜的門禁卡"]
```

為什麼要清環境變數：例如 `CODEX_ACCESS_TOKEN` 會比 `auth.json` 先被採用（`login/src/auth/manager.rs:1662-1663`）。不清的話，畫面寫 alice，實際用的是別人。`login status` 只是查詢，不擋。

## 圖 2 新增帳號或重新登入 `codex-as add alice`

```mermaid
flowchart TD
  A["codex-as add alice"] --> B{"名稱合法嗎"}
  B -- 否 --> X1["報錯，不留任何東西"]
  B -- 是 --> LK{"拿得到這個帳號的鎖嗎"}
  LK -- 否 --> X4["報錯：另一個 codex-as 正在操作它"]
  LK -- 是 --> C{"帳號已存在嗎<br/>含預設帳號"}
  C -- 否 --> D["建立抽屜，只有自己能讀<br/>建立共用捷徑"]
  C -- 是 --> T2{"是預設帳號<br/>或真資料夾嗎"}
  T2 -- 否 --> X6["報錯，什麼都不動"]
  T2 -- 是 --> P["一般帳號先補捷徑"]
  P --> M{"codex login status<br/>的結束碼"}
  M -- "0：有登入" --> Y{"說明：舊登入會先被登出<br/>取消也回不來。輸入 y 嗎"}
  M -- "1 且訊息是 Not logged in" --> S
  M -- 其他 --> X5["報錯結束，什麼都不動"]
  Y -- 否 --> X2["取消，舊登入和 daemon 都不受影響"]
  Y -- 是 --> S["停掉該帳號的 daemon"]
  S -- 停不掉 --> X3["報錯結束"]
  S -- 已停 --> F
  D --> F["在該帳號環境執行 codex login"]
  F --> G{"登入回 0 嗎"}
  G -- 是 --> GA{"有 auth.json 嗎"}
  GA -- 有 --> H["顯示登入狀態"]
  GA -- "沒有，是預設帳號" --> H2["提示憑證可能在 keyring<br/>算成功"]
  GA -- "沒有，是一般帳號" --> I
  G -- 否，或被中斷 --> I{"抽屜是這次新建的嗎"}
  I -- 是 --> J["移除抽屜，回報失敗"]
  I -- 否 --> K["保留抽屜，回報失敗<br/>並說明舊登入已失效"]
```

`codex login` 一開始就先登出舊帳號（`cli/src/login.rs:154`、`400` 呼叫 `clear_existing_auth_before_login`，它在 `135` 執行 `logout_with_revoke`），然後才開登入畫面（`170`）［原始碼］。Ctrl-C 中斷跟登入失敗走同一條路；codex-as 被中斷時要連同 `codex login` 子程式一起結束，免得使用者之後在瀏覽器完成登入，codex 又把已刪的抽屜重建出來（`login/src/auth/storage.rs:279` 存憑證前會建資料夾）［原始碼＋推論］。

「目前有登入嗎」用 `codex login status` 判斷，不看 `auth.json` 在不在，因為預設帳號的憑證可能在 keyring。沒登入時它印 `Not logged in` 並回 1（`cli/src/login.rs:573-575`），有登入的各種型態都回 0（例如 `549-551`）［原始碼］；讀取出錯也回 1，但訊息不同（`577-579`），這時一律停下。先問 y、再停 daemon：按 n 時什麼都不能動。

## 圖 3 查額度 `codex-as usage`

```mermaid
sequenceDiagram
  participant U as 你
  participant A as codex-as
  participant S as codex app-server（alice 的環境）
  participant O as OpenAI
  U->>A: codex-as usage
  A->>S: 啟動（每個帳號各一個）
  A->>S: initialize
  S-->>A: 回應
  A->>S: initialized（通知）
  A->>S: account/rateLimits/read
  S->>O: 用 alice 的 token 查
  O-->>S: 額度資料
  S-->>A: usedPercent、resetsAt
  A->>S: 關閉
  A-->>U: alice  5h 12%  weekly 40%
  Note over A,S: 20 秒沒回應就關掉，只影響這一行
```

握手與未登入的錯誤回應［實測］；登入後的真資料沒看過。圖中的百分比是示意。`list` 則完全不連網，只解讀 `auth.json` 裡的 email 與方案名稱。

## 圖 4 改名 `codex-as rename alice carol`

```mermaid
flowchart TD
  A["codex-as rename alice carol"] --> V{"兩個名稱的格式都合法嗎"}
  V -- 否 --> X["拒絕"]
  V -- 是 --> LK{"拿得到 alice 和 carol 的鎖嗎"}
  LK -- 否 --> X
  LK -- 是 --> B{"alice 存在、carol 不存在嗎<br/>拿到鎖之後才查"}
  B -- 否 --> X
  B -- 是 --> P{"alice 是預設帳號嗎<br/>跟 ~/.codex 是同一個資料夾"}
  P -- 是 --> R["拒絕：要換預設名<br/>請設 CODEX_AS_DEFAULT"]
  P -- 否 --> T{"是真資料夾嗎"}
  T -- 否 --> X
  T -- 是 --> W{"有 worktree 嗎"}
  W -- 有 --> X2["拒絕並列出路徑<br/>git 記的是絕對路徑"]
  W -- 沒有 --> Y{"提醒先關掉 alice 的所有 codex 視窗<br/>你輸入 y 嗎（-y 也會印提醒）"}
  Y -- 否 --> X3["取消"]
  Y -- 是 --> S["停掉 alice 的 daemon"]
  S -- 停不掉 --> X
  S -- 已停 --> M2{"carol 仍不存在嗎"}
  M2 -- 否 --> X
  M2 -- 是 --> M["抽屜改名，完成"]
```

為什麼要先關視窗：codex 開新對話時會把整條路徑建出來（`rollout/src/recorder.rs:1749` `fs::create_dir_all(parent)`）。alice 的視窗還開著時改名，它會在舊路徑重建一個真資料夾，新對話寫在那裡，不在共用的 `~/.codex/sessions`［推論，沒跑］。憑證不會寫錯地方：換新憑證前會重讀檔案、比對 `account_id`，檔案不見就不換（`login/src/auth/manager.rs:2995-3003`、`3514-3518`）［原始碼］。

第一版**不做** `codex-as default <name>`（換「直接打 codex」的帳號），理由：切換預設帳號要搬動憑證，任何一步出錯都可能遺失登入，而日常用 `codex-as <name>` 就夠了。`codex-as default` 不帶名稱仍可用，只顯示目前的預設帳號名。

## 圖 5 恢復以前的對話

```mermaid
flowchart TD
  A["codex-as bob resume"] --> B{"有指定對話 ID 嗎"}
  B -- 沒有 --> C["codex 列出對話選單"]
  C --> D{"這段對話有建立者標記嗎"}
  D -- 沒有，舊對話 --> E["列出"]
  D -- 有，是 bob --> E
  D -- 有，是別人 --> F["不列出"]
  B -- 用對話名稱找 --> N["不篩帳號，但只查自己帳號的資料庫<br/>別的帳號的對話可能找不到"]
  N --> G
  B -- 有 --> G{"cli_resume_account_check<br/>有開嗎，目前預設關"}
  G -- 關 --> H["可以恢復"]
  G -- 開，且建立者不是 bob --> I["codex 拒絕"]
  G -- 開，且建立者是 bob --> H
```

- 選單的篩選：`tui/src/resume_picker.rs:2633`；`--last` 同樣有篩（`tui/src/lib.rs:866`）。列表的差別見下表［實測］。
- 用名稱找不篩帳號：`tui/src/named_session_lookup.rs:68`、`exec/src/lib.rs:2254`。但它只查資料庫、不掃對話檔（`tui/src/named_session_lookup.rs:86` `use_state_db_only: true`；`thread-store/src/local/list_threads.rs:319-348`），而資料庫各帳號私有。資料庫的回填只做一次，做完就跳過（`rollout/src/metadata.rs:227-228`），所以別的帳號之後新建的對話，多半不在自己的資料庫裡［原始碼＋推論；讀取時的修補 `rollout/src/state_db.rs:616` 何時會補進來沒追完］。**跨帳號請用對話 ID**。用真 codex 0.172.0 量到的名稱查找結果［實測，未登入、對話檔是手寫的］：自己取的名稱只寫在建立者帳號自己的 `session_index.jsonl`，別的帳號一律找不到；沒取名時的預設名稱（第一句話）只有在那段對話已經進了自己帳號的資料庫時才找得到；用 ID 則跨帳號都找得到，而且讀的同時會把那段對話補進自己帳號的資料庫。API key 登入看得到全部（`app-server/src/request_processors/thread_processor.rs:6186`）。圖中「有，是 bob」這條：用 app-server 的列表與手寫的建立者標記量到會列出［實測，未登入］；真 codex 實際怎麼寫建立者標記沒量到。
- 用 ID 恢復這條依據 `app-server/src/request_processors/thread_resume_account.rs:18-22`、`features/src/lib.rs:1167-1171`［原始碼］；`cli_resume_account_check` 打開後，用 ID 恢復別的帳號建的對話會被拒絕，訊息是 "This thread was created with a different ChatGPT account or workspace. Sign in with the original account to resume it."［實測，未登入］。
- 這是 codex 的規則。codex-as 不改對話檔去繞過它［設計］。

我用兩個共用 sessions 的 `CODEX_HOME`、假帳號資料、未登入狀態量到［實測，Windows junction，不是 symlink］：

| 對話 | 不篩帳號 | 篩帳號（挑選畫面的做法） |
|---|---|---|
| 另一個帳號建的 | 兩邊都看得到，後來才新增的也看得到 | **看不到** |
| 沒有帳號標記的舊對話 | 看得到 | 看得到 |

## 圖 6 登出與刪除

```mermaid
flowchart TD
  A["codex-as logout alice<br/>或 codex-as rm alice"] --> B{"名稱合法、帳號存在<br/>不是預設帳號、是真資料夾"}
  B -- 否 --> X["拒絕"]
  B -- 是 --> LK{"拿得到 alice 的鎖嗎"}
  LK -- 否 --> X
  LK -- 是 --> N["提醒先關掉 alice 的所有 codex 視窗"]
  N --> R{"是 rm 嗎"}
  R -- 否 --> S["停掉 alice 的 daemon"]
  R -- 是 --> W{"有 worktree 嗎"}
  W -- 有 --> X2["拒絕並列出路徑"]
  W -- 沒有 --> D{"沒加 -y 時<br/>列出會刪的附件與圖片數<br/>你輸入 y 嗎"}
  D -- 否 --> Y["取消"]
  D -- 是或有 -y --> S
  S -- 停不掉 --> X
  S -- 已停 --> F["在 alice 環境執行 codex logout"]
  F --> G{"成功嗎"}
  G -- 否 --> Z["停止並回報，不刪任何東西"]
  G -- 是 --> H{"是 rm 嗎"}
  H -- 否 --> I["抽屜保留<br/>提醒 MCP 登入還在"]
  H -- 是 --> J{"刪抽屜成功嗎<br/>~/.codex 的本體不受影響"}
  J -- 是 --> K["完成"]
  J -- 否 --> J2["列出還剩下什麼<br/>提示可以重跑 rm"]
```

`logout` 不問 y，`rm` 才問。提醒關視窗的理由同圖 4。

`codex logout` 會**嘗試**向 OpenAI 撤銷 token；撤銷失敗只記 log，仍會刪掉本機憑證並回成功（`login/src/auth/manager.rs:1111-1114`）［原始碼］。設定檔壞掉時它回 1 且不刪憑證［實測］。

## 1.4 出事時會怎樣

| 情況 | 結果 | 依據 |
|---|---|---|
| 一個帳號的 token 壞了 | 只有那個帳號受影響（`list`、`usage` 單一帳號出錯只影響自己那一行） | ［設計］ |
| alice 正在用時執行 `logout`／`rm`／重新登入 | daemon 會先停，但其他開著的視窗停不掉。它們記憶體裡的舊登入何時失效不確定，提示會請你先關掉 | ［未查證］ |
| alice 的視窗開著時 `rm`／`rename` | 舊路徑會被重建成真資料夾，之後的新對話寫在那裡；下次補捷徑時被改名成 `sessions.local-*`，從共用歷史消失（資料沒刪）。憑證不會寫錯地方。提示會請你先關掉 | ［推論］圖 4 下方 |
| 兩個終端機同時操作同一帳號 | 每個帳號一把鎖，後到的報錯；`add`、`rename`、`logout`、`rm` 中斷後都可以重跑 | ［設計］ |
| 重新登入成同一個 workspace 的另一個人 | 開著的視窗只比對 `account_id`，而它就是 workspace 編號（`login/src/server.rs:866-870`；`login/src/auth/manager.rs:1532` 的註解），所以可能悄悄變成另一人。先關視窗 | ［原始碼］未實測 |
| 直接打 `codex`（不經 codex-as） | 不受 codex-as 保護；懷疑身分不對就先 `codex app-server daemon stop` | ［推論］ |
| 共用設定裡有 `forced_chatgpt_workspace_id` 或 `forced_login_method` | 不符合的帳號一啟動就會被 codex 刪掉登入（判斷在 `login/src/auth/manager.rs:1494-1500`，workspace 那條的訊息在 `1542`） | ［原始碼］ |
| 共用設定用自訂 `model_provider` | 用的是那邊的金鑰，跟選哪個帳號無關 | ［原始碼］ |
| 共用設定有 `sqlite_home` | 所有帳號共用資料庫（`core/src/config/mod.rs:4536-4541`） | ［原始碼］ |
| `.env` 設了 `OPENAI_FEDERATION_RULE_ID` 這類變數 | 身分會被換掉；`.env` 是 codex 自己讀的，codex-as 清不到 | ［原始碼］ |
| codex 改版 | `usage` 是實驗性介面可能失效；共用清單要重查（例如 `skills/.system` 版本不同會被重寫）。另外，對話壓縮與搬移用的 `rollout-maintenance.lock` 在各帳號自己的 `.tmp`，不共用（`rollout/src/maintenance.rs:4-5` 要求同一個 codex home 不可同時做）；這兩個功能目前預設關，而且發布前另外會拿共用的寫入鎖（`rollout/src/compression.rs:961-962`），所以先不處理，改版時重查 | ［原始碼］ |

## 1.5 它不做什麼

- 不支援 Windows；一般帳號不支援憑證放 keyring。
- 第一版不換預設帳號。
- 不自動在額度用完時換帳號。
- 不防同一台機器上的管理員：token 是檔案，有 root 權限的人讀得到。
- 不判斷你的用法是否符合 OpenAI 使用條款；條款查到什麼見 1.6（README 的 Caveats 也有提醒）。

## 1.6 使用條款：一個人用多個帳號，合不合 OpenAI 的規定

**為什麼要查**：codex-as 讓一個人在同一台電腦用多個 ChatGPT 帳號跑 codex。如果 OpenAI 規定不行，帳號可能被 suspend（暫停使用）或刪除，工具做得再好也沒用。

**先講三個詞**

| 名詞 | 意思 | 比喻 |
|---|---|---|
| Terms of Use（使用條款） | 個人用 ChatGPT、Codex 時同意的合約，違反可以停權 | 健身房的會員合約 |
| Usage Policies（使用政策） | 規定「拿來做什麼」不行，例如詐騙、武器 | 健身房裡哪些器材不能亂用 |
| rate limit／usage limit（速率限制／用量限制） | 每個帳號一段時間內能用多少，例如 Codex 的 5 小時、每週額度（`codex-as usage` 顯示的就是它） | 會員卡一天只能進場兩次 |

合約沒寫「一個人不能辦兩張卡」，但寫了「不能想辦法突破一天兩次的限制」；辦兩張卡就是為了一天進四次，算不算突破，合約沒講清楚。OpenAI 的情況就是這樣。

**查了哪些文件**（2026-12-02 讀官方網頁原文）

| 文件 | 是什麼 | 網址 | 版本日期 |
|---|---|---|---|
| Terms of Use | 個人方案的合約 | https://openai.com/policies/row-terms-of-use/ | Effective 2026-01-01 |
| Usage Policies | 用途限制 | https://openai.com/policies/usage-policies/ | Effective 2026-11-20 |
| Service Terms | 各服務（含 Codex）的補充條款 | https://openai.com/policies/service-terms/ | Updated 2026-11-13 |
| Help Center：OpenAI account sharing policy | 官方說明帳號能不能共用 | https://help.openai.com/en/articles/10471989-openai-account-sharing-policy | 頁面只有相對日期 |
| Help Center：Using Codex with your ChatGPT plan | Codex 額度怎麼算、用完怎麼辦 | https://help.openai.com/en/articles/11369540-using-codex-with-your-chatgpt-plan | 頁面只有相對日期 |

Terms of Use 寫明：住在歐洲經濟區、瑞士、英國的人適用另一份歐盟版。台灣不在其中，所以適用上表這份［推論：照頁面上的適用範圍說明］。ChatGPT Business 等企業方案的席位不適用這份，見下面「還不知道的」。

**原文寫了什麼**［官方文件］

| 主題 | 原文 | 出處 |
|---|---|---|
| 一個人擁有多個帳號 | **五份文件都沒有任何一句提到**，沒有允許也沒有禁止 | 上表全部 |
| 把帳號給別人用 | "You may not share your account credentials or make your account available to anyone else" | Terms of Use〈Registration〉 |
| 一個帳號給一個人 | "Your OpenAI account is meant for you—the individual who created it." | account sharing policy |
| 同一帳號多台電腦 | "You are welcome to use your OpenAI account on multiple devices." | account sharing policy |
| 規避限制 | "circumvent any rate limits or restrictions" | Terms of Use〈What you cannot do〉 |
| 額度用完怎麼辦 | "add credits, use an available reset, upgrade, or wait"（買點數、用重置機會、升級、等重置；**沒有列「換帳號」**） | Codex 額度說明 |
| 違反的後果 | "suspend or terminate your access to our Services or delete your account"；被停權可向 Support 申訴（〈Appeals〉） | Terms of Use〈Termination and suspension〉 |

Usage Policies 只禁止 "circumventing our safeguards"（安全防護，不是額度），沒提多帳號，也沒提被停權後另開新帳號；Service Terms 談 Codex 的只有產出程式碼的授權問題。

**分情境判斷**（OpenAI 沒有針對多帳號的官方解釋，這張表全部是［推論］）

| 情境 | 判斷 | 理由 |
|---|---|---|
| 一個人有公司帳號和個人帳號，各用在各的用途 | 風險低 | 沒有條文禁止擁有多個帳號；每個帳號都是本人在用 |
| 幾個人共用一個帳號，或用 codex-as 登入別人的帳號 | **明確違反** | "make your account available to anyone else" |
| 一個人有多個付費帳號，**一個額度用完就換下一個** | 灰色、偏高風險 | 很可能被解讀成 "circumvent any rate limits"；官方列的補額度方法沒有換帳號 |
| 開多個免費帳號累積額度 | 風險最高 | 同上，而且動機最像規避限制 |

**對 codex-as 的影響**

- 1.5「不自動在額度用完時換帳號」維持［設計］：自動輪替最像規避 rate limit，工具不做這件事。
- 結構上也做不到［設計］：codex-as 啟動時用 `exec` 把自己換成 codex，之後工具就不在了，不可能監看額度。
- 使用者仍可以先用 `usage` 查額度，再手動換帳號，效果等於手動輪替。這是用法問題，工具擋不了也不擋。
- README 的 Caveats 加一句，請使用者自行確認用法符合 OpenAI 條款，不要用來規避額度［設計］。

**還不知道的**［未查證］

- OpenAI 實際怎麼看「一個人多個付費帳號輪用」，有沒有停權案例。
- 同一人的多個帳號會不會被關聯；一個被停權會不會連帶影響其他帳號。
- 社群文章說條款「明文禁止多個免費帳號」，現行條文找不到這句，可能是舊版的。
- ChatGPT Business 等企業方案的席位適用 OpenAI Services Agreement（https://openai.com/policies/business-terms ）。搜尋摘要說它要求一個 End User Account（使用者帳號）只給一個人用，原文沒讀。
- 條款會改：引用前先看頁面上的 Effective 日期，跟上表比對。

## 實作說明

- 1.6 的條款內容是 2026-12-02 讀官方網頁的結果，之後沒有重讀；引用前要先對照網頁上的 Effective 日期。README 的 Caveats 也有條款提醒（含 Terms of Use 網址）。
- 文中標示的 `檔名:行號` 與［實測］／［原始碼］是設計階段對 codex 0.172.0 的查證結果；實作階段沒有重新核對這些行號。自動測試用的是假 `codex`，所以這些對真 codex 的主張仍待用真 codex 驗證。
- 流程圖是設計時畫的；實際程式碼層面的順序以 `codex-as` 為準（例如 `add` 先拿鎖、修捷徑、`login status`、確認、停 daemon，最後才 `codex login`）。
