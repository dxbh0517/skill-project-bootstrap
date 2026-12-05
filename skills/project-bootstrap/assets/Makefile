# Makefile: the task contract as thin wrappers. Adjust commands to the stack.
.PHONY: setup dev check lint typecheck test-unit test-int db-deploy db-seed db-check

setup:
	go mod download
	lefthook install
	bash scripts/setup-env.sh
	$(MAKE) db-deploy db-seed

dev:
	go run ./cmd/app

check: lint typecheck test-unit test-int

lint:
	golangci-lint run

typecheck:
	go vet ./...

test-unit:
	go test -short ./...

test-int:
	go test -run Integration ./...

db-deploy:
	sh scripts/guard-db.sh && migrate -path migrations -database "$$DATABASE_URL" up

db-seed:
	sh scripts/guard-db.sh && go run ./cmd/seed

db-check:
	atlas migrate validate --dir file://migrations
