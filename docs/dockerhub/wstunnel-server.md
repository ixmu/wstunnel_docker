# wstunnel-server

wstunnel 服务端容器。默认监听 `ws://0.0.0.0:55443`，由主机 nginx 终止 TLS 并反向代理 WebSocket 流量。CI 构建时会自动检测并采用 [erebe/wstunnel](https://github.com/erebe/wstunnel) 的最新 Release 版本，同时生成 `latest`、版本号和 `sha-*` 镜像标签。

支持 `linux/amd64` 和 `linux/arm64`。

## 拉取镜像

```bash
docker pull <username>/wstunnel-server:latest
podman pull <username>/wstunnel-server:latest
```

将 `<username>` 替换为 Docker Hub 用户名。

## 准备 restrictions 配置

容器必须挂载可读的 restrictions 文件。最小配置需要约束三个部分：

- `!PathPrefix`：与客户端 `WSTUNNEL_PATH_PREFIX` 和 nginx location 一致
- `!Authorization`：`Basic base64(user:password)`
- `allow`：仅放行实际需要的目标主机、端口和 CIDR

生成 Basic 凭据：

```bash
printf '%s' 'wstunnel:change-me' | base64
```

客户端使用明文 `wstunnel:change-me`，服务端 restrictions 文件使用 Base64 结果。完整示例见源码仓库中的 `server/restrictions.yaml.example`。修改配置文件后会自动热加载。

## 运行

```bash
docker run -d \
  --name wstunnel-server \
  --restart=unless-stopped \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --tmpfs /tmp \
  -e WSTUNNEL_SERVER_LISTEN=ws://0.0.0.0:55443 \
  -e WSTUNNEL_RESTRICT_CONFIG=/etc/wstunnel/restrictions.yaml \
  -v "$PWD/restrictions.yaml:/etc/wstunnel/restrictions.yaml:ro" \
  -p 127.0.0.1:55443:55443 \
  <username>/wstunnel-server:latest
```

```bash
podman run -d \
  --name wstunnel-server \
  --restart=unless-stopped \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --tmpfs /tmp \
  -e WSTUNNEL_SERVER_LISTEN=ws://0.0.0.0:55443 \
  -e WSTUNNEL_RESTRICT_CONFIG=/etc/wstunnel/restrictions.yaml \
  -v "$PWD/restrictions.yaml:/etc/wstunnel/restrictions.yaml:ro,Z" \
  -p 127.0.0.1:55443:55443 \
  <username>/wstunnel-server:latest
```

服务端默认只发布到 `127.0.0.1:55443`。由主机 nginx 对外提供 TLS。

## 最小 nginx 配置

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

## 可选环境变量

| 环境变量 | 说明 |
|---|---|
| `WSTUNNEL_SERVER_LISTEN` | 监听地址，默认 `ws://0.0.0.0:55443` |
| `WSTUNNEL_RESTRICT_CONFIG` | restrictions 文件路径 |
| `WSTUNNEL_SERVER_TLS_CERTIFICATE` | 由容器直接提供 TLS 时使用的证书路径 |
| `WSTUNNEL_SERVER_TLS_PRIVATE_KEY` | 对应私钥路径 |
| `RUST_LOG` | 日志级别，默认 `INFO` |

## 安全说明

- 不要将 `55443` 直接暴露到公网，应由 nginx 提供 HTTPS/WSS。
- restrictions 默认拒绝，只放行必要的目标主机、端口和 CIDR。
- 不要将包含真实凭据的 restrictions 文件提交到 Git。

## 源码

[ixmu/wstunnel_docker](https://github.com/ixmu/wstunnel_docker)
