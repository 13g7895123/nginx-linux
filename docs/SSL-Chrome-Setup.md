# Chrome SSL 憑證完整設定指南

本文件說明如何在 Windows Chrome 瀏覽器中設定本地 SSL 憑證，使 HTTPS 連線不顯示「不安全」警告。

## 前置條件

- 已在 WSL 執行 `./nginx-manager.sh ssl-init` 初始化 SSL 環境
- 已為服務啟用 SSL（使用 `--ssl` 或 `ssl-enable`）

## 問題說明

當你看到 Chrome 顯示「不安全」或「您的連線不是私人連線」時，代表瀏覽器不信任該 SSL 憑證的簽發者（CA）。

解決方法是將 mkcert 產生的本地 CA 憑證安裝到 Windows 的受信任根憑證存放區。

---

## 步驟一：確認 CA 憑證來源

⚠️ **重要**：由於腳本使用 `sudo` 執行 mkcert，CA 憑證位於 root 使用者目錄。

在 WSL 執行：

```bash
# 檢查憑證是誰簽發的
sudo openssl x509 -in /etc/nginx/ssl/<你的域名>.pem -noout -issuer

# 範例輸出：
# issuer=O = mkcert development CA, OU = root@jarvis, CN = mkcert root@jarvis
```

如果顯示 `root@jarvis`，則需要複製 root 的 CA 憑證。

---

## 步驟二：複製 CA 憑證到 Windows

在 WSL 執行：

```bash
# 複製 root 使用者的 CA 憑證
sudo cp /root/.local/share/mkcert/rootCA.pem /mnt/c/temp/rootCA.pem

# 確認檔案已複製
ls -la /mnt/c/temp/rootCA.pem
```

---

## 步驟三：在 Windows 安裝 CA 憑證

### 方法 A：使用 PowerShell（推薦）

1. **以系統管理員身分開啟 PowerShell**
   - 按 `Win + X`，選擇「Windows 終端機 (系統管理員)」
   - 或搜尋 "PowerShell"，右鍵選擇「以系統管理員身分執行」

2. **執行安裝指令**

```powershell
# 安裝到本機電腦的根憑證存放區
Import-Certificate -FilePath "C:\temp\rootCA.pem" -CertStoreLocation Cert:\LocalMachine\Root

# 也安裝到當前使用者（可選，但建議）
Import-Certificate -FilePath "C:\temp\rootCA.pem" -CertStoreLocation Cert:\CurrentUser\Root
```

3. **驗證安裝成功**

```powershell
Get-ChildItem Cert:\LocalMachine\Root | Where-Object { $_.Subject -like "*mkcert*" }
```

應該會看到類似輸出：
```
Thumbprint                                Subject
----------                                -------
XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX  CN=mkcert root@jarvis, OU=root@jarvis, O=mkcert development CA
```

### 方法 B：使用 GUI

1. 開啟檔案總管，到 `C:\temp\`
2. 雙擊 `rootCA.pem` 檔案
3. 點選「安裝憑證...」按鈕
4. 選擇「本機電腦」，點「下一步」
5. 選擇「將所有憑證放入以下存放區」
6. 點「瀏覽...」按鈕
7. 選擇「**受信任的根憑證授權單位**」
8. 點「確定」→「下一步」→「完成」
9. 出現安全警告時，點「是」確認

---

## 步驟四：重新啟動 Chrome

**必須完全關閉 Chrome，包括背景程序！**

### 方法 1：使用工作管理員

1. 按 `Ctrl + Shift + Esc` 開啟工作管理員
2. 找到所有 "Google Chrome" 程序
3. 選取後點「結束工作」
4. 確認沒有任何 Chrome 程序在執行
5. 重新開啟 Chrome

### 方法 2：使用指令

在 PowerShell 或命令提示字元執行：

```powershell
# 結束所有 Chrome 程序
taskkill /F /IM chrome.exe

# 等待幾秒後重新開啟
Start-Process chrome
```

---

## 步驟五：測試 HTTPS 連線

1. 開啟 Chrome
2. 訪問你的 HTTPS 網站，例如 `https://av.l`
3. 確認網址列顯示 🔒 鎖頭圖示，而非「不安全」

---

## 疑難排解

### 問題：安裝憑證後仍顯示不安全

**可能原因 1：安裝了錯誤的 CA**

檢查 Windows 中安裝的憑證名稱是否與簽發者匹配：

```powershell
# 查看已安裝的 mkcert CA
Get-ChildItem Cert:\LocalMachine\Root | Where-Object { $_.Subject -like "*mkcert*" } | Format-List Subject
```

確認輸出中的使用者名稱（如 `root@jarvis`）與憑證簽發者一致。

**可能原因 2：Chrome 沒有完全重啟**

使用工作管理員確認沒有任何 Chrome 背景程序。

**可能原因 3：憑證沒有安裝到正確的存放區**

確認憑證在「受信任的根憑證授權單位」：

1. 在 Chrome 網址列輸入：`chrome://settings/security`
2. 點「管理憑證」
3. 切換到「受信任的根憑證授權單位」分頁
4. 尋找 `mkcert` 開頭的憑證

### 問題：有多個 mkcert CA 憑證

如果你看到多個 mkcert 憑證（例如 `jarvis@jarvis` 和 `root@jarvis`），需要確認哪一個是正確的：

```bash
# 在 WSL 檢查憑證簽發者
sudo openssl x509 -in /etc/nginx/ssl/<域名>.pem -noout -issuer
```

然後只保留對應的 CA 憑證，可以刪除不需要的：

1. `chrome://settings/security` → 管理憑證
2. 「受信任的根憑證授權單位」分頁
3. 找到錯誤的 mkcert 憑證
4. 選取後點「移除」

### 問題：重新產生憑證後又不安全

如果你重新執行了 `ssl-init` 或重新安裝了 mkcert，CA 憑證會改變，需要重新執行本文件的所有步驟。

---

## 自動化腳本

為方便日後使用，可以在 Windows 建立批次檔：

建立 `C:\temp\Install-CA.bat`：

```batch
@echo off
echo 正在安裝 mkcert CA 憑證...
echo.
echo 請確保此視窗是以系統管理員身分執行！
echo.
pause

powershell -Command "Import-Certificate -FilePath 'C:\temp\rootCA.pem' -CertStoreLocation Cert:\LocalMachine\Root"
powershell -Command "Import-Certificate -FilePath 'C:\temp\rootCA.pem' -CertStoreLocation Cert:\CurrentUser\Root"

echo.
echo 安裝完成！請重新啟動 Chrome。
pause
```

右鍵以系統管理員身分執行即可。

---

## 完整流程總結

```
┌─────────────────────────────────────────────────────────────────┐
│                        WSL 端                                   │
├─────────────────────────────────────────────────────────────────┤
│ 1. ./nginx-manager.sh ssl-init          # 初始化 SSL 環境      │
│ 2. ./nginx-manager.sh ssl-enable <域名>  # 啟用 SSL            │
│ 3. sudo cp /root/.local/share/mkcert/rootCA.pem /mnt/c/temp/   │
└─────────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────────┐
│                      Windows 端                                 │
├─────────────────────────────────────────────────────────────────┤
│ 4. 以管理員身分開啟 PowerShell                                  │
│ 5. Import-Certificate -FilePath "C:\temp\rootCA.pem" `         │
│       -CertStoreLocation Cert:\LocalMachine\Root               │
│ 6. 完全關閉 Chrome（包括背景程序）                               │
│ 7. 重新開啟 Chrome                                              │
│ 8. 訪問 https://<域名> 確認顯示 🔒                              │
└─────────────────────────────────────────────────────────────────┘
```

---

## 相關連結

- [mkcert GitHub](https://github.com/FiloSottile/mkcert)
- [主要說明文件](../README.md)
