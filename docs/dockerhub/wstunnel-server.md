# wstunnel-server（已弃用）

> 此独立镜像不再更新。请改用 `<username>/wstunnel:latest`，并设置 `WSTUNNEL_MODE=server`。

旧标签仍保留在 Docker Hub，但新版本只发布到统一的 `wstunnel` 镜像。

```bash
docker pull <username>/wstunnel:latest
podman pull <username>/wstunnel:latest
```

```dotenv
WSTUNNEL_MODE=server
WSTUNNEL_SERVER_LISTEN=ws://0.0.0.0:55443
WSTUNNEL_RESTRICT_CONFIG=/etc/wstunnel/restrictions.yaml
```

```bash
podman run -d \
  --name wstunnel-server \
  --env-file .env.server \
  -v "$PWD/restrictions.yaml:/etc/wstunnel/restrictions.yaml:ro,Z" \
  -p 127.0.0.1:55443:55443 \
  <username>/wstunnel:latest
```

完整说明：[ixmu/wstunnel_docker](https://github.com/ixmu/wstunnel_docker)
