ifeq ($(origin WSTUNNEL_VERSION), undefined)
WSTUNNEL_VERSION := $(shell ./scripts/resolve-wstunnel-version.sh)
endif
IMAGE ?= docker.io/xlousp/wstunnel
IMAGE_REF ?= $(IMAGE):$(WSTUNNEL_VERSION)
DOCKER ?= docker
CLIENT_ENV_FILE ?= $(CURDIR)/.env.client
SERVER_ENV_FILE ?= $(CURDIR)/.env.server
CLIENT_COMPOSE_FILE ?= $(CURDIR)/compose.client.yaml
SERVER_COMPOSE_FILE ?= $(CURDIR)/compose.server.yaml

.PHONY: build build-client build-server \
	up-client up-server down-client down-server \
	logs-client logs-server config-client config-server

build:
	$(DOCKER) build \
		--build-arg WSTUNNEL_VERSION=$(WSTUNNEL_VERSION) \
		--tag $(IMAGE_REF) .

# Compatibility aliases: both modes now use the same image.
build-client build-server: build

up-client:
	$(DOCKER) compose --env-file $(CLIENT_ENV_FILE) \
		-f $(CLIENT_COMPOSE_FILE) pull
	$(DOCKER) compose --env-file $(CLIENT_ENV_FILE) \
		-f $(CLIENT_COMPOSE_FILE) up --detach

up-server:
	$(DOCKER) compose --env-file $(SERVER_ENV_FILE) \
		-f $(SERVER_COMPOSE_FILE) pull
	$(DOCKER) compose --env-file $(SERVER_ENV_FILE) \
		-f $(SERVER_COMPOSE_FILE) up --detach

down-client:
	$(DOCKER) compose --env-file $(CLIENT_ENV_FILE) \
		-f $(CLIENT_COMPOSE_FILE) down

down-server:
	$(DOCKER) compose --env-file $(SERVER_ENV_FILE) \
		-f $(SERVER_COMPOSE_FILE) down

logs-client:
	$(DOCKER) compose --env-file $(CLIENT_ENV_FILE) \
		-f $(CLIENT_COMPOSE_FILE) logs --follow wstunnel-client

logs-server:
	$(DOCKER) compose --env-file $(SERVER_ENV_FILE) \
		-f $(SERVER_COMPOSE_FILE) logs --follow wstunnel-server

config-client:
	$(DOCKER) compose --env-file $(CLIENT_ENV_FILE) \
		-f $(CLIENT_COMPOSE_FILE) config

config-server:
	$(DOCKER) compose --env-file $(SERVER_ENV_FILE) \
		-f $(SERVER_COMPOSE_FILE) config
