# Every target runs inside docker build, so neither Go nor a bind mount is needed.
VERSION ?= 0.1.0
BUILD = docker build -q --build-arg VERSION=$(VERSION)

.PHONY: build test testacc tidy clean
build:            ## Write the filesystem-mirror layout to dist/
	$(BUILD) --target dist --output dist .
test:             ## gofmt, go vet, unit tests
	docker build --progress=plain --output type=cacheonly --target test .
testacc:          ## Acceptance tests with a real tofu binary
	docker build --progress=plain --output type=cacheonly --target testacc .
tidy:             ## Refresh go.mod and go.sum
	$(BUILD) --target tidy --output . .
clean:
	rm -rf dist
