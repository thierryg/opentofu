# Builds and tests the hil provider without a local Go toolchain.
#   docker build --target test .        unit tests and go vet
#   docker build --target testacc .     acceptance tests against real tofu
#   docker build --target dist --output dist .
FROM ghcr.io/opentofu/opentofu:1.13.14-minimal@sha256:4a7279de70791ed245ae136f5434632a18b34443549557d806fde49124806368 AS tofu

FROM golang:1.27-bookworm@sha256:d545147393d9f53226bb60624f0f53a6173493c9d3eb456ec800e15b9152036e AS src
WORKDIR /src
ENV CGO_ENABLED=0
COPY go.mod go.sum* ./
RUN go mod download
COPY . .

FROM src AS tidy-run
RUN go mod tidy && gofmt -l -w .
FROM scratch AS tidy
COPY --from=tidy-run /src/go.mod /src/go.sum /

FROM src AS test
RUN test -z "$(gofmt -l .)" && go vet ./... && go test ./...

FROM src AS testacc
COPY --from=tofu /usr/local/bin/tofu /usr/local/bin/tofu
ENV TF_ACC=1 TF_ACC_TERRAFORM_PATH=/usr/local/bin/tofu TF_ACC_PROVIDER_HOST=registry.opentofu.org
RUN go test -count=1 -run TestAcc -v ./...

FROM src AS build
ARG VERSION=0.1.0
RUN go build -trimpath -ldflags "-s -w -X main.version=${VERSION}" \
      -o "/out/lab.internal/embedded/hil/${VERSION}/linux_amd64/terraform-provider-hil_v${VERSION}" .

FROM scratch AS dist
COPY --from=build /out/ /
