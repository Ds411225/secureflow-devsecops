IMAGE ?= secureflow-api:dev

.PHONY: install test docker run policy

install:
	pip install -r requirements-dev.txt

test:
	ruff check app tests
	pytest -q --cov=app --cov-fail-under=85

docker:
	docker build -t $(IMAGE) .

run: docker
	docker run --rm -p 8080:8080 $(IMAGE)

policy:
	docker run --rm -v "$$PWD:/project" -w /project openpolicyagent/conftest:latest test k8s/ --policy policy/conftest --all-namespaces
	docker run --rm -v "$$PWD:/work" -w /work ghcr.io/kyverno/kyverno-cli:v1.15.0 test policy/kyverno/tests
