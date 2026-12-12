# wstunnel

单镜像 wstunnel 容器，通过 `WSTUNNEL_MODE` 选择客户端或服务端模式：

- `WSTUNNEL_MODE=client`：本地端口转发
- `WSTUNNEL_MODE=server`：接收 WebSocket 隧道并按 restrictions 授权

CI 构建时自动检测并采用 [erebe/wstunnel](https://github.com/erebe/wstunnel) 的最新 Release 版本，同时生成 `latest`、上游版本号和 `sha-*` 镜像标签。支持 `linux/amd64` 和 `linux/arm64`。

## 拉取镜像

```bash
docker pull docker.io/xlousp/wstunnel:latest
podman pull docker.io/xlousp/wstunnel:latest
```

## 客户端模式

```dotenv
WSTUNNEL_MODE=client
WSTUNNEL_SERVER=wss://tunnel.example.com
WSTUNNEL_PATH_PREFIX=cdn-socket-stream
WSTUNNEL_HTTP_UPGRADE_CREDENTIALS=wstunnel:change-me
WSTUNNEL_TLS_VERIFY_CERTIFICATE=true
WSTUNNEL_FORWARD_COUNT=1
WSTUNNEL_FORWARD_1=tcp://0.0.0.0:8080:target.example.com:80
```

```bash
docker run -d \
  --name wstunnel-client \
  --restart=unless-stopped \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --network host \
  --env-file "$PWD/.env.client" \
  docker.io/xlousp/wstunnel:latest
```

```bash
podman run -d \
  --name wstunnel-client \
  --restart=unless-stopped \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --network host \
  --env-file "$PWD/.env.client" \
  docker.io/xlousp/wstunnel:latest
```

容器使用 host 网络，`WSTUNNEL_FORWARD_<N>` 中的监听地址和端口直接作用于主机，不需要 `-p`/`--publish`。

客户端常用变量：

| 变量 | 说明 |
|---|---|
| `WSTUNNEL_SERVER` | 服务端地址，例如 `wss://tunnel.example.com` |
| `WSTUNNEL_PATH_PREFIX` | nginx location 和服务端 `!PathPrefix` 使用的路径前缀 |
| `WSTUNNEL_HTTP_UPGRADE_CREDENTIALS` | 服务端要求的明文 `user:password` |
| `WSTUNNEL_FORWARD_COUNT` | 转发规则数量 |
| `WSTUNNEL_FORWARD_<N>` | `tcp://本地监听地址:本地端口:目标主机:目标端口` |

## 服务端模式

服务端必须挂载 restrictions 文件。最小配置需要约束：

- `!PathPrefix`：与客户端 `WSTUNNEL_PATH_PREFIX` 和 nginx location 一致
- `!Authorization`：`Basic base64(user:password)`
- `allow`：仅放行需要的目标主机、端口和 CIDR

生成 Basic 凭据：

```bash
printf '%s' 'wstunnel:change-me' | base64
```

客户端使用明文 `wstunnel:change-me`，服务端 restrictions 文件使用 Base64 结果。完整示例见源码仓库中的 `server/restrictions.yaml.example`。

```dotenv
WSTUNNEL_MODE=server
WSTUNNEL_SERVER_LISTEN=ws://127.0.0.1:55443
WSTUNNEL_RESTRICT_CONFIG=/etc/wstunnel/restrictions.yaml
```

```bash
docker run -d \
  --name wstunnel-server \
  --restart=unless-stopped \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --tmpfs /tmp \
  --network host \
  --env-file "$PWD/.env.server" \
  -v "$PWD/restrictions.yaml:/etc/wstunnel/restrictions.yaml:ro" \
  docker.io/xlousp/wstunnel:latest
```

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
  -v "$PWD/restrictions.yaml:/etc/wstunnel/restrictions.yaml:ro,Z" \
  docker.io/xlousp/wstunnel:latest
```

服务端使用 host 网络并监听 `127.0.0.1:55443`，仅供同一台主机上的 nginx 访问。

### 最小 nginx 配置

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

`location` 必须与客户端路径前缀一致，并保留末尾 `/`。

## 安全说明

- 服务端 `55443` 不要直接暴露到公网，应由 nginx 提供 HTTPS/WSS。
- 客户端代理端口不需要外部访问时，将 `WSTUNNEL_FORWARD_<N>` 的监听地址改为 `127.0.0.1`。
- Basic 凭据会出现在容器环境变量和进程参数中，请限制主机访问权限。
- 不要将包含真实凭据的 restrictions 文件提交到 Git。

## 源码

[ixmu/wstunnel_docker](https://github.com/ixmu/wstunnel_docker)
