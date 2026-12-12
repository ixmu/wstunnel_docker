# wstunnel

统一 wstunnel 容器，通过 `WSTUNNEL_MODE` 选择运行模式：

- `WSTUNNEL_MODE=client`：客户端端口转发
- `WSTUNNEL_MODE=server`：服务端接收隧道并按 restrictions 授权

镜像名称：`docker.io/xlousp/wstunnel:latest`

CI 自动检测 [erebe/wstunnel](https://github.com/erebe/wstunnel) 最新 Release 版本，构建 `linux/amd64` 和 `linux/arm64` 镜像。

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
  --env-file "$PWD/.env.client" \
  -p 127.0.0.1:8080:8080 \
  docker.io/xlousp/wstunnel:latest
```

```bash
podman run -d \
  --name wstunnel-client \
  --restart=unless-stopped \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --env-file "$PWD/.env.client" \
  -p 127.0.0.1:8080:8080 \
  docker.io/xlousp/wstunnel:latest
```

每条 `WSTUNNEL_FORWARD_<N>` 的本地端口都需要对应的 `-p` 映射。容器内转发地址保持 `0.0.0.0`；Docker/Podman 直接通过 `-p` 的主机地址控制对外监听。使用 Compose 时可用 `WSTUNNEL_BIND_IP` 统一设置。

## 服务端模式

服务端必须挂载 restrictions 文件，至少配置：

- `!PathPrefix`：与客户端 `WSTUNNEL_PATH_PREFIX` 一致
- `!Authorization`：`Basic base64(user:password)`
- `allow`：仅放行需要的目标主机、端口和 CIDR

生成 Base64 凭据：

```bash
printf '%s' 'wstunnel:change-me' | base64
```

```dotenv
WSTUNNEL_MODE=server
WSTUNNEL_SERVER_LISTEN=ws://0.0.0.0:55443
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
  --env-file "$PWD/.env.server" \
  -v "$PWD/restrictions.yaml:/etc/wstunnel/restrictions.yaml:ro" \
  -p 127.0.0.1:55443:55443 \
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
  --env-file "$PWD/.env.server" \
  -v "$PWD/restrictions.yaml:/etc/wstunnel/restrictions.yaml:ro,Z" \
  -p 127.0.0.1:55443:55443 \
  docker.io/xlousp/wstunnel:latest
```

服务端容器监听 `0.0.0.0:55443`，默认仅发布到主机 `127.0.0.1:55443`。

## nginx 配置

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

`location` 必须与客户端 `WSTUNNEL_PATH_PREFIX` 一致，并保留末尾 `/`。

## 安全提示

- 服务端 `55443` 默认只发布到 `127.0.0.1`，不要直接暴露到公网。
- 客户端端口不需要公网访问时，将 `-p` 的主机地址（Compose 为 `WSTUNNEL_BIND_IP`）改为 `127.0.0.1`。
- Basic 凭据会出现在容器环境变量和进程参数中，请限制主机访问权限。
- 不要提交包含真实凭据的 restrictions 文件。

## 源码

[ixmu/wstunnel_docker](https://github.com/ixmu/wstunnel_docker)
