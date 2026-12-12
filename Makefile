WSTUNNEL_VERSION ?= v11.1.0
IMAGE ?= wstunnel-client:$(WSTUNNEL_VERSION)
CONTAINER_ENGINE ?= docker

.PHONY: build up down logs config

build:
	$(CONTAINER_ENGINE) build \
		--build-arg WSTUNNEL_VERSION=$(WSTUNNEL_VERSION) \
		--tag $(IMAGE) .

up:
	$(CONTAINER_ENGINE) compose up --detach --build

down:
	$(CONTAINER_ENGINE) compose down

logs:
	$(CONTAINER_ENGINE) compose logs --follow wstunnel-client

config:
	$(CONTAINER_ENGINE) compose config
