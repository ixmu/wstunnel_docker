# wstunnel 客户端容器

参考 `ixmu/Note` 的 `container-wstunnel-client.service`，把 Podman `run` 参数整理成可复用的标准 Docker/Podman 镜像与 Compose 配置。

- 基于上游固定版本 `ghcr.io/erebe/wstunnel:v11.1.0` 构建。
- 保留参考配置中的路径前缀、Basic 认证、TLS 校验和 6 条 TCP 转发。
- 默认以 bridge 网络 + 明确端口映射运行，不依赖 Linux `--network host`。
- 凭据通过 `.env` 注入，`.env` 已加入 `.gitignore`。
- 容器只读根文件系统、移除全部 capability，并启用 `no-new-privileges`。

## 标准构建与启动

```bash
cp .env.example .env
# 编辑 .env，至少替换 WSTUNNEL_SERVER 和 WSTUNNEL_HTTP_UPGRADE_CREDENTIALS
docker compose up -d --build
```

使用 Podman 时：

```bash
podman build --build-arg WSTUNNEL_VERSION=v11.1.0 -t wstunnel-client:v11.1.0 .
podman compose up -d
```

也可以直接使用 Makefile：

```bash
make build CONTAINER_ENGINE=docker
make up CONTAINER_ENGINE=docker
```

检查状态与日志：

```bash
docker compose ps
docker compose logs -f wstunnel-client
```

## 与参考 unit 的对应关系

| 参考 unit | 本容器 |
|---|---|
| `ghcr.io/erebe/wstunnel:latest` | 固定版本 `v11.1.0`，可通过 `WSTUNNEL_VERSION` 覆盖 |
| `-P cdn-socket-stream` | `WSTUNNEL_PATH_PREFIX` |
| `--http-upgrade-credentials 'wstunnel:...'` | `WSTUNNEL_HTTP_UPGRADE_CREDENTIALS` |
| `--tls-verify-certificate` | `WSTUNNEL_TLS_VERIFY_CERTIFICATE=true` |
| 6 个 `-L tcp://...` | `WSTUNNEL_FORWARD_1..6` |
| `wss://tunnel.example.com` | `WSTUNNEL_SERVER` |
| `--network host` | Compose `ports`，监听地址由 `WSTUNNEL_BIND_IP` 控制 |
| `Restart=always`, `RestartSec=5` | `restart: unless-stopped` |

## 可选配置

### 私有 CA

把 CA 挂载进容器并设置 OpenSSL 信任文件：

```yaml
services:
  wstunnel-client:
    volumes:
      - /etc/wstunnel/ca.pem:/etc/ssl/certs/wstunnel-ca.pem:ro
    environment:
      SSL_CERT_FILE: /etc/ssl/certs/wstunnel-ca.pem
```

可写入 `compose.override.yaml`，再执行 `docker compose up -d`。

### mTLS

在 `compose.override.yaml` 中挂载证书文件，并设置：

```dotenv
WSTUNNEL_TLS_CERTIFICATE=/etc/wstunnel/client.crt
WSTUNNEL_TLS_PRIVATE_KEY=/etc/wstunnel/client.key
```

### 空闲重连与 IPv4 优先

```dotenv
WSTUNNEL_WEBSOCKET_PING_FREQUENCY=15s
WSTUNNEL_DNS_RESOLVER_PREFER_IPV4=true
```

## 扩展转发

参考 unit 的端口已固定映射。增加转发时，同时设置 `WSTUNNEL_FORWARD_COUNT`、新增 `WSTUNNEL_FORWARD_<N>`，并增加对应的 Compose 端口映射。例如：

```dotenv
WSTUNNEL_FORWARD_COUNT=7
WSTUNNEL_FORWARD_7=tcp://0.0.0.0:8443:example.com:443
```

```yaml
services:
  wstunnel-client:
    ports:
      - "${WSTUNNEL_BIND_IP:-0.0.0.0}:8443:8443"
```

## 安全注意

这 6 个本地端口是开放代理入口。默认 `WSTUNNEL_BIND_IP=0.0.0.0` 与参考 unit 保持一致；若无需对外提供，改成 `127.0.0.1`，并由主机防火墙限制来源网段。Basic 凭据会同时出现在容器环境和 wstunnel 进程参数中，这与上游客户端的命令行接口一致；能执行 `docker inspect` 或读取宿主机进程信息的用户都可以看到它，应相应限制宿主机访问权限。

密码包含空格、`#`、`$` 等字符时，在 `.env` 中使用单引号包裹，例如 `WSTUNNEL_HTTP_UPGRADE_CREDENTIALS='user:p@ss word'`。
