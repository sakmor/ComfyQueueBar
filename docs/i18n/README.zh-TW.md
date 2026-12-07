<p align="center"><img src="../../assets/app-icon.png" width="112" alt="ComfyQueueBar 圖示" /></p>

# ComfyQueueBar

**在 macOS 選單列，一鍵查看 ComfyUI 佇列。** 查看執行中的工作、目前節點進度，並決定下一個執行的工作。

**讓 Agent 把 token 花在製作影片上，進度交給 ComfyQueueBar。**

長時間生成影片時，Agent 若反覆查詢「完成了嗎」，每次模型回合與工具結果都可能消耗 token。ComfyQueueBar 讓 Agent 訂閱指定工作一次，由 App 與程式化等待接手監控，再於事件抵達或你回到對話時處理結果，減少重複查進度的 token 消耗。

[詳細教學：安裝、訂閱、續查與 token 節省原理](AGENT_TOKEN_GUIDE.zh-TW.md)

App 自行監控不會呼叫語言模型；Agent 處理結果仍會使用 token。實際節省取決於原本查詢頻率、模型與影片耗時，目前未量測固定節省比例。標準 MCP 不會自動喚醒閒置對話。

[English](../../README.md) · [简体中文](README.zh-CN.md) · **繁體中文** · [日本語](README.ja.md)

以下操作畫面更新至 v1.6.0，使用虛構伺服器、工作與範例圖片；不含私人資料或即時工作流程。

## 看看它怎麼用

**點選選單列圖示查看所有已儲存伺服器；開啟工作區可查看個別佇列、歷史與設定。**

<p align="center"><img src="../images/overview-light.png" width="360" alt="v1.6.0 伺服器總覽，顯示搜尋、空閒篩選與各伺服器狀態" /></p>

App 支援英文、簡體中文、繁體中文與日文，依 macOS 偏好語言顯示。GitHub 截圖維持英文，以下按鈕名稱以英文對照說明。更改系統語言或 App 語言後，請重新啟動 App。

<details>
<summary>查看工作區、歷史與設定畫面</summary>

<table>
  <tr>
    <td align="center"><img src="../images/workspace-light.png" width="460" alt="淺色工作區，包含伺服器清單、執行中和等待中的工作" /><br /><strong>淺色佇列</strong></td>
    <td align="center"><img src="../images/workspace-dark.png" width="460" alt="深色工作區與詳細佇列" /><br /><strong>深色佇列</strong></td>
  </tr>
  <tr>
    <td align="center"><img src="../images/workspace-history.png" width="460" alt="最近完成的工作與歷史搜尋" /><br /><strong>工作歷史</strong></td>
    <td align="center"><img src="../images/workspace-settings.png" width="460" alt="目前工作區設定與已儲存伺服器" /><br /><strong>連線設定</strong></td>
  </tr>
</table>

</details>

## 最近完成與新功能

每 **15 秒**讀取最新 **200 筆**伺服器歷史，可依最近一小時、24 小時、今天或已載入歷史篩選，並搜尋工作名稱或輸出檔名。未提供時間的紀錄只出現在「已載入歷史」。展開「失敗與中斷」可查看伺服器錯誤原因；清除 ComfyUI 歷史也會移除這些紀錄。

- **媒體預覽與下載**：點選縮圖或 Preview & download…，選擇輸出後原生預覽圖片／影片，再透過 Download… 選擇儲存位置。MP4、MOV、M4V 需 macOS 支援其編碼，其他格式仍可下載。
- **通知**：齒輪設定可選關閉、每項完成或佇列完成通知，並另開失敗／斷線提醒。新安裝預設啟用整批完成及失敗／斷線通知，需 macOS 授權；原有明確偏好保留。設定頁顯示權限並提供測試及系統設定入口；通知不會喚醒閒置 AI 對話。首次連線不通知舊歷史。
- **區網掃描**：在「設定 → 連線」展開「掃描區網」，搜尋 Wi-Fi／乙太網路與本機的 ComfyUI。預設檢查 8188、8000，可輸入自訂連接埠；找到後可儲存位址或先確認佇列。遠端 ComfyUI 需以 `--listen 0.0.0.0` 啟動，並開放防火牆與 macOS 區域網路權限。只掃描私人 IPv4 網段；大型網段限制於附近 /22 範圍，最多 1024 個位址，並限制為 48 個並行探測。
- **多伺服器**：輸入位址與名稱，按 Save address；所有已儲存主機會同時持續監控；主機總覽顯示生成中、等待中、空閒或斷線狀態，點選卡片查看詳細佇列。可啟用「任一主機轉為空閒時通知」安排下一批工作。
- **喚醒 Mac**：在已儲存位址設定目標網卡 MAC、廣播 IPv4 與 UDP 連接埠，可手動喚醒或為目前選用的伺服器啟用離線時自動喚醒。完整步驟與限制見[遠端設定教學](REMOTE_SETUP.zh-TW.md)。
- **時間估算**：顯示 App 首次觀察後的執行時間；至少三筆設定相近且有起訖時間的成功工作才估算剩餘時間，負載與快取可能影響準確度。

## 監控 Valtz 影片生成

ComfyQueueBar 1.8 起也能在 ComfyUI 主機旁監控 Valtz 的 MiniMax H3 生成（唯讀，不會送出或取消 Valtz 工作）。

- 在**設定 > Valtz** 開啟，填入 Valtz Server 位址（例如 `http://192.168.1.109:47600`）與權杖（Valtz 的 **Settings > Valtz Server**），權杖存於 macOS 鑰匙圈。
- `valtzctl video` 在自己的行程執行，不會出現在 Server 的 `/v1/videos`。要監控它，請填 SSH 主機與批次腳本把 stdout 導向 `*.events.jsonl` 的資料夾；也可以填上層資料夾（例如 `/Users/you/Movies`），App 會把底下每個子資料夾當成一個批次自動掃描，開新批次不必改設定；App 使用這台 Mac 現有的 SSH 金鑰。
- Valtz 會出現在主機清單；生成時選單列顯示 `V<百分比>`，目前佇列顯示段落、階段（例如 `denoise`）、百分比與步數。
- 完成紀錄列出最近 7 天，含影片縮圖與預覽視窗（播放、下載、在 Finder 中顯示）。Server 工作從 `/v1/videos/{id}/content` 下載；`valtzctl` 工作複製檔名含段名的成片（例如 `02a.events.jsonl` 對應 `bbq_02a_s1.mp4`）。
- 紀錄 15 分鐘沒更新會標為卡住，不會當作完成。尚未提供 Valtz 完成通知。
- AI 代理可用 MCP 工具 `valtz_status` 讀取同一份狀態。

## GPUtw 與遠端 Mac 教學

[English](../REMOTE_SETUP.md) · [简体中文](REMOTE_SETUP.zh-CN.md) · [繁體中文](REMOTE_SETUP.zh-TW.md) · [日本語](REMOTE_SETUP.ja.md)

**[GPUtw.ai 影片佇列圖文快速入門](GPUTW_SETUP.zh-TW.md)**：從編譯、登入、核對連接埠到開始監控，附上實際「1 個執行中＋11 個等待中」的影片佇列截圖。

學習 GPUtw 登入、辨認不同連接埠的服務、閱讀 `0`／`—`／`!`／`…`、切換前核對近期工作，以及 Wake-on-LAN 與 SSH 設定。

多伺服器監控、區域網路掃描與新版工作區自 v1.6.0 起提供。v1.5.x 使用者可在 App 設定中按「檢查更新…」升級。

## 功能與需求

- 原生 SwiftUI 工具，沒有 Dock 視窗，不使用 Electron；自動更新使用開源 Sparkle 框架。
- 選單列顯示執行中與等待中工作的總數；兩份清單每 **4 秒**更新。
- 顯示工作流程名稱、簡短 prompt ID、節點數與等待順序。
- **Prioritize（優先執行）**：確認後將等待中的工作移至佇列前端。
- **Stop（停止）**：確認後要求中斷執行中的工作，保留等待佇列。
- 安裝選用的伺服器擴充後，每 **1 秒**更新目前節點名稱與百分比。
- 儲存伺服器位址，支援手動更新、本機連線與 SSH 轉送。

| 項目 | 需求 |
| --- | --- |
| Mac | macOS 13 Ventura 或更新版本 |
| 編譯 | Swift 5.9 或更新版本；由適用的 Xcode／Command Line Tools 提供 |
| ComfyUI | 可存取 `/queue`、`/prompt`；指定工作停止需 `/interrupt` 支援 `prompt_id` |
| 節點進度 | ComfyUI 提供 `comfy_execution.progress.ProgressHandler`、`add_progress_handler`、`execution.reset_progress_state` |
| 擴充環境 | 使用 ComfyUI 本身的 Python 環境與既有 `aiohttp` |

App 僅支援 macOS；遠端 ComfyUI 可在 macOS、Linux 或 Windows 執行。建置產生目前 Mac 架構的程式，並非 universal binary。舊版或第三方 ComfyUI 的相容性可能不同。

## 下載 Mac App

[ComfyQueueBar — Apple Silicon ZIP](https://github.com/sakmor/ComfyQueueBar/releases/latest/download/ComfyQueueBar-macOS-arm64.zip)

需要 macOS 13 或更新版本與 Apple Silicon（M1 或更新晶片）。下載 ZIP 後解壓縮，將 `ComfyQueueBar.app` 移至「應用程式」並開啟，不需安裝 Swift 或 Xcode。Intel Mac 請使用下方原始碼建置步驟。

此版本使用 ad-hoc 簽章，尚未經 Apple 公證。如 macOS 阻擋開啟，先嘗試開啟，再到「系統設定 → 隱私權與安全性」選擇「強制打開」並確認；僅對本倉庫 Release 下載的檔案操作。

## 自動更新

v1.2.0 起會自動檢查（通常每 24 小時）、下載並在適當時機安裝已簽章的更新。面板提供「自動更新 App」開關與「檢查更新」按鈕。請將 App 放在可寫入的應用程式資料夾；v1.1.0 或更舊版本需先手動下載新版一次。GitHub 截圖維持英文，未展示新增的更新控制項。

## 用 Skill 讓 AI 查詢工作

先看 [Agent 省 token 實作教學](AGENT_TOKEN_GUIDE.zh-TW.md)，內含可直接貼上的指令、如何取得完整 prompt ID、結果判讀與疑難排解。

1. 安裝最新版 App 並連線至 ComfyUI。
2. 開啟 **設定 → AI Agent 整合 → 一鍵設定 Claude／Codex**，然後重新開啟代理對話。更新 App 後再次執行設定，即可更新已安裝的 skill 與 MCP adapter；被取代的 skill 會備份。
3. 在 Codex 輸入 `$comfyqueuebar 檢查連線`；Claude Code 使用 `/comfyqueuebar 檢查連線`。
4. 查詢已有工作：`$comfyqueuebar 確認 prompt ID <prompt_id> 的結果`。保留代理回傳的訂閱 ID，下次輸入 `$comfyqueuebar 繼續查詢訂閱 <subscription_id>`。Claude Code 改用 `/comfyqueuebar` 前綴。

將佔位文字換成真實 ID。Skill 不會提交工作或變更佇列，通常只等待一次、最長 45 秒；逾時不代表工作失敗或完成，仍可用訂閱 ID 續查。標準 MCP 不會自動喚醒閒置對話，可啟用 App 完成／失敗通知後回到對話續查。詳見[完整教學與疑難排解（英文）](../AGENT_INTEGRATION.md#use-the-comfyqueuebar-skill)。

## 快速開始

### 1. 準備編譯工具

```sh
xcode-select --install
swift --version
```

已安裝工具可跳過安裝。請確認 Swift 至少為 5.9；版本太舊時更新 Command Line Tools，或選用適用的 Xcode。

### 2. 下載並建置

```sh
git clone https://github.com/sakmor/ComfyQueueBar.git
cd ComfyQueueBar
bash build-app.sh
open build/ComfyQueueBar.app
```

腳本編譯 release 程式、建立 App bundle 並使用本機 ad-hoc 簽章；只重建此 repository 的 `build/ComfyQueueBar.app`，不會安裝或啟動 ComfyUI。

### 3. 連線

1. 啟動你現有的 ComfyUI。
2. 點選 macOS 選單列上的 ComfyQueueBar 圖示。
3. 在齒輪設定的 **ComfyUI 位址** 輸入位址，通常為 `http://127.0.0.1:8188`。
4. 點選 **連線**，核對連接埠與近期工作，再按 **監控此伺服器**。
5. 在 ComfyUI 提交工作，下一次更新時應出現在面板。

最新有效回應確認空佇列時才顯示 `0`；斷線或資料過期顯示 `—`，需要登入顯示 `!`，首次確認連線顯示 `…`。數字代表選用連接埠的 ComfyUI 工作數。也可直接檢查：

```sh
curl --fail http://127.0.0.1:8188/queue
```

### 4. 啟用節點進度（選用）

基本佇列監看不需要擴充。要查看節點進度，請安裝到**實際提供連線端點的 ComfyUI**：

若 ComfyUI 安裝在這台 Mac，請在 App 開啟「設定 → 節點進度 → 安裝進度擴充…」，再選擇 ComfyUI 資料夾。等目前生成完成後重新啟動 ComfyUI。App 不會覆寫已存在的擴充。若連線到遠端伺服器，請在伺服器上安裝。

```sh
bash install-comfyui-extension.sh /path/to/ComfyUI
# 路徑有空格時加上引號
bash install-comfyui-extension.sh "$HOME/AI Tools/ComfyUI"
```

等待生成結束後重新啟動 ComfyUI，再檢查：

```sh
curl --fail http://127.0.0.1:8188/comfyqueuebar/queue-progress
```

尚未回報進度時，回應中的 null 值屬正常。App 只顯示 prompt ID 與執行中工作相符的進度。**百分比是目前節點的進度，不是整個工作流程的完成度**；換節點時可能重新開始，有些節點不回報百分比。遠端連線需將擴充安裝在伺服器上。

## 安裝與登入時啟動

```sh
mkdir -p "$HOME/Applications"
cp -R build/ComfyQueueBar.app "$HOME/Applications/"
open "$HOME/Applications/ComfyQueueBar.app"
```

替換前先結束現有 App。需要登入時啟動，可在 macOS「系統設定 → 一般 → 登入項目」加入 App；名稱依系統版本可能不同，App 不會自動註冊。

## 操作的實際行為

**Prioritize** 使用 `front: true` 重新提交選取的工作流程，再刪除原本的等待項目，因此 prompt ID 會改變，不會中斷目前執行的工作。這是多次請求的操作；中途斷線或原工作開始執行時，可能發生競態或重複項目。App 會嘗試復原，無法確認結果時回報 ID；重試前請先檢查佇列。

**Stop** 重新確認佇列後，將選取的 prompt ID 傳給 `/interrupt`，不清除等待工作。相容伺服器會中斷指定工作，下一項可能接著開始。舊伺服器可能忽略 ID 而執行全域中斷。

重新提交保留 `/queue` 回傳的 prompt graph 與 `extra_data`，無法保留 API 未回傳的私有欄位或提交選項。含外部副作用或付費 API 節點的工作，重新提交前請確認影響。

## 隱私與遠端連線

佇列請求傳送至設定的 ComfyUI 位址；更新檢查與下載另外使用 GitHub。沒有分析、遙測或雲端帳號，Sparkle 系統資訊回報已關閉。位址與更新偏好儲存在 macOS user defaults，佇列回應可能包含工作流程 metadata。

擴充新增唯讀 JSON 路由，透過 ComfyUI 內部進度 registry 觀察進度，並包裝 reset 函式以逐工作重新註冊；不開 WebSocket、不修改佇列。路由沿用伺服器的網路曝露範圍，**不會自動限制為 localhost**。建議使用可信任網路或 SSH port forwarding。

GPUtw 私人或密碼保護的執行個體可使用「設定 → 登入 GPUtw…」，開啟正確服務後按「確認此 ComfyUI」，核對連接埠與近期工作，再按「監控此伺服器」。登入過期可重新登入；Cookie 由 App 的 WebKit 管理，受保護的輸出也使用相同登入狀態。完整步驟見 [GPUtw 與遠端設定教學](REMOTE_SETUP.zh-TW.md)。

App 沒有通用的自訂 API key 或 bearer token 介面；GPUtw 登入資料由 App 的 WebKit 管理，不會寫入伺服器書籤或 Agent 橋接資料。一般 API 請求仍不支援 query-string 憑證。

## 進一步文件（部分為英文）

- [完整操作說明](../USAGE.md)
- [遠端連線、SSH 與 Windows 設定](REMOTE_SETUP.zh-TW.md)
- [疑難排解、更新與移除](../TROUBLESHOOTING.md)
- [架構、API、測試與相容性](../DEVELOPMENT.md)
- [安全說明](../../SECURITY.md)、[貢獻指南](../../CONTRIBUTING.md)、[更新紀錄](../../CHANGELOG.md)

## 授權與致謝

採用 [MIT 授權](../../LICENSE)。源自 AniClayFilm repository 中供 [Clay Trouble](https://www.youtube.com/@ClayTrouble) 使用的工具；獨立版本具有多語介面、獨立 App identifier 與進度端點，不包含影片素材、工作流程、模型或憑證。

[ComfyUI](https://github.com/Comfy-Org/ComfyUI) 是獨立專案；ComfyQueueBar 是社群工具，並非官方產品，也未隨附 ComfyUI 原始碼。
