ifeq ($(origin WSTUNNEL_VERSION), undefined)
WSTUNNEL_VERSION := $(shell ./scripts/resolve-wstunnel-version.sh)
endif
IMAGE ?= docker.io/xlousp/wstunnel
IMAGE_REF ?= $(IMAGE):$(WSTUNNEL_VERSION)
CONTAINER_ENGINE ?= docker
SERVER_ENV_FILE ?= .env.server

.PHONY: build build-client build-server \
	up-client up-server down-client down-server \
	logs-client logs-server config-client config-server

build:
	$(CONTAINER_ENGINE) build \
		--build-arg WSTUNNEL_VERSION=$(WSTUNNEL_VERSION) \
		--tag $(IMAGE_REF) .

# Compatibility aliases: both modes now use the same image.
build-client build-server: build

up-client:
	$(CONTAINER_ENGINE) compose pull
	$(CONTAINER_ENGINE) compose up --detach

up-server:
	$(CONTAINER_ENGINE) compose --env-file $(SERVER_ENV_FILE) \
		-f compose.server.yaml pull
	$(CONTAINER_ENGINE) compose --env-file $(SERVER_ENV_FILE) \
		-f compose.server.yaml up --detach

down-client:
	$(CONTAINER_ENGINE) compose down

down-server:
	$(CONTAINER_ENGINE) compose --env-file $(SERVER_ENV_FILE) \
		-f compose.server.yaml down

logs-client:
	$(CONTAINER_ENGINE) compose logs --follow wstunnel-client

logs-server:
	$(CONTAINER_ENGINE) compose --env-file $(SERVER_ENV_FILE) \
		-f compose.server.yaml logs --follow wstunnel-server

config-client:
	$(CONTAINER_ENGINE) compose config

config-server:
	$(CONTAINER_ENGINE) compose --env-file $(SERVER_ENV_FILE) \
		-f compose.server.yaml config
