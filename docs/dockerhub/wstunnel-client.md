# wstunnel-client（已弃用）

> 此独立镜像不再更新。请改用 `docker.io/xlousp/wstunnel:latest`，并设置 `WSTUNNEL_MODE=client`。

旧标签仍保留在 Docker Hub，但新版本只发布到 `docker.io/xlousp/wstunnel`。

```bash
docker pull docker.io/xlousp/wstunnel:latest
podman pull docker.io/xlousp/wstunnel:latest
```

```dotenv
WSTUNNEL_MODE=client
WSTUNNEL_SERVER=wss://tunnel.example.com
WSTUNNEL_PATH_PREFIX=cdn-socket-stream
WSTUNNEL_HTTP_UPGRADE_CREDENTIALS=wstunnel:change-me
WSTUNNEL_FORWARD_COUNT=1
WSTUNNEL_FORWARD_1=tcp://0.0.0.0:8080:target.example.com:80
```

```bash
podman run -d \
  --name wstunnel-client \
  --env-file .env.client \
  -p 127.0.0.1:8080:8080 \
  docker.io/xlousp/wstunnel:latest
```

完整说明：[ixmu/wstunnel_docker](https://github.com/ixmu/wstunnel_docker)
