# wstunnel 容器仓库

[![Publish Docker Hub images](https://github.com/ixmu/wstunnel_docker/actions/workflows/dockerhub.yml/badge.svg)](https://github.com/ixmu/wstunnel_docker/actions/workflows/dockerhub.yml)

将 `ixmu/Note` 中的 wstunnel systemd/Podman 部署整理成可复用的标准 Docker/Podman 镜像与 Compose 配置。

仓库包含：

| 组件 | 镜像 | 配置 |
|---|---|---|
| 客户端 | `wstunnel-client:v11.1.0` | `compose.yaml` / `.env.example` |
| 服务端 | `wstunnel-server:v11.1.0` | `compose.server.yaml` / `.env.server.example` |
| 服务端白名单 | — | `server/restrictions.yaml.example` |
| 主机 nginx | — | `server/nginx/tunnel.example.com.conf` |

两端都基于固定版本 `ghcr.io/erebe/wstunnel:v11.1.0` 构建。默认采用参考文档的“形态 B”：主机 nginx 终结 TLS，服务端容器只监听回环发布的明文 WebSocket，客户端通过 `wss://域名` 连接。

## 标准构建

```bash
make build CONTAINER_ENGINE=docker
```

等价于：

```bash
docker build \
  --build-arg WSTUNNEL_VERSION=v11.1.0 \
  -t wstunnel-client:v11.1.0 .

docker build \
  --build-arg WSTUNNEL_VERSION=v11.1.0 \
  -t wstunnel-server:v11.1.0 ./server
```

Podman：

```bash
make build CONTAINER_ENGINE=podman
```

## Docker Hub 自动发布

[GitHub Actions 工作流](.github/workflows/dockerhub.yml) 在以下场景自动构建并推送客户端、服务端镜像：

- 推送 `main` 分支
- 推送 `v*` 标签
- 手动执行 `workflow_dispatch`

工作流使用 Buildx 并行构建 `linux/amd64` 和 `linux/arm64`，目标镜像为：

```text
docker.io/<DOCKERHUB_USERNAME>/wstunnel-client
docker.io/<DOCKERHUB_USERNAME>/wstunnel-server
```

自动生成的标签：

- `latest`：默认分支及手动发布
- `main`：`main` 分支构建
- `v11.1.0`：当前固定的 upstream 版本
- `sha-<短提交号>`：每次构建
- Git 标签名称：发布 `v*` 标签时

### 配置 GitHub Secrets

在 GitHub 仓库的 **Settings → Secrets and variables → Actions** 中添加：

| Secret | 内容 |
|---|---|
| `DOCKERHUB_USERNAME` | Docker Hub 用户名或组织命名空间 |
| `DOCKERHUB_TOKEN` | Docker Hub Access Token，至少具有 Read & Write 权限 |

也可以使用 GitHub CLI 录入；命令会交互式提示输入 Secret：

```bash
gh secret set DOCKERHUB_USERNAME --repo ixmu/wstunnel_docker
gh secret set DOCKERHUB_TOKEN --repo ixmu/wstunnel_docker
```

配置完成后，在 **Actions → Publish Docker Hub images → Run workflow** 手动触发首次构建。请勿使用 Docker Hub 账号密码，应创建专用 Access Token。

## 启动客户端

```bash
cp .env.example .env
# 编辑 .env，至少替换 WSTUNNEL_SERVER 和 WSTUNNEL_HTTP_UPGRADE_CREDENTIALS
docker compose up -d --build
```

客户端保留参考 unit 的：

- 路径前缀 `-P cdn-socket-stream`
- Basic 认证 `--http-upgrade-credentials`
- TLS 证书校验
- 6 条 `-L tcp://...` 转发
- 目标服务地址 `wss://tunnel.example.com`

## 启动服务端（形态 B）

1. 复制并编辑 restriction 配置，替换路径前缀和 Basic 认证的 Base64 值：

```bash
cp server/restrictions.yaml.example server/restrictions.yaml
printf '%s' 'wstunnel:change-me' | base64
# d3N0dW5uZWw6Y2hhbmdlLW1l
```

`!PathPrefix` 和 `!Authorization` 必须分别与客户端 `.env` 中的
`WSTUNNEL_PATH_PREFIX`、`WSTUNNEL_HTTP_UPGRADE_CREDENTIALS` 对齐。

2. 复制服务端环境文件并启动：

```bash
cp .env.server.example .env.server
docker compose --env-file .env.server -f compose.server.yaml up -d --build
```

服务端容器默认：

- 监听 `ws://0.0.0.0:55443`
- 只发布到主机 `127.0.0.1:55443`
- 通过 `--restrict-config` 加载 `/etc/wstunnel/restrictions.yaml`
- 以非 root 用户 `app` 运行，只读根文件系统、移除全部 capability
- 挂载 restriction 文件，修改后由 wstunnel 热加载
- 路径前缀由 `!PathPrefix` 校验；v11.1.0 中 `-r` 与 `--restrict-config` 互斥，不能同时传入

使用 Podman 时：

```bash
podman build \
  --build-arg WSTUNNEL_VERSION=v11.1.0 \
  -t wstunnel-server:v11.1.0 ./server

podman compose --env-file .env.server \
  -f compose.server.yaml up -d
```

## 配置主机 nginx

参考配置位于 [server/nginx/tunnel.example.com.conf](server/nginx/tunnel.example.com.conf)。

部署前至少替换：

- `tunnel.example.com`
- `/cdn-socket-stream/`
- Let's Encrypt 证书路径
- 真站根目录 `/var/www/tunnel.example.com`

典型安装：

```bash
sudo install -Dm644 server/nginx/tunnel.example.com.conf \
  /etc/nginx/sites-available/tunnel.example.com.conf
sudo ln -s /etc/nginx/sites-available/tunnel.example.com.conf \
  /etc/nginx/sites-enabled/tunnel.example.com.conf
sudo nginx -t
sudo systemctl reload nginx
```

RHEL/openEuler 可直接放到 `/etc/nginx/conf.d/wstunnel.conf`。

## 服务端与参考 unit 的对应关系

| 参考 unit | 本容器 |
|---|---|
| `ghcr.io/erebe/wstunnel:latest` | 固定版本 `v11.1.0` |
| `--restrict-config /etc/wstunnel/restrictions.yaml` | 只读挂载 `server/restrictions.yaml` |
| `ws://[::]:55443` | `WSTUNNEL_SERVER_LISTEN=ws://0.0.0.0:55443` |
| `-p 127.0.0.1:55443:55443` | `WSTUNNEL_PUBLISH_BIND=127.0.0.1` |
| `--user 0:0` | 默认使用镜像内的 `app` 用户 |
| `--network podmanv6` | Compose bridge 网络 |
| `Restart=always` | `restart: unless-stopped` |

默认服务端只放行参考配置中的 6 个目标 `host:port`/`cidr`，且同时要求路径前缀与 Basic 认证。

## 形态 A：wstunnel 自己终结 TLS

如需退回到参考文档的形态 A：

```dotenv
WSTUNNEL_SERVER_LISTEN=wss://0.0.0.0:55443
WSTUNNEL_PUBLISH_BIND=0.0.0.0
WSTUNNEL_SERVER_TLS_CERTIFICATE=/etc/wstunnel/fullchain.pem
WSTUNNEL_SERVER_TLS_PRIVATE_KEY=/etc/wstunnel/privkey.pem
```

再通过 `compose.server.yaml` 的 override 挂载证书文件。由于容器默认以 `app` 用户运行，私钥必须对该用户可读；否则应调整挂载权限或在 override 中显式指定用户。客户端地址同时改为 `wss://tunnel.example.com:55443`，完全绕开主机 nginx。

## 可选客户端配置

### 私有 CA

```yaml
services:
  wstunnel-client:
    volumes:
      - /etc/wstunnel/ca.pem:/etc/ssl/certs/wstunnel-ca.pem:ro
    environment:
      SSL_CERT_FILE: /etc/ssl/certs/wstunnel-ca.pem
```

### mTLS

```dotenv
WSTUNNEL_TLS_CERTIFICATE=/etc/wstunnel/client.crt
WSTUNNEL_TLS_PRIVATE_KEY=/etc/wstunnel/client.key
```

证书需通过 Compose override 挂载到容器。

### 空闲重连与 IPv4 优先

```dotenv
WSTUNNEL_WEBSOCKET_PING_FREQUENCY=15s
WSTUNNEL_DNS_RESOLVER_PREFER_IPV4=true
```

## 扩展目标与转发

客户端新增转发时，需要同时：

1. 增加 `WSTUNNEL_FORWARD_<N>`，并调整 `WSTUNNEL_FORWARD_COUNT`
2. 在 `compose.yaml` 增加对应端口映射
3. 在 `server/restrictions.yaml` 增加对应的 `!Tunnel` 目标

服务端配置修改后自动热加载。路径前缀或凭据修改后，还需同步更新 nginx location 和客户端 `.env`。

## 安全注意

- 客户端 6 个本地端口是开放代理入口。默认 `WSTUNNEL_BIND_IP=0.0.0.0` 与参考 unit 一致；不需要外部访问时改成 `127.0.0.1` 并限制防火墙来源。
- 服务端 55443 默认只发布到 `127.0.0.1`，不要直接暴露明文 `ws://`。
- Basic 凭据会同时出现在客户端容器环境和 wstunnel 进程参数中；能执行 `docker inspect` 或读取宿主机进程信息的用户都可以看到。
- nginx 日志不要记录 `$http_authorization`。
- `restrictions.yaml` 修改后应确认路径前缀、Basic Base64、目标白名单均正确；未命中规则时 wstunnel 返回 400。
- 仓库只跟踪 `server/restrictions.yaml.example`，实际 `server/restrictions.yaml` 已加入 `.gitignore`，避免部署凭据误提交。
