# wstunnel 容器使用说明

本仓库提供 wstunnel 客户端和服务端容器。默认部署结构：

```text
客户端本地端口 -> wstunnel-client -> wss://域名 -> nginx TLS -> wstunnel-server -> 目标服务
```

服务端使用 restrictions 配置校验路径前缀、Basic 认证和目标白名单，版本固定为 `wstunnel v11.1.0`。

## 文件

| 用途 | 文件 |
|---|---|
| 客户端 Compose / 环境变量 | `compose.yaml` / `.env.example` |
| 服务端 Compose / 环境变量 | `compose.server.yaml` / `.env.server.example` |
| 服务端访问控制模板 | `server/restrictions.yaml.example` |
| nginx 配置模板 | `server/nginx/tunnel.example.com.conf` |

## 要求

- Linux 主机
- Docker Engine + Compose 插件，或 Podman + podman compose
- 域名、TLS 证书和主机 nginx

以下命令均在仓库根目录执行。

## 1. 部署服务端

复制访问控制配置：

```bash
cp server/restrictions.yaml.example server/restrictions.yaml
```

编辑 `server/restrictions.yaml`，至少修改：

1. `!PathPrefix`：与客户端 `WSTUNNEL_PATH_PREFIX` 一致
2. `!Authorization`：`Basic base64(user:password)`
3. `allow`：仅保留实际需要访问的目标地址、端口和 CIDR

生成 Base64 凭据：

```bash
printf '%s' 'wstunnel:change-me' | base64
```

客户端填写明文 `user:password`，服务端填写 Base64 结果。修改 restrictions 后会自动热加载。

复制服务端环境变量；端口无特殊需求时可直接使用默认值：

```bash
cp .env.server.example .env.server
```

启动服务端：

```bash
docker compose --env-file .env.server -f compose.server.yaml up -d --build
```

Podman 将 `docker compose` 替换为 `podman compose`。查看日志：

```bash
docker compose --env-file .env.server -f compose.server.yaml logs -f wstunnel-server
```

服务端默认只发布到 `127.0.0.1:55443`，由主机 nginx 对外提供 TLS。

## 2. 配置 nginx

TLS 由 nginx 终结，最小配置如下：

```nginx
server {
    listen 443 ssl;
    server_name tunnel.example.com;

    ssl_certificate     /etc/letsencrypt/live/tunnel.example.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/tunnel.example.com/privkey.pem;

    location /cdn-socket-stream/ {
        proxy_pass http://127.0.0.1:55443;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;

        proxy_read_timeout 1h;
        proxy_send_timeout 1h;
        proxy_buffering off;
    }
}
```

按实际环境修改 `server_name`、证书路径和 `location`。`location` 必须与客户端 `WSTUNNEL_PATH_PREFIX` 一致，末尾保留 `/`；服务端端口变化时同步修改 `proxy_pass`。

```bash
sudo nginx -t
sudo systemctl reload nginx
```

## 3. 部署客户端

```bash
cp .env.example .env
```

至少修改：

| 变量 | 说明 |
|---|---|
| `WSTUNNEL_SERVER` | 服务端地址，例如 `wss://tunnel.example.com` |
| `WSTUNNEL_PATH_PREFIX` | 与服务端 `!PathPrefix`、nginx location 一致 |
| `WSTUNNEL_HTTP_UPGRADE_CREDENTIALS` | 明文 `user:password` |
| `WSTUNNEL_BIND_IP` | 本地代理端口监听地址 |
| `WSTUNNEL_FORWARD_COUNT` | 转发规则数量 |
| `WSTUNNEL_FORWARD_<N>` | 第 N 条转发规则 |

启动客户端：

```bash
docker compose up -d --build
```

查看日志：

```bash
docker compose logs -f wstunnel-client
```

## 4. 修改转发

新增一条转发需要同时修改：

1. `.env` 中的 `WSTUNNEL_FORWARD_<N>` 和 `WSTUNNEL_FORWARD_COUNT`
2. `compose.yaml` 中对应的 `ports` 映射
3. `server/restrictions.yaml` 中的目标 `host`、`port` 和 `cidr`

重启客户端使环境变量生效：

```bash
docker compose up -d --force-recreate
```

## 5. 常用操作

```bash
# 客户端
docker compose restart wstunnel-client
docker compose down

# 服务端
docker compose --env-file .env.server -f compose.server.yaml restart wstunnel-server
docker compose --env-file .env.server -f compose.server.yaml down

# 检查端口
ss -lntp | grep 55443
```

## 6. 故障排查

| 现象 | 检查项 |
|---|---|
| nginx 返回 `400` | 路径前缀、Basic 认证、restrictions 是否一致 |
| nginx 返回 `502` | 服务端是否运行，`127.0.0.1:55443` 是否可访问 |
| 隧道连接成功但目标不可用 | 目标 `host`、`port`、`cidr` 是否在白名单中 |
| 本地端口无法连接 | `WSTUNNEL_BIND_IP`、Compose 端口映射、主机防火墙 |

## 7. 安全注意

- 服务端 `55443` 不要直接暴露到公网。
- 客户端代理端口不需要外部访问时，将 `WSTUNNEL_BIND_IP` 改为 `127.0.0.1`。
- Basic 凭据会出现在客户端环境变量和进程参数中，请限制主机访问权限。
- 不要提交真实的 `server/restrictions.yaml`，该文件已加入 `.gitignore`。
