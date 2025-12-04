# Nginx 多服務管理工具

在 WSL Ubuntu 上快速建立和管理多個 local domain 反向代理服務,讓 Windows 瀏覽器可以透過自訂域名訪問。

## 功能特色

- **自動安裝**: 首次使用自動檢查並安裝 nginx
- **一鍵管理**: 簡單命令新增/刪除/列出服務
- **反向代理**: 支援將域名代理到任何後端服務
- **SSL 支援**: 使用 mkcert 生成本地信任憑證，支援 HTTPS
- **自動同步**: Windows hosts 自動更新工具
- **多服務支援**: 可管理無限多個域名和服務
- **安全檢查**: 每次操作都會驗證 nginx 配置

## 系統需求

- WSL 2 (Ubuntu)
- Windows 10/11
- 管理員權限 (更新 Windows hosts 檔案時需要)

## 快速開始

### 1. WSL 端設定

```bash
# 進入專案目錄
cd /home/jarvis/project/idea/nginx-linux

# 新增第一個服務 (會自動安裝 nginx)
./nginx-manager.sh add api.local http://localhost:3000

# 新增更多服務
./nginx-manager.sh add admin.local http://localhost:8080
./nginx-manager.sh add blog.local http://localhost:4000

# 查看所有服務
./nginx-manager.sh list
```

### 2. Windows 端設定

> **💡 提示**: Windows 批次檔位置: `E:\1_tools\3_scripts\bat\003_#nginx-linux\`

**方法 1: 使用 Windows 批次檔 (推薦)**

1. 在檔案總管開啟: `E:\1_tools\3_scripts\bat\003_#nginx-linux\`
2. 右鍵點擊批次檔
3. 選擇 "Run as administrator"

**方法 2: 從 WSL 路徑執行**

1. 在檔案總管開啟: `\\wsl$\Ubuntu-22.04\home\jarvis\project\idea\nginx-linux\windows`
2. 右鍵點擊 `Update-Hosts.bat`
3. 選擇 "Run as administrator"

**方法 3: 直接使用 PowerShell**

```powershell
# 以管理員身份開啟 PowerShell,執行以下命令:
& "\\wsl$\Ubuntu-22.04\home\jarvis\project\idea\nginx-linux\windows\Update-WSLHosts.ps1"
```

### 3. 測試

在 Windows 瀏覽器中輸入:
- `http://api.local`
- `http://admin.local`
- `http://blog.local`

## 指令說明

### nginx-manager.sh (WSL)

```bash
# 新增服務
./nginx-manager.sh add <domain> <backend-url>
# 範例: ./nginx-manager.sh add api.local http://localhost:3000

# 新增服務 (含 SSL)
./nginx-manager.sh add <domain> <backend-url> --ssl
# 範例: ./nginx-manager.sh add api.local http://localhost:3000 --ssl

# 新增服務 (含 SSL 和 API 代理)
./nginx-manager.sh add <domain> <backend-url> --ssl --api <port>
# 範例: ./nginx-manager.sh add api.local http://localhost:3000 --ssl --api 9228
# 這會將 /api/* 路徑代理到 http://localhost:9228

# 更新服務後端位址
./nginx-manager.sh update <domain> <backend-url>
# 範例: ./nginx-manager.sh update api.local http://localhost:3001

# 更新服務 - 只加入 API 代理
./nginx-manager.sh update <domain> --api <port>
# 範例: ./nginx-manager.sh update api.local --api 9228

# 更新服務 - 同時更新後端和 API
./nginx-manager.sh update <domain> <backend-url> --ssl --api <port>
# 範例: ./nginx-manager.sh update api.local http://localhost:3001 --ssl --api 9228

# 刪除服務
./nginx-manager.sh remove <domain>
# 範例: ./nginx-manager.sh remove api.local

# 列出所有服務
./nginx-manager.sh list

# 顯示 nginx 和服務狀態
./nginx-manager.sh status

# 啟用服務
./nginx-manager.sh enable <domain>

# 停用服務
./nginx-manager.sh disable <domain>

# 顯示說明
./nginx-manager.sh help
```

#### API 代理說明

使用 `--api <port>` 參數可以將 `/api/*` 路徑代理到指定的後端 API 服務：

```bash
# 前端: http://localhost:3000，後端 API: http://localhost:9228
./nginx-manager.sh add myapp.local http://localhost:3000 --ssl --api 9228

# 結果:
# https://myapp.local/       → http://localhost:3000 (前端)
# https://myapp.local/api/*  → http://localhost:9228 (後端 API)
```

#### SSL 相關指令

```bash
# 初始化 SSL 環境 (安裝 mkcert，首次使用 SSL 前必須執行)
./nginx-manager.sh ssl-init

# 為現有服務啟用 SSL
./nginx-manager.sh ssl-enable <domain>
# 範例: ./nginx-manager.sh ssl-enable api.local

# 為現有服務停用 SSL
./nginx-manager.sh ssl-disable <domain>
# 範例: ./nginx-manager.sh ssl-disable api.local

# 顯示 SSL 環境狀態
./nginx-manager.sh ssl-status
```

### Windows 更新工具

**使用批次檔 (推薦)**

```batch
# 從 WSL 路徑執行 (雙擊或右鍵 -> Run as administrator)
Update-Hosts.bat

# 或使用可攜式版本 (可複製到任何 Windows 位置)
Update-Hosts-Windows.bat
```

**直接使用 PowerShell**

```powershell
# 更新 hosts 檔案 (需管理員權限)
& "\\wsl$\Ubuntu-22.04\home\jarvis\project\idea\nginx-linux\windows\Update-WSLHosts.ps1"

# 清除所有 WSL 域名映射
& "\\wsl$\Ubuntu-22.04\home\jarvis\project\idea\nginx-linux\windows\Update-WSLHosts.ps1" clear

# 顯示說明
& "\\wsl$\Ubuntu-22.04\home\jarvis\project\idea\nginx-linux\windows\Update-WSLHosts.ps1" help
```

## 使用範例

### 範例 1: 新增 API 服務

```bash
# WSL: 新增服務
./nginx-manager.sh add api.local http://localhost:3000

# Windows: 在 E:\1_tools\3_scripts\bat\003_#nginx-linux\ 中
# 右鍵點擊 Update-Hosts-Windows.bat -> Run as administrator

# 瀏覽器: 訪問
# http://api.local
```

### 範例 2: 代理到 Docker 容器

```bash
# WSL: 新增服務 (假設 Docker 容器運行在 port 8080)
./nginx-manager.sh add myapp.local http://localhost:8080

# Windows: 在 E:\1_tools\3_scripts\bat\003_#nginx-linux\ 中
# 右鍵點擊 Update-Hosts-Windows.bat -> Run as administrator

# 瀏覽器: 訪問
# http://myapp.local
```

### 範例 3: 管理多個服務

```bash
# WSL: 新增多個服務
./nginx-manager.sh add api.local http://localhost:3000
./nginx-manager.sh add admin.local http://localhost:3001
./nginx-manager.sh add web.local http://localhost:8080

# 查看所有服務
./nginx-manager.sh list

# 輸出範例:
# 域名                           後端服務                                  狀態
# ----                           --------                                  ----
# api.local                      http://localhost:3000                     啟用
# admin.local                    http://localhost:3001                     啟用
# web.local                      http://localhost:8080                     啟用

# Windows: 在 E:\1_tools\3_scripts\bat\003_#nginx-linux\ 中
# 右鍵點擊 Update-Hosts-Windows.bat -> Run as administrator
# 一次更新所有域名
```

## 工作原理

### WSL 端

1. `nginx-manager.sh` 檢查並安裝 nginx
2. 為每個域名生成獨立的 nginx 配置檔案
3. 配置檔案包含反向代理設定、WebSocket 支援、日誌等
4. 將域名記錄到 `.wsl-domains` 檔案中

### Windows 端

1. `Update-WSLHosts.ps1` 讀取 WSL 的 `.wsl-domains` 檔案
2. 自動獲取當前 WSL IP 地址 (WSL 重啟後 IP 可能改變)
3. 更新 Windows `hosts` 檔案,將域名映射到 WSL IP
4. 清除 DNS 快取,立即生效

## 檔案結構

### WSL 端 (Linux)
```
/home/jarvis/project/idea/nginx-linux/
├── nginx-manager.sh                    # WSL 管理工具
├── .wsl-domains                        # 域名列表 (自動生成)
├── windows/
│   ├── Update-WSLHosts.ps1             # PowerShell 更新腳本
│   └── Update-Hosts.bat                # 批次檔 (從 WSL 路徑執行)
└── README.md                           # 說明文件
```

### Windows 端
```
E:\1_tools\3_scripts\bat\003_#nginx-linux\
└── (批次檔)                             # Windows 端更新 hosts 的批次檔
```

## 配置檔案位置

### WSL/Linux 路徑
- **Nginx 配置**: `/etc/nginx/sites-available/<domain>`
- **Nginx 啟用**: `/etc/nginx/sites-enabled/<domain>`
- **Nginx 日誌**: `/var/log/nginx/<domain>_access.log` 和 `<domain>_error.log`
- **SSL 憑證**: `/etc/nginx/ssl/<domain>.pem` 和 `<domain>-key.pem`
- **域名列表**: `/home/jarvis/project/idea/nginx-linux/.wsl-domains`

### Windows 路徑
- **Windows hosts**: `C:\Windows\System32\drivers\etc\hosts`
- **批次檔位置**: `E:\1_tools\3_scripts\bat\003_#nginx-linux\`
- **WSL 訪問路徑**: `\\wsl$\Ubuntu-22.04\home\jarvis\project\idea\nginx-linux\`

## 常見問題

### Q: WSL 重啟後域名無法訪問?

A: WSL 的 IP 地址在重啟後可能改變,需要重新執行 `Update-WSLHosts.ps1`:

```powershell
# Windows (管理員 PowerShell)
.\Update-WSLHosts.ps1
```

### Q: Port 80 已被佔用?

A: 檢查是否有其他服務佔用 port 80:

```bash
# WSL: 查看 port 80 使用情況
sudo lsof -i :80

# 或使用 netstat
sudo netstat -tlnp | grep :80

# 停止佔用的服務後再啟動 nginx
sudo systemctl restart nginx
```

### Q: 如何查看 nginx 日誌?

A: 每個域名都有獨立的日誌檔案:

```bash
# 查看訪問日誌
sudo tail -f /var/log/nginx/api.local_access.log

# 查看錯誤日誌
sudo tail -f /var/log/nginx/api.local_error.log
```

### Q: 如何修改現有服務的後端地址?

A: 使用相同的域名重新新增即可:

```bash
# 會提示是否覆蓋,選擇 y
./nginx-manager.sh add api.local http://localhost:4000
```

或手動編輯配置檔:

```bash
# 編輯配置
sudo nano /etc/nginx/sites-available/api.local

# 測試配置
sudo nginx -t

# 重載 nginx
sudo systemctl reload nginx
```

### Q: Update-WSLHosts.ps1 提示權限不足?

A: 需要以管理員身份執行:

1. 搜尋 "PowerShell"
2. 右鍵選擇 "以系統管理員身分執行"
3. 進入目錄並執行腳本

### Q: 如何暫時停用某個服務?

A: 使用 disable 指令:

```bash
# 停用服務 (不刪除配置)
./nginx-manager.sh disable api.local

# 需要時再啟用
./nginx-manager.sh enable api.local
```

### Q: 如何完全清除所有 WSL 域名映射?

A: 在 Windows 端執行:

```powershell
.\Update-WSLHosts.ps1 clear
```

### Q: 支援 HTTPS 嗎?

A: 支援！使用 mkcert 生成本地信任憑證。

#### SSL 快速開始

```bash
# 1. 初始化 SSL 環境 (首次使用)
./nginx-manager.sh ssl-init

# 2a. 新增服務時直接啟用 SSL
./nginx-manager.sh add api.local http://localhost:3000 --ssl

# 2b. 或為現有服務啟用 SSL
./nginx-manager.sh ssl-enable api.local

# 3. 查看 SSL 狀態
./nginx-manager.sh ssl-status
```

#### Windows 安裝 CA 憑證

為了讓 Windows 瀏覽器信任 SSL 憑證（不顯示警告），需要安裝本地 CA：

**步驟 1: 複製憑證到 Windows**

```bash
# 在 WSL 執行
cp "$(mkcert -CAROOT)/rootCA.pem" /mnt/c/temp/
```

**步驟 2: 在 Windows 安裝憑證**

方法 A - 使用 PowerShell（推薦，需管理員權限）:
```powershell
Import-Certificate -FilePath "C:\temp\rootCA.pem" -CertStoreLocation Cert:\LocalMachine\Root
```

方法 B - 使用 GUI:
1. 開啟檔案總管，到 `C:\temp\`
2. 雙擊 `rootCA.pem`
3. 點選「安裝憑證」
4. 選擇「本機電腦」→ 下一步
5. 選擇「將所有憑證放入以下存放區」
6. 點「瀏覽」→ 選擇「**受信任的根憑證授權單位**」
7. 完成安裝

**步驟 3: 重新啟動瀏覽器**

安裝後重新啟動瀏覽器，訪問 `https://api.local` 應該就不會出現憑證警告了。

**驗證安裝**（PowerShell）:
```powershell
Get-ChildItem Cert:\LocalMachine\Root | Where-Object { $_.Subject -like "*mkcert*" }
```

## 進階使用

### 自動化 Windows hosts 更新

建立 Windows 工作排程器任務,在 WSL 啟動時自動更新 hosts:

1. 開啟「工作排程器」
2. 建立基本工作
3. 觸發程序: 登入時
4. 動作: 啟動程式
   - 程式: `powershell.exe`
   - 引數: `-ExecutionPolicy Bypass -File "\\wsl$\Ubuntu-22.04\home\jarvis\project\idea\nginx-linux\windows\Update-WSLHosts.ps1"`
5. 勾選「以最高權限執行」

### 自訂 nginx 配置

如需更進階的 nginx 配置 (如 SSL、限流、快取等),可以直接編輯配置檔:

```bash
# 編輯配置
sudo nano /etc/nginx/sites-available/api.local

# 測試配置
sudo nginx -t

# 重載
sudo systemctl reload nginx
```

### WebSocket 支援

所有生成的配置預設已包含 WebSocket 支援:

```nginx
proxy_set_header Upgrade $http_upgrade;
proxy_set_header Connection "upgrade";
```

### 日誌分析

使用 `goaccess` 分析 nginx 日誌:

```bash
# 安裝 goaccess
sudo apt install goaccess

# 分析日誌
sudo goaccess /var/log/nginx/api.local_access.log -o report.html --log-format=COMBINED

# 在瀏覽器中開啟 report.html
```

## 安全注意事項

- ⚠️ 僅用於本地開發環境
- ⚠️ 不建議在生產環境使用 `.local` 域名
- ⚠️ 確保後端服務只監聽 localhost
- ⚠️ 定期更新 nginx 和系統套件

## 故障排除

### 1. 檢查 nginx 狀態

```bash
./nginx-manager.sh status
```

### 2. 檢查 nginx 配置

```bash
sudo nginx -t
```

### 3. 檢查域名列表

```bash
cat .wsl-domains
```

### 4. 檢查 WSL IP

```bash
hostname -I
```

### 5. 重新啟動 nginx

```bash
sudo systemctl restart nginx
```

### 6. 查看完整日誌

```bash
sudo journalctl -u nginx -f
```

## 授權

此工具為開源工具,自由使用。

## 貢獻

歡迎提出問題和改進建議!

## 更新日誌

### v1.1.0 (2025-12-03)
- 新增 SSL 支援 (使用 mkcert)
- 新增 `ssl-init` 指令初始化 SSL 環境
- 新增 `ssl-enable` / `ssl-disable` 指令
- 新增 `ssl-status` 指令查看 SSL 狀態
- `add` 指令支援 `--ssl` 參數
- `list` 指令顯示 SSL 狀態
- 刪除服務時自動清理 SSL 憑證

### v1.0.0 (2025-11-12)
- 初始版本
- 支援自動安裝 nginx
- 支援多服務管理
- 支援 Windows hosts 自動更新
- 支援 WebSocket
- 彩色終端輸出
- 完整的錯誤處理

## 聯絡方式

如有問題或建議,請聯絡開發者。
