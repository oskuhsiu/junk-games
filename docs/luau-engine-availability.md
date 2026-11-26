# Luau Engine 可用性查核

查核時間：2026-11-17 05:34–05:36 UTC，臺灣時間 13:34–13:36。

目前可取得網站與文件頁面，但未取得可用的安裝檔或引擎原始碼。公開下載鏈路在直接 HTTP 請求中回傳 404；使用者也回報 macOS 下載失敗。狀態保留為「可用性待證實」，尚未安裝或執行此工具。

## 網站宣稱的功能

[首頁](https://luauengine.org/)與[下載頁](https://luauengine.org/download)將 Luau Engine 描述為開源 Roblox Studio fork，列出 editor、CLI、跨平台獨立輸出，以及 0.9.4 版本。下列項目仍是網站聲明，尚未由可取得的引擎程式或安裝檔驗證：

- Studio、runtime 與 toolchain 採 MIT 授權。
- Windows、macOS、Linux 桌面輸出，以及 Web 與 dedicated server 輸出。
- 既有 Roblox place 與腳本相容。
- Roblox Corporation 官方授權關係。

[授權頁](https://luauengine.org/docs/licensing)與首頁有相同的官方關係聲明；本次未取得 Roblox 官方來源對該關係的確認。

## 實際存取結果

以下為直接 GET 請求結果。網站與主要 GitHub 路徑以 Mozilla/5.0 User-Agent 讀取；另以 Python-urllib User-Agent 複查 GitHub API。對安裝腳本與 binary 路徑僅讀取回應狀態與短內容，未執行安裝指令。

| 項目 | 實際 URL | 結果 |
| :--- | :--- | :--- |
| 首頁 | https://luauengine.org/ | HTTP 200，HTML |
| 下載頁 | https://luauengine.org/download | HTTP 200，HTML |
| View source 指向的倉庫 | https://github.com/Luau-Engine/LuauEngine | HTTP 404，GitHub HTML |
| 各平台下載按鈕共用的 release 路徑 | https://github.com/Luau-Engine/LuauEngine/releases/latest | HTTP 404，GitHub HTML |
| 原始碼倉庫 API | https://api.github.com/repos/Luau-Engine/LuauEngine | HTTP 404，JSON 的 message 為 Not Found；Mozilla 與 Python User-Agent 結果相同 |
| 搜尋索引出現的另一個倉庫 | https://api.github.com/repos/Luau-Engine/Roblox-Studio | HTTP 404，JSON 的 message 為 Not Found |
| 下載頁列出的安裝腳本 | https://luauengine.org/install.sh | HTTP 404，站內 Page not found HTML |
| 下載頁列出的 AppImage | https://luauengine.org/dl/latest/LuauEngineStudio-x86_64.AppImage | HTTP 404，站內 Page not found HTML |
| Homebrew 公開 cask API | https://formulae.brew.sh/api/cask/luau-engine.json | HTTP 404；未確認是否另有自訂 tap |
| 對照用的官方 Luau 倉庫 API | https://api.github.com/repos/luau-lang/luau | HTTP 200，正常倉庫 JSON |
| 對照用的官方 Luau Homebrew formula | https://formulae.brew.sh/api/formula/luau.json | HTTP 200，正常套件 JSON；這是 Luau 語言，不是 Luau Engine |

GitHub connector 以 Luau-Engine/LuauEngine 查詢，也回傳 GitHub API 404。Web 讀取工具對相同倉庫與 release 路徑同樣取得 404。

## 使用者端結果

使用者在本次對話中回報，macOS 下載也遇到 404 或其他錯誤。此回報支持下載失敗不只出現在 agent 的 Web 讀取工具，但未確定使用者端該次錯誤的 HTTP 細節。

## 搜尋索引與直接讀取的差異

搜尋索引仍有 Luau-Engine/LuauEngine 文件與帳號頁面的較早快照，包含安裝與授權內容。索引曾收錄內容不代表目前原始碼倉庫或 release 可公開取得。直接 HTTP 與 connector 的查核結果記錄於上表。

## 存取限制與結論

渲染瀏覽器複查未完成：瀏覽器工具回報 The browser access host is unavailable，未取得互動瀏覽器畫面。這是本機瀏覽器工具的連線限制，不能用來判斷網站是否封鎖 agent。

直接 HTTP 請求可讀取首頁與下載頁，也可讀取官方 Luau 的 GitHub 與 Homebrew 資料，因此目前沒有觀察到 GitHub 或 Homebrew 的全面存取失敗。是否有針對特定路徑或請求端的封鎖仍未確定；404 也可能來自私有化、移除、改名或未提供的端點，僅靠現有回應無法判定原因。

目前的可操作狀態是：網站宣稱提供可用工具，但其公開連結未提供可取得的 binary 或引擎原始碼。可用性需以成功取得實際安裝檔、對應版本原始碼與授權內容後再確認。

## 後續查核條件

- 取得能下載實際檔案的完整 URL，核對狀態、內容類型、檔案格式與版本。
- 取得可公開讀取的引擎原始碼倉庫與授權檔，確認內容包含 runtime／editor／CLI，而非只有網站文件。
- 有來源可確認的套件後，執行最小範例並產生一個可獨立執行的遊戲。

相關專案比較見 [Roblox 開源替代品調查](roblox-open-source-scouting-report.md)。
