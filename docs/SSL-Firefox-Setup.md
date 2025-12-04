# Firefox SSL 憑證完整設定指南

Firefox 使用自己的憑證存放區，不使用 Windows 系統憑證，因此需要單獨設定。

## 前置條件

- 已在 WSL 執行 `./nginx-manager.sh ssl-init` 初始化 SSL 環境
- 已為服務啟用 SSL（使用 `--ssl` 或 `ssl-enable`）

---

## 方法一：自動安裝（推薦）

如果 Firefox 安裝在標準位置，mkcert 可以自動安裝 CA 到 Firefox。

### 步驟 1：安裝 NSS 工具

在 WSL 執行：

```bash
sudo apt install libnss3-tools
```

### 步驟 2：找到 Firefox Profile 目錄

Firefox 的憑證存放在 Profile 目錄中。

**Windows Firefox Profile 位置：**
```
C:\Users\<使用者名稱>\AppData\Roaming\Mozilla\Firefox\Profiles\
```

**從 WSL 訪問：**
```
/mnt/c/Users/<使用者名稱>/AppData/Roaming/Mozilla/Firefox/Profiles/
```

### 步驟 3：手動安裝 CA 到 Firefox Profile

```bash
# 設定你的 Windows 使用者名稱
WIN_USER="jarvis"

# 找到 Firefox Profile 目錄
FIREFOX_PROFILE=$(ls -d /mnt/c/Users/$WIN_USER/AppData/Roaming/Mozilla/Firefox/Profiles/*.default-release 2>/dev/null | head -1)

# 確認找到目錄
echo "Firefox Profile: $FIREFOX_PROFILE"

# 如果找到，安裝 CA 憑證
if [ -n "$FIREFOX_PROFILE" ]; then
    # 使用 root 的 CA（因為 ssl-enable 用 sudo 執行）
    sudo certutil -A -n "mkcert root@jarvis" -t "C,," -i /root/.local/share/mkcert/rootCA.pem -d sql:"$FIREFOX_PROFILE"
    echo "CA 憑證已安裝到 Firefox"
else
    echo "找不到 Firefox Profile 目錄"
fi
```

### 步驟 4：重新啟動 Firefox

完全關閉並重新開啟 Firefox。

---

## 方法二：透過 Firefox 設定匯入（GUI）

### 步驟 1：複製 CA 憑證到 Windows

在 WSL 執行：

```bash
# 複製 root 使用者的 CA 憑證
sudo cp /root/.local/share/mkcert/rootCA.pem /mnt/c/temp/rootCA.pem
```

### 步驟 2：開啟 Firefox 憑證管理員

1. 開啟 Firefox
2. 在網址列輸入：`about:preferences#privacy`
3. 往下捲動到「憑證」區塊
4. 點選「檢視憑證...」按鈕

![Firefox 憑證設定位置](https://i.imgur.com/placeholder.png)

### 步驟 3：匯入 CA 憑證

1. 切換到「憑證機構」分頁
2. 點選「匯入...」按鈕
3. 瀏覽到 `C:\temp\rootCA.pem`
4. 勾選「信任此 CA 以識別網站」
5. 點選「確定」

![Firefox 匯入憑證](https://i.imgur.com/placeholder2.png)

### 步驟 4：驗證安裝

1. 在憑證機構列表中搜尋 "mkcert"
2. 應該會看到 `mkcert root@jarvis`（或類似名稱）

### 步驟 5：測試

1. 訪問你的 HTTPS 網站，例如 `https://av.l`
2. 確認網址列顯示 🔒 鎖頭圖示

---

## 方法三：使用 about:config 設定（進階）

如果你想讓 Firefox 也使用 Windows 系統憑證：

1. 在 Firefox 網址列輸入：`about:config`
2. 接受風險警告
3. 搜尋：`security.enterprise_roots.enabled`
4. 將值設為 `true`

這樣 Firefox 就會信任 Windows 系統的根憑證，但這個方法**需要先在 Windows 安裝 CA 憑證**（參考 [Chrome 設定指南](SSL-Chrome-Setup.md)）。

---

## 疑難排解

### 問題：找不到 Firefox Profile 目錄

Profile 目錄名稱可能有所不同，嘗試：

```bash
# 列出所有 Profile 目錄
ls -la /mnt/c/Users/$WIN_USER/AppData/Roaming/Mozilla/Firefox/Profiles/
```

常見的 Profile 目錄名稱：
- `xxxxxxxx.default-release`（Firefox 67+）
- `xxxxxxxx.default`（舊版 Firefox）

### 問題：certutil 指令找不到

安裝 NSS 工具：

```bash
sudo apt install libnss3-tools
```

### 問題：權限被拒絕

確保 Firefox 已完全關閉後再執行 certutil 指令。

### 問題：匯入後仍顯示不安全

1. **確認匯入正確的 CA**
   
   檢查憑證簽發者：
   ```bash
   sudo openssl x509 -in /etc/nginx/ssl/<域名>.pem -noout -issuer
   ```
   
   確認 Firefox 中匯入的憑證名稱與輸出相符。

2. **完全重啟 Firefox**
   
   確保沒有 Firefox 背景程序：
   - Windows 工作管理員 → 結束所有 Firefox 程序

3. **清除 Firefox 快取**
   
   - `Ctrl + Shift + Delete`
   - 選擇「快取」
   - 點選「立即清除」

### 問題：有多個 mkcert CA

如果你看到多個 mkcert 憑證，刪除不需要的：

1. `about:preferences#privacy` → 檢視憑證
2. 「憑證機構」分頁
3. 找到錯誤的 mkcert 憑證
4. 選取後點「刪除或撤銷信任...」

---

## 自動化腳本

在 WSL 中建立自動安裝腳本：

```bash
#!/bin/bash
# install-firefox-ca.sh

WIN_USER="${1:-jarvis}"
CA_PATH="/root/.local/share/mkcert/rootCA.pem"
CA_NAME="mkcert root@jarvis"

# 檢查 CA 是否存在
if [ ! -f "$CA_PATH" ]; then
    echo "錯誤: 找不到 CA 憑證 $CA_PATH"
    echo "請先執行: ./nginx-manager.sh ssl-init"
    exit 1
fi

# 找到 Firefox Profile
PROFILES_DIR="/mnt/c/Users/$WIN_USER/AppData/Roaming/Mozilla/Firefox/Profiles"

if [ ! -d "$PROFILES_DIR" ]; then
    echo "錯誤: 找不到 Firefox Profiles 目錄"
    echo "請確認 Windows 使用者名稱: $WIN_USER"
    exit 1
fi

# 遍歷所有 Profile
for profile in "$PROFILES_DIR"/*; do
    if [ -d "$profile" ]; then
        echo "安裝到 Profile: $(basename "$profile")"
        sudo certutil -A -n "$CA_NAME" -t "C,," -i "$CA_PATH" -d sql:"$profile" 2>/dev/null
        if [ $? -eq 0 ]; then
            echo "✓ 安裝成功"
        else
            echo "✗ 安裝失敗 (可能 Firefox 正在執行)"
        fi
    fi
done

echo ""
echo "請完全關閉並重新開啟 Firefox"
```

使用方式：

```bash
# 給予執行權限
chmod +x install-firefox-ca.sh

# 執行（使用你的 Windows 使用者名稱）
sudo ./install-firefox-ca.sh jarvis
```

---

## 完整流程總結

```
┌─────────────────────────────────────────────────────────────────┐
│                        WSL 端                                   │
├─────────────────────────────────────────────────────────────────┤
│ 1. ./nginx-manager.sh ssl-init          # 初始化 SSL 環境      │
│ 2. ./nginx-manager.sh ssl-enable <域名>  # 啟用 SSL            │
│ 3. sudo apt install libnss3-tools       # 安裝 NSS 工具        │
└─────────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────────┐
│                      方法 A: 指令安裝                           │
├─────────────────────────────────────────────────────────────────┤
│ 4. 完全關閉 Firefox                                             │
│ 5. sudo certutil -A -n "mkcert root@jarvis" -t "C,," \         │
│       -i /root/.local/share/mkcert/rootCA.pem \                │
│       -d sql:"/mnt/c/Users/jarvis/.../Profiles/xxx.default"    │
│ 6. 重新開啟 Firefox                                             │
└─────────────────────────────────────────────────────────────────┘
                             或
┌─────────────────────────────────────────────────────────────────┐
│                      方法 B: GUI 匯入                           │
├─────────────────────────────────────────────────────────────────┤
│ 4. sudo cp /root/.local/share/mkcert/rootCA.pem /mnt/c/temp/   │
│ 5. Firefox → about:preferences#privacy → 檢視憑證              │
│ 6. 憑證機構 → 匯入 → 選擇 C:\temp\rootCA.pem                    │
│ 7. 勾選「信任此 CA 以識別網站」→ 確定                           │
│ 8. 重新開啟 Firefox                                             │
└─────────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────────┐
│                        測試                                     │
├─────────────────────────────────────────────────────────────────┤
│ 9. 訪問 https://<域名> 確認顯示 🔒                              │
└─────────────────────────────────────────────────────────────────┘
```

---

## Firefox vs Chrome 差異

| 項目 | Chrome | Firefox |
|------|--------|---------|
| 憑證存放區 | Windows 系統 | Firefox 自有 |
| 安裝方式 | Import-Certificate | certutil 或 GUI 匯入 |
| 需要管理員權限 | 是 | 否（GUI 方式） |
| 支援企業根憑證 | 預設 | 需啟用 `security.enterprise_roots.enabled` |

---

## 相關連結

- [Chrome SSL 設定指南](SSL-Chrome-Setup.md)
- [mkcert GitHub](https://github.com/FiloSottile/mkcert)
- [主要說明文件](../README.md)
