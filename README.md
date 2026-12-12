# wstunnel 容器使用说明

本仓库提供一个统一镜像 `docker.io/xlousp/wstunnel:latest`，通过 `WSTUNNEL_MODE` 选择客户端或服务端：

```text
WSTUNNEL_MODE=client  -> 客户端
WSTUNNEL_MODE=server  -> 服务端
```

默认部署结构：

```text
客户端本地端口 -> wstunnel(client) -> wss://域名 -> nginx TLS -> wstunnel(server) -> 目标服务
```

构建时自动检测 [erebe/wstunnel](https://github.com/erebe/wstunnel) 最新 Release 版本，不固定版本号。

## 文件说明

| 文件 | 用途 |
|---|---|
| `.env.client.example` | 客户端环境变量模板 |
| `.env.server.example` | 服务端环境变量模板 |
| `compose.client.yaml` | 客户端 Docker Compose 配置 |
| `compose.server.yaml` | 服务端 Docker Compose 配置 |
| `server/restrictions.yaml.example` | 服务端访问控制示例 |

以下命令均在仓库根目录执行，环境文件使用绝对路径。

## 拉取镜像

```bash
docker pull docker.io/xlousp/wstunnel:latest
podman pull docker.io/xlousp/wstunnel:latest
```

## 部署服务端

创建访问控制配置：

```bash
cp server/restrictions.yaml.example server/restrictions.yaml
```

至少修改 `server/restrictions.yaml` 中的以下字段：

| 字段 | 说明 |
|---|---|
| `!PathPrefix` | 与客户端 `WSTUNNEL_PATH_PREFIX` 和 nginx location 一致 |
| `!Authorization` | `Basic base64(user:password)` |
| `allow` | 仅保留需要访问的目标主机、端口和 CIDR |

生成 Base64 凭据：

```bash
printf '%s' 'wstunnel:change-me' | base64
```

客户端填写明文 `user:password`，服务端填写 Base64 结果。

创建服务端环境文件：

```bash
cp .env.server.example .env.server
```

Docker Compose：

```bash
docker compose --env-file "$PWD/.env.server" -f compose.server.yaml pull
docker compose --env-file "$PWD/.env.server" -f compose.server.yaml up -d
```

Docker：

```bash
docker run -d \
  --name wstunnel-server \
  --restart=unless-stopped \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --tmpfs /tmp \
  --env-file "$PWD/.env.server" \
  -v "$PWD/server/restrictions.yaml:/etc/wstunnel/restrictions.yaml:ro" \
  -p 127.0.0.1:55443:55443 \
  docker.io/xlousp/wstunnel:latest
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
  --env-file "$PWD/.env.server" \
  -v "$PWD/server/restrictions.yaml:/etc/wstunnel/restrictions.yaml:ro,Z" \
  -p 127.0.0.1:55443:55443 \
  docker.io/xlousp/wstunnel:latest
```

服务端容器监听 `0.0.0.0:55443`，默认仅发布到主机 `127.0.0.1:55443`，供主机 nginx 访问。

## nginx 配置

在已有的 HTTPS `server` 配置中加入以下字段：

```nginx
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
```

`location` 必须与客户端 `WSTUNNEL_PATH_PREFIX` 和 nginx location 一致，并保留末尾 `/`。

## 部署客户端

创建客户端环境文件：

```bash
cp .env.client.example .env.client
```

至少修改：

| 变量 | 说明 |
|---|---|
| `WSTUNNEL_SERVER` | 服务端地址，例如 `wss://tunnel.example.com` |
| `WSTUNNEL_PATH_PREFIX` | 与服务端 `!PathPrefix`、nginx location 一致 |
| `WSTUNNEL_HTTP_UPGRADE_CREDENTIALS` | 明文 `user:password` |
| `WSTUNNEL_BIND_IP` | Compose 发布端口时使用的主机地址 |
| `WSTUNNEL_FORWARD_COUNT` | 转发规则数量 |
| `WSTUNNEL_FORWARD_<N>` | 第 N 条转发规则 |

Docker Compose：

```bash
docker compose --env-file "$PWD/.env.client" -f compose.client.yaml pull
docker compose --env-file "$PWD/.env.client" -f compose.client.yaml up -d
```

Docker：

```bash
docker run -d \
  --name wstunnel-client \
  --restart=unless-stopped \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --env-file "$PWD/.env.client" \
  -p 0.0.0.0:2223:2223 \
  -p 0.0.0.0:10001:10001 \
  -p 0.0.0.0:10000:10000 \
  -p 0.0.0.0:8101:8101 \
  -p 0.0.0.0:5002:5002 \
  -p 0.0.0.0:55689:55689 \
  docker.io/xlousp/wstunnel:latest
```

Podman：

```bash
podman run -d \
  --name wstunnel-client \
  --restart=unless-stopped \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --env-file "$PWD/.env.client" \
  -p 0.0.0.0:2223:2223 \
  -p 0.0.0.0:10001:10001 \
  -p 0.0.0.0:10000:10000 \
  -p 0.0.0.0:8101:8101 \
  -p 0.0.0.0:5002:5002 \
  -p 0.0.0.0:55689:55689 \
  docker.io/xlousp/wstunnel:latest
```

每条 `WSTUNNEL_FORWARD_<N>` 的本地端口都需要对应的 `-p` 映射。若 `WSTUNNEL_BIND_IP` 改为 `127.0.0.1`，请同步替换命令中的 `0.0.0.0`。

## 修改转发规则

新增或修改转发需要同步调整：

1. `.env.client` 中的 `WSTUNNEL_FORWARD_<N>` 和 `WSTUNNEL_FORWARD_COUNT`
2. `compose.client.yaml` 的 `ports`，或 `docker run`/`podman run` 的 `-p` 参数
3. `server/restrictions.yaml` 中的目标 `host`、`port` 和 `cidr`

重建客户端容器：

```bash
docker compose --env-file "$PWD/.env.client" -f compose.client.yaml up -d --force-recreate
podman rm -f wstunnel-client
```

使用 Podman 时，重新执行前面的 `podman run` 命令。

## 常用操作

```bash
# 客户端
docker compose --env-file "$PWD/.env.client" -f compose.client.yaml restart wstunnel-client
docker compose --env-file "$PWD/.env.client" -f compose.client.yaml logs -f wstunnel-client
docker compose --env-file "$PWD/.env.client" -f compose.client.yaml down

# 服务端
docker compose --env-file "$PWD/.env.server" -f compose.server.yaml restart wstunnel-server
docker compose --env-file "$PWD/.env.server" -f compose.server.yaml logs -f wstunnel-server
docker compose --env-file "$PWD/.env.server" -f compose.server.yaml down

# Podman 日志
podman logs -f wstunnel-client
podman logs -f wstunnel-server
```

## 故障排查

| 现象 | 检查项 |
|---|---|
| 提示 `WSTUNNEL_MODE must be client or server` | 环境文件中的 `WSTUNNEL_MODE` |
| nginx 返回 `400` | 路径前缀、Basic 认证、restrictions 是否一致 |
| nginx 返回 `502` | 服务端容器是否运行，`127.0.0.1:55443` 是否可访问 |
| 隧道连接成功但目标不可用 | 目标 `host`、`port`、`cidr` 是否在白名单中 |
| 本地端口无法连接 | `WSTUNNEL_BIND_IP`、端口映射、主机防火墙和端口占用 |

## 安全提示

- 服务端 `55443` 默认只发布到 `127.0.0.1`，不要改为公网监听。
- 客户端端口不需要公网访问时，将 `WSTUNNEL_BIND_IP` 改为 `127.0.0.1`。
- Basic 凭据会出现在客户端环境变量和进程参数中，请限制主机访问权限。
- 不要提交真实的 `.env.client`、`.env.server` 或 `server/restrictions.yaml`。
