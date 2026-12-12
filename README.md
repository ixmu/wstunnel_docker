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

容器使用 host 网络，端口由 wstunnel 直接监听在主机上，不再使用 `-p`/`ports` 映射。

## 要求

- Linux 主机
- Docker Engine + Compose 插件，或 Podman
- 域名、TLS 证书和主机 nginx

以下命令均在仓库根目录执行。

## 1. 拉取镜像

```bash
docker pull docker.io/xlousp/wstunnel:latest
podman pull docker.io/xlousp/wstunnel:latest
```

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
docker compose --env-file "$PWD/.env.server" -f compose.server.yaml pull
docker compose --env-file "$PWD/.env.server" -f compose.server.yaml up -d
```

Podman：

```bash
podman run -d \
  --name wstunnel-server \
  --restart=unless-stopped \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --tmpfs /tmp \
  --network host \
  --env-file "$PWD/.env.server" \
  -v "$PWD/server/restrictions.yaml:/etc/wstunnel/restrictions.yaml:ro,Z" \
  docker.io/xlousp/wstunnel:latest
```

查看日志：

```bash
docker compose --env-file "$PWD/.env.server" -f compose.server.yaml logs -f wstunnel-server
podman logs -f wstunnel-server
```

服务端默认直接监听 `127.0.0.1:55443`，由同一台主机上的 nginx 对外提供 TLS。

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
| `WSTUNNEL_FORWARD_COUNT` | 转发规则数量 |
| `WSTUNNEL_FORWARD_<N>` | 第 N 条转发规则 |

Docker Compose：

```bash
docker compose --env-file "$PWD/.env" pull
docker compose --env-file "$PWD/.env" up -d
```

Podman：

```bash
podman run -d \
  --name wstunnel-client \
  --restart=unless-stopped \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --network host \
  --env-file "$PWD/.env" \
  docker.io/xlousp/wstunnel:latest
```

客户端使用 host 网络后，`WSTUNNEL_FORWARD_<N>` 中的监听地址就是主机监听地址。仅需要本机访问时，将 `0.0.0.0` 改为 `127.0.0.1`。查看日志：

```bash
docker compose --env-file "$PWD/.env" logs -f wstunnel-client
podman logs -f wstunnel-client
```

同一台主机需要同时运行客户端和服务端时，直接使用同一镜像启动两个容器即可。

## 5. 修改转发

新增一条转发需要同时修改：

1. `.env` 中的 `WSTUNNEL_FORWARD_<N>` 和 `WSTUNNEL_FORWARD_COUNT`
2. `server/restrictions.yaml` 中的目标 `host`、`port` 和 `cidr`

重建客户端容器使环境变量生效：

```bash
docker compose --env-file "$PWD/.env" up -d --force-recreate
podman rm -f wstunnel-client
```

使用 Podman 时，重新执行前面的 `podman run` 命令。

## 6. 常用操作

Docker Compose：

```bash
# 客户端
docker compose --env-file "$PWD/.env" restart wstunnel-client
docker compose --env-file "$PWD/.env" down

# 服务端
docker compose --env-file "$PWD/.env.server" -f compose.server.yaml restart wstunnel-server
docker compose --env-file "$PWD/.env.server" -f compose.server.yaml down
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
| 本地端口无法连接 | `WSTUNNEL_FORWARD_<N>` 的监听地址和端口、主机防火墙、端口占用 |

## 8. 安全注意

- 服务端 `55443` 不要直接暴露到公网。
- 客户端代理端口不需要外部访问时，将 `WSTUNNEL_FORWARD_<N>` 的监听地址改为 `127.0.0.1`。
- Basic 凭据会出现在客户端环境变量和进程参数中，请限制主机访问权限。
- 不要提交真实的 `server/restrictions.yaml`，该文件已加入 `.gitignore`。
