# wstunnel-client

wstunnel 客户端容器。通过环境变量配置远程服务端、路径前缀、Basic 认证和一条或多条端口转发规则。CI 构建时会自动检测并采用 [erebe/wstunnel](https://github.com/erebe/wstunnel) 的最新 Release 版本，同时生成 `latest`、版本号和 `sha-*` 镜像标签。

支持 `linux/amd64` 和 `linux/arm64`。

## 拉取镜像

```bash
docker pull <username>/wstunnel-client:latest
podman pull <username>/wstunnel-client:latest
```

将 `<username>` 替换为 Docker Hub 用户名。

## 必要配置

| 环境变量 | 说明 |
|---|---|
| `WSTUNNEL_SERVER` | 服务端地址，例如 `wss://tunnel.example.com` |
| `WSTUNNEL_PATH_PREFIX` | nginx location 和服务端 `!PathPrefix` 使用的路径前缀 |
| `WSTUNNEL_HTTP_UPGRADE_CREDENTIALS` | 服务端要求的明文 `user:password` |
| `WSTUNNEL_FORWARD_COUNT` | 转发规则数量 |
| `WSTUNNEL_FORWARD_<N>` | 第 N 条规则，格式为 `tcp://本地监听地址:本地端口:目标主机:目标端口` |

可选变量包括 `WSTUNNEL_TLS_VERIFY_CERTIFICATE`、`WSTUNNEL_TLS_SNI_OVERRIDE`、`WSTUNNEL_WEBSOCKET_PING_FREQUENCY`、`WSTUNNEL_DNS_RESOLVER_PREFER_IPV4`、`WSTUNNEL_TLS_CERTIFICATE` 和 `WSTUNNEL_TLS_PRIVATE_KEY`。

## 运行

创建 `.env` 后运行。容器内监听 `0.0.0.0:8080`，并映射到本机 `127.0.0.1:8080`：

```dotenv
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
  --env-file .env \
  -p 127.0.0.1:8080:8080 \
  <username>/wstunnel-client:latest
```

```bash
podman run -d \
  --name wstunnel-client \
  --restart=unless-stopped \
  --read-only \
  --cap-drop=ALL \
  --security-opt=no-new-privileges \
  --env-file .env \
  -p 127.0.0.1:8080:8080 \
  <username>/wstunnel-client:latest
```

每条 `WSTUNNEL_FORWARD_<N>` 的本地端口都需要对应的 `-p`/`--publish` 映射。修改 `.env` 后删除并重新创建容器。

查看日志：

```bash
docker logs -f wstunnel-client
podman logs -f wstunnel-client
```

## 安全说明

- 客户端代理端口不需要被外部访问时，只绑定到 `127.0.0.1`。
- Basic 凭据会出现在容器环境变量和进程参数中，请限制主机访问权限。
- 使用 mTLS 时，将证书和私钥以只读方式挂载到容器，再设置对应的 `WSTUNNEL_TLS_*` 路径。

## 源码

[ixmu/wstunnel_docker](https://github.com/ixmu/wstunnel_docker)
