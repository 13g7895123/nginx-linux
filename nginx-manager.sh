#!/bin/bash

# Nginx 多服務管理工具
# 用途: 管理多個 local domain 反向代理服務

set -e

# 顏色定義
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 配置
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOMAINS_FILE="$SCRIPT_DIR/.wsl-domains"
NGINX_SITES_AVAILABLE="/etc/nginx/sites-available"
NGINX_SITES_ENABLED="/etc/nginx/sites-enabled"
SSL_DIR="/etc/nginx/ssl"

# 輔助函數
print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_info() {
    echo -e "${BLUE}ℹ${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

# 檢查並安裝 nginx
check_and_install_nginx() {
    print_info "檢查 nginx 安裝狀態..."

    if ! command -v nginx &> /dev/null; then
        print_warning "nginx 未安裝，正在安裝..."
        sudo apt update
        sudo apt install nginx -y
        print_success "nginx 安裝完成"
    else
        print_success "nginx 已安裝 ($(nginx -v 2>&1 | cut -d'/' -f2))"
    fi
}

# 檢查並啟用 nginx 服務
check_and_enable_nginx() {
    print_info "檢查 nginx 服務狀態..."

    # 檢查是否已啟用
    if ! systemctl is-enabled nginx &> /dev/null; then
        print_warning "nginx 服務未啟用，正在啟用..."
        sudo systemctl enable nginx
        print_success "nginx 服務已啟用"
    else
        print_success "nginx 服務已啟用"
    fi

    # 檢查是否正在運行
    if ! systemctl is-active nginx &> /dev/null; then
        print_warning "nginx 服務未運行，正在啟動..."
        sudo systemctl start nginx
        print_success "nginx 服務已啟動"
    else
        print_success "nginx 服務運行中"
    fi
}

# 檢查並安裝 mkcert
check_and_install_mkcert() {
    if ! command -v mkcert &> /dev/null; then
        print_warning "mkcert 未安裝，正在安裝..."
        sudo apt update
        sudo apt install -y libnss3-tools
        
        # 下載 mkcert
        local mkcert_url="https://github.com/FiloSottile/mkcert/releases/download/v1.4.4/mkcert-v1.4.4-linux-amd64"
        sudo curl -fsSL "$mkcert_url" -o /usr/local/bin/mkcert
        sudo chmod +x /usr/local/bin/mkcert
        
        # 安裝本地 CA
        mkcert -install
        print_success "mkcert 安裝完成"
    fi
}

# 生成 SSL 憑證
generate_ssl_cert() {
    local domain=$1
    
    # 確保 SSL 目錄存在
    if [ ! -d "$SSL_DIR" ]; then
        sudo mkdir -p "$SSL_DIR"
    fi
    
    # 檢查憑證是否已存在
    if [ -f "$SSL_DIR/$domain.pem" ] && [ -f "$SSL_DIR/$domain-key.pem" ]; then
        print_info "SSL 憑證已存在: $domain"
        return 0
    fi
    
    print_info "生成 SSL 憑證: $domain"
    
    # 使用 mkcert 生成憑證
    cd "$SSL_DIR"
    sudo mkcert -cert-file "$domain.pem" -key-file "$domain-key.pem" "$domain" "localhost" 127.0.0.1 ::1
    cd - > /dev/null
    
    print_success "SSL 憑證已生成"
}

# 初始化環境
init_environment() {
    check_and_install_nginx
    check_and_enable_nginx

    # 建立域名列表檔案
    if [ ! -f "$DOMAINS_FILE" ]; then
        touch "$DOMAINS_FILE"
        print_info "建立域名列表檔案: $DOMAINS_FILE"
    fi
}

# 生成 nginx 配置 (HTTP)
generate_nginx_config() {
    local domain=$1
    local backend=$2
    local api_port=$3
    local config_file="$NGINX_SITES_AVAILABLE/$domain"

    # 生成 API location 區塊
    local api_location=""
    if [ -n "$api_port" ]; then
        api_location="
    # API 反向代理
    location /api {
        proxy_pass http://localhost:$api_port;
        proxy_http_version 1.1;

        # 標頭設定
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;

        # 超時設定
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
    }
"
    fi

    sudo tee "$config_file" > /dev/null <<EOF
# Auto-generated configuration for $domain
# Backend: $backend
# API Port: ${api_port:-none}
# Generated at: $(date)

server {
    listen 80;
    listen [::]:80;

    server_name $domain;

    # 日誌
    access_log /var/log/nginx/${domain}_access.log;
    error_log /var/log/nginx/${domain}_error.log;
$api_location
    # 反向代理設定
    location / {
        proxy_pass $backend;
        proxy_http_version 1.1;

        # 標頭設定
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;

        # WebSocket 支援
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";

        # 超時設定
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
    }
}
EOF

    print_success "配置檔已生成: $config_file"
}

# 生成 nginx 配置 (HTTPS with SSL)
generate_nginx_ssl_config() {
    local domain=$1
    local backend=$2
    local api_port=$3
    local config_file="$NGINX_SITES_AVAILABLE/$domain"

    # 生成 API location 區塊
    local api_location=""
    if [ -n "$api_port" ]; then
        api_location="
    # API 反向代理
    location /api {
        proxy_pass http://localhost:$api_port;
        proxy_http_version 1.1;

        # 標頭設定
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;

        # 超時設定
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
    }
"
    fi

    sudo tee "$config_file" > /dev/null <<EOF
# Auto-generated configuration for $domain
# Backend: $backend
# API Port: ${api_port:-none}
# SSL: enabled
# Generated at: $(date)

# HTTP -> HTTPS 重定向
server {
    listen 80;
    listen [::]:80;

    server_name $domain;

    # 重定向到 HTTPS
    return 301 https://\$server_name\$request_uri;
}

# HTTPS 服務
server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;

    server_name $domain;

    # SSL 憑證
    ssl_certificate $SSL_DIR/$domain.pem;
    ssl_certificate_key $SSL_DIR/$domain-key.pem;

    # SSL 設定
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384:ECDHE-ECDSA-CHACHA20-POLY1305:ECDHE-RSA-CHACHA20-POLY1305:DHE-RSA-AES128-GCM-SHA256:DHE-RSA-AES256-GCM-SHA384;
    ssl_prefer_server_ciphers off;
    ssl_session_timeout 1d;
    ssl_session_cache shared:SSL:10m;
    ssl_session_tickets off;

    # 日誌
    access_log /var/log/nginx/${domain}_access.log;
    error_log /var/log/nginx/${domain}_error.log;
$api_location
    # 反向代理設定
    location / {
        proxy_pass $backend;
        proxy_http_version 1.1;

        # 標頭設定
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;

        # WebSocket 支援
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";

        # 超時設定
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
    }
}
EOF

    print_success "SSL 配置檔已生成: $config_file"
}

# 新增服務
add_service() {
    local domain=""
    local backend=""
    local api_port=""
    local use_ssl=false

    # 解析參數
    while [[ $# -gt 0 ]]; do
        case $1 in
            --ssl)
                use_ssl=true
                shift
                ;;
            --api)
                api_port=$2
                shift 2
                ;;
            *)
                if [ -z "$domain" ]; then
                    domain=$1
                elif [ -z "$backend" ]; then
                    backend=$1
                fi
                shift
                ;;
        esac
    done

    if [ -z "$domain" ] || [ -z "$backend" ]; then
        print_error "用法: $0 add <domain> <backend-url> [--ssl] [--api <port>]"
        print_info "範例: $0 add api.local http://localhost:3000"
        print_info "範例: $0 add api.local http://localhost:3000 --ssl"
        print_info "範例: $0 add api.local http://localhost:3000 --ssl --api 9228"
        exit 1
    fi

    # 檢查域名是否已存在
    if [ -f "$NGINX_SITES_AVAILABLE/$domain" ]; then
        print_warning "域名 $domain 已存在，是否要覆蓋? (y/N)"
        read -r response
        if [[ ! "$response" =~ ^[Yy]$ ]]; then
            print_info "取消操作"
            exit 0
        fi
    fi

    if [ "$use_ssl" = true ]; then
        print_info "新增服務 (SSL): $domain -> $backend"
        [ -n "$api_port" ] && print_info "API 代理: /api -> http://localhost:$api_port"
        
        # 檢查並安裝 mkcert
        check_and_install_mkcert
        
        # 生成 SSL 憑證
        generate_ssl_cert "$domain"
        
        # 生成 SSL 配置
        generate_nginx_ssl_config "$domain" "$backend" "$api_port"
    else
        print_info "新增服務: $domain -> $backend"
        [ -n "$api_port" ] && print_info "API 代理: /api -> http://localhost:$api_port"
        
        # 生成配置
        generate_nginx_config "$domain" "$backend" "$api_port"
    fi

    # 啟用站點
    if [ ! -L "$NGINX_SITES_ENABLED/$domain" ]; then
        sudo ln -sf "$NGINX_SITES_AVAILABLE/$domain" "$NGINX_SITES_ENABLED/$domain"
        print_success "站點已啟用"
    fi

    # 測試配置
    print_info "測試 nginx 配置..."
    if sudo nginx -t 2>&1 | grep -q "syntax is ok"; then
        print_success "配置測試通過"
    else
        print_error "配置測試失敗"
        sudo nginx -t
        exit 1
    fi

    # 重載 nginx
    print_info "重載 nginx..."
    sudo systemctl reload nginx
    print_success "nginx 已重載"

    # 加入域名列表
    if ! grep -qx "$domain" "$DOMAINS_FILE" 2>/dev/null; then
        echo "$domain" >> "$DOMAINS_FILE"
    fi

    # 更新 /etc/hosts
    if ! grep -q "$domain" /etc/hosts 2>/dev/null; then
        echo "127.0.0.1 $domain" | sudo tee -a /etc/hosts > /dev/null
        print_success "已將 $domain 加入 /etc/hosts"
    else
        print_info "$domain 已存在於 /etc/hosts"
    fi

    print_success "服務新增完成!"
    print_info "請在 Windows 執行 Update-WSLHosts.ps1 來更新 hosts 檔案"
    print_info "WSL IP: $(hostname -I | awk '{print $1}')"
}

# 刪除服務
remove_service() {
    local domain=$1

    if [ -z "$domain" ]; then
        print_error "用法: $0 remove <domain>"
        exit 1
    fi

    if [ ! -f "$NGINX_SITES_AVAILABLE/$domain" ]; then
        print_error "域名 $domain 不存在"
        exit 1
    fi

    print_info "刪除服務: $domain"

    # 停用站點
    if [ -L "$NGINX_SITES_ENABLED/$domain" ]; then
        sudo rm "$NGINX_SITES_ENABLED/$domain"
        print_success "站點已停用"
    fi

    # 刪除配置
    sudo rm "$NGINX_SITES_AVAILABLE/$domain"
    print_success "配置檔已刪除"

    # 從域名列表移除
    if [ -f "$DOMAINS_FILE" ]; then
        sed -i "/^$domain$/d" "$DOMAINS_FILE"
    fi

    # 從 /etc/hosts 移除
    if grep -q "$domain" /etc/hosts 2>/dev/null; then
        sudo sed -i "/[[:space:]]$domain$/d" /etc/hosts
        print_success "已從 /etc/hosts 移除 $domain"
    fi

    # 重載 nginx
    sudo systemctl reload nginx
    print_success "nginx 已重載"

    print_success "服務刪除完成!"
}

# 列出所有服務
list_services() {
    print_info "已配置的服務列表:"
    echo ""

    if [ ! -f "$DOMAINS_FILE" ] || [ ! -s "$DOMAINS_FILE" ]; then
        print_warning "目前沒有任何服務"
        return
    fi

    printf "%-30s %-40s %-10s\n" "域名" "後端服務" "狀態"
    printf "%-30s %-40s %-10s\n" "----" "--------" "----"

    while IFS= read -r domain; do
        if [ -f "$NGINX_SITES_AVAILABLE/$domain" ]; then
            backend=$(grep "proxy_pass" "$NGINX_SITES_AVAILABLE/$domain" | awk '{print $2}' | sed 's/;//')
            if [ -L "$NGINX_SITES_ENABLED/$domain" ]; then
                status="${GREEN}啟用${NC}"
            else
                status="${YELLOW}停用${NC}"
            fi
            printf "%-30s %-40s " "$domain" "$backend"
            echo -e "$status"
        fi
    done < "$DOMAINS_FILE"

    echo ""
    print_info "WSL IP: $(hostname -I | awk '{print $1}')"
}

# 顯示狀態
show_status() {
    print_info "Nginx 服務狀態:"
    echo ""
    systemctl status nginx --no-pager -l
    echo ""
    list_services
}

# 啟用服務
enable_service() {
    local domain=$1

    if [ -z "$domain" ]; then
        print_error "用法: $0 enable <domain>"
        exit 1
    fi

    if [ ! -f "$NGINX_SITES_AVAILABLE/$domain" ]; then
        print_error "域名 $domain 不存在"
        exit 1
    fi

    if [ -L "$NGINX_SITES_ENABLED/$domain" ]; then
        print_warning "域名 $domain 已經啟用"
        exit 0
    fi

    sudo ln -sf "$NGINX_SITES_AVAILABLE/$domain" "$NGINX_SITES_ENABLED/$domain"
    sudo systemctl reload nginx
    print_success "域名 $domain 已啟用"
}

# 停用服務
disable_service() {
    local domain=$1

    if [ -z "$domain" ]; then
        print_error "用法: $0 disable <domain>"
        exit 1
    fi

    if [ ! -L "$NGINX_SITES_ENABLED/$domain" ]; then
        print_warning "域名 $domain 已經停用"
        exit 0
    fi

    sudo rm "$NGINX_SITES_ENABLED/$domain"
    sudo systemctl reload nginx
    print_success "域名 $domain 已停用"
}

# 更新服務
update_service() {
    local domain=""
    local backend=""
    local api_port=""
    local use_ssl=false

    # 解析參數
    while [[ $# -gt 0 ]]; do
        case $1 in
            --ssl)
                use_ssl=true
                shift
                ;;
            --api)
                api_port=$2
                shift 2
                ;;
            *)
                if [ -z "$domain" ]; then
                    domain=$1
                elif [ -z "$backend" ]; then
                    backend=$1
                fi
                shift
                ;;
        esac
    done

    if [ -z "$domain" ]; then
        print_error "用法: $0 update <domain> [<backend-url>] [--ssl] [--api <port>]"
        print_info "範例: $0 update api.local http://localhost:3001"
        print_info "範例: $0 update api.local http://localhost:3001 --ssl"
        print_info "範例: $0 update api.local --api 9228"
        exit 1
    fi

    # 檢查域名是否存在
    if [ ! -f "$NGINX_SITES_AVAILABLE/$domain" ]; then
        print_error "域名 $domain 不存在，請使用 add 指令新增"
        exit 1
    fi

    # 讀取現有配置
    local current_backend=$(grep -m1 "proxy_pass" "$NGINX_SITES_AVAILABLE/$domain" | tail -1 | awk '{print $2}' | sed 's/;//')
    local current_api_port=$(grep "# API Port:" "$NGINX_SITES_AVAILABLE/$domain" | awk '{print $4}')
    local current_ssl=$(grep -q "ssl_certificate" "$NGINX_SITES_AVAILABLE/$domain" && echo true || echo false)
    
    # 如果沒有提供 backend，使用現有的
    if [ -z "$backend" ]; then
        backend=$current_backend
    fi
    
    # 如果沒有提供 --ssl 但現有配置有 SSL，保留 SSL
    if [ "$use_ssl" = false ] && [ "$current_ssl" = true ]; then
        use_ssl=true
    fi
    
    # 如果沒有提供 --api 但現有配置有 API，保留 API port
    if [ -z "$api_port" ] && [ "$current_api_port" != "none" ] && [ -n "$current_api_port" ]; then
        api_port=$current_api_port
    fi

    # 顯示配置變更
    print_info "目前配置: $domain -> $current_backend"
    [ "$current_api_port" != "none" ] && [ -n "$current_api_port" ] && print_info "目前 API: /api -> http://localhost:$current_api_port"
    print_info "更新為: $domain -> $backend"
    [ -n "$api_port" ] && print_info "API 代理: /api -> http://localhost:$api_port"

    if [ "$use_ssl" = true ]; then
        # 檢查並安裝 mkcert
        check_and_install_mkcert
        
        # 生成 SSL 憑證
        generate_ssl_cert "$domain"
        
        # 生成 SSL 配置
        generate_nginx_ssl_config "$domain" "$backend" "$api_port"
    else
        # 生成新配置
        generate_nginx_config "$domain" "$backend" "$api_port"
    fi

    # 測試配置
    print_info "測試 nginx 配置..."
    if sudo nginx -t 2>&1 | grep -q "syntax is ok"; then
        print_success "配置測試通過"
    else
        print_error "配置測試失敗"
        sudo nginx -t
        exit 1
    fi

    # 重載 nginx
    print_info "重載 nginx..."
    sudo systemctl reload nginx
    print_success "nginx 已重載"

    print_success "服務更新完成!"
}

# 顯示說明
show_help() {
    cat <<EOF
Nginx 多服務管理工具

用法:
    $0 <command> [arguments]

指令:
    add <domain> <backend> [--ssl] [--api <port>]
                                      新增反向代理服務
                                      範例: $0 add api.local http://localhost:3000
                                      範例: $0 add api.local http://localhost:3000 --ssl
                                      範例: $0 add api.local http://localhost:3000 --ssl --api 9228

    update <domain> [<backend>] [--ssl] [--api <port>]
                                      更新服務配置
                                      範例: $0 update api.local http://localhost:3001
                                      範例: $0 update api.local --api 9228
                                      範例: $0 update api.local http://localhost:3001 --ssl --api 9228

    remove <domain>                   刪除服務
                                      範例: $0 remove api.local

    list                      列出所有服務

    status                    顯示 nginx 和服務狀態

    enable <domain>           啟用服務

    disable <domain>          停用服務

    help                      顯示此說明

說明:
    - 首次執行會自動檢查並安裝 nginx
    - 新增服務後請在 Windows 執行 Update-WSLHosts.ps1 更新 hosts
    - 所有配置檔儲存在 /etc/nginx/sites-available/
    - 域名列表儲存在 $DOMAINS_FILE

EOF
}

# 主程式
main() {
    # 如果沒有參數，顯示說明
    if [ $# -eq 0 ]; then
        show_help
        exit 0
    fi

    local command=$1
    shift

    # 對於需要 nginx 的指令，先初始化環境
    case $command in
        add|update|remove|list|status|enable|disable)
            init_environment
            echo ""
            ;;
    esac

    # 執行指令
    case $command in
        add)
            add_service "$@"
            ;;
        update)
            update_service "$@"
            ;;
        remove)
            remove_service "$@"
            ;;
        list)
            list_services
            ;;
        status)
            show_status
            ;;
        enable)
            enable_service "$@"
            ;;
        disable)
            disable_service "$@"
            ;;
        help|--help|-h)
            show_help
            ;;
        *)
            print_error "未知指令: $command"
            echo ""
            show_help
            exit 1
            ;;
    esac
}

main "$@"
