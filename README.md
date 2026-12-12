# wstunnel 单镜像使用说明

本仓库提供一个统一的 wstunnel 容器镜像，通过 `WSTUNNEL_MODE` 选择运行模式：

```text
WSTUNNEL_MODE=client  -> 客户端
WSTUNNEL_MODE=server  -> 服务端
```

默认部署结构：

```text
客户端本地端口 -> wstunnel(client) -> wss://域名 -> nginx TLS -> wstunnel(server) -> 目标服务
```

客户端和服务端使用同一个镜像。服务端通过 restrictions 配置校验路径前缀、Basic 认证和目标白名单。构建时自动查询并采用上游最新 Release 版本。

## 文件

| 用途 | 文件 |
|---|---|
| 客户端 Compose / 环境变量 | `compose.yaml` / `.env.example` |
| 服务端 Compose / 环境变量 | `compose.server.yaml` / `.env.server.example` |
| 统一镜像入口 | `scripts/wstunnel-container-entrypoint.sh` |
| 服务端访问控制模板 | `server/restrictions.yaml.example` |
| nginx 配置模板 | `server/nginx/tunnel.example.com.conf` |

## 要求

- Linux 主机
- Docker Engine + Compose 插件，或 Podman
- `curl`，用于构建时查询上游最新版本
- 域名、TLS 证书和主机 nginx

以下命令均在仓库根目录执行。

## 1. 获取镜像

从 Docker Hub 拉取：

```bash
docker pull <username>/wstunnel:latest
podman pull <username>/wstunnel:latest
```

将 `<username>` 替换为 Docker Hub 用户名。

后续 Podman 命令默认使用本地构建的 `wstunnel:$WSTUNNEL_VERSION`；如果直接使用 Docker Hub 镜像，将命令末尾的镜像名替换为 `<username>/wstunnel:latest`。

使用 Podman 本地构建统一镜像：

```bash
WSTUNNEL_VERSION="$(./scripts/resolve-wstunnel-version.sh)"

podman build --pull=missing \
  --build-arg WSTUNNEL_VERSION="$WSTUNNEL_VERSION" \
  -t "wstunnel:$WSTUNNEL_VERSION" .
```

Docker Compose 会在后续启动命令中自动构建同一个镜像。

## 2. 部署服务端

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

复制服务端环境变量；文件中的 `WSTUNNEL_MODE=server` 用于选择服务端入口：

```bash
cp .env.server.example .env.server
```

Docker Compose：

```bash
WSTUNNEL_VERSION="$(./scripts/resolve-wstunnel-version.sh)" \
  docker compose --env-file .env.server -f compose.server.yaml up -d --build
```

Podman：

```bash
WSTUNNEL_VERSION="$(./scripts/resolve-wstunnel-version.sh)"

podman run -d \
  --name wstunnel-server \
  --restart=unless-stopped \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --tmpfs /tmp \
  --env-file .env.server \
  -v "$PWD/server/restrictions.yaml:/etc/wstunnel/restrictions.yaml:ro,Z" \
  -p 127.0.0.1:55443:55443 \
  "wstunnel:$WSTUNNEL_VERSION"
```

查看日志：

```bash
docker compose --env-file .env.server -f compose.server.yaml logs -f wstunnel-server
podman logs -f wstunnel-server
```

服务端默认只发布到 `127.0.0.1:55443`，由主机 nginx 对外提供 TLS。

## 3. 配置 nginx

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

## 4. 部署客户端

```bash
cp .env.example .env
```

至少修改：

| 变量 | 说明 |
|---|---|
| `WSTUNNEL_MODE` | 必须为 `client` |
| `WSTUNNEL_SERVER` | 服务端地址，例如 `wss://tunnel.example.com` |
| `WSTUNNEL_PATH_PREFIX` | 与服务端 `!PathPrefix`、nginx location 一致 |
| `WSTUNNEL_HTTP_UPGRADE_CREDENTIALS` | 明文 `user:password` |
| `WSTUNNEL_BIND_IP` | 本地代理端口监听地址 |
| `WSTUNNEL_FORWARD_COUNT` | 转发规则数量 |
| `WSTUNNEL_FORWARD_<N>` | 第 N 条转发规则 |

Docker Compose：

```bash
WSTUNNEL_VERSION="$(./scripts/resolve-wstunnel-version.sh)" \
  docker compose up -d --build
```

Podman：

```bash
WSTUNNEL_VERSION="$(./scripts/resolve-wstunnel-version.sh)"

podman run -d \
  --name wstunnel-client \
  --restart=unless-stopped \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --env-file .env \
  -p 0.0.0.0:2223:2223 \
  -p 0.0.0.0:10001:10001 \
  -p 0.0.0.0:10000:10000 \
  -p 0.0.0.0:8101:8101 \
  -p 0.0.0.0:5002:5002 \
  -p 0.0.0.0:55689:55689 \
  "wstunnel:$WSTUNNEL_VERSION"
```

如修改了 `WSTUNNEL_BIND_IP`，同步替换 `podman run -p` 中的 `0.0.0.0`。查看日志：

```bash
docker compose logs -f wstunnel-client
podman logs -f wstunnel-client
```

同一台主机需要同时运行客户端和服务端时，直接使用同一镜像启动两个容器即可。

## 5. 修改转发

新增一条转发需要同时修改：

1. `.env` 中的 `WSTUNNEL_FORWARD_<N>` 和 `WSTUNNEL_FORWARD_COUNT`
2. `compose.yaml` 的 `ports`，或 `podman run -p` 中的端口映射
3. `server/restrictions.yaml` 中的目标 `host`、`port` 和 `cidr`

重建客户端容器使环境变量生效：

```bash
docker compose up -d --force-recreate
podman rm -f wstunnel-client
```

使用 Podman 时，重新执行前面的 `podman run` 命令。

## 6. 常用操作

Docker Compose：

```bash
# 客户端
docker compose restart wstunnel-client
docker compose down

# 服务端
docker compose --env-file .env.server -f compose.server.yaml restart wstunnel-server
docker compose --env-file .env.server -f compose.server.yaml down
```

Podman：

```bash
# 客户端
podman restart wstunnel-client
podman stop wstunnel-client
podman rm wstunnel-client

# 服务端
podman restart wstunnel-server
podman stop wstunnel-server
podman rm wstunnel-server

# 检查端口
ss -lntp | grep -E '55443|2223|10001|10000|8101|5002|55689'
```

## 7. 故障排查

| 现象 | 检查项 |
|---|---|
| 容器提示 `WSTUNNEL_MODE must be client or server` | 环境文件是否设置正确的 `WSTUNNEL_MODE` |
| nginx 返回 `400` | 路径前缀、Basic 认证、restrictions 是否一致 |
| nginx 返回 `502` | 服务端是否运行，`127.0.0.1:55443` 是否可访问 |
| 隧道连接成功但目标不可用 | 目标 `host`、`port`、`cidr` 是否在白名单中 |
| 本地端口无法连接 | `WSTUNNEL_BIND_IP`、Compose 或 Podman 端口映射、主机防火墙 |

## 8. 安全注意

- 服务端 `55443` 不要直接暴露到公网。
- 客户端代理端口不需要外部访问时，将 `WSTUNNEL_BIND_IP` 改为 `127.0.0.1`。
- Basic 凭据会出现在客户端环境变量和进程参数中，请限制主机访问权限。
- 不要提交真实的 `server/restrictions.yaml`，该文件已加入 `.gitignore`。
