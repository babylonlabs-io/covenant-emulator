FROM golang:1.26.11-alpine AS builder

ARG BUILD_TAGS="netgo,muslc"

# hadolint ignore=DL3018
RUN apk add --no-cache git make build-base linux-headers

# Build
WORKDIR /go/src/github.com/babylonlabs-io/covenant-emulator
# Cache dependencies
COPY go.mod go.sum /go/src/github.com/babylonlabs-io/covenant-emulator/
RUN go mod download

SHELL ["/bin/ash", "-eo", "pipefail", "-c"]
RUN WASMVM_VERSION=$(go list -m github.com/CosmWasm/wasmvm/v2 | cut -d ' ' -f 2) && \
    wget -q https://github.com/CosmWasm/wasmvm/releases/download/"$WASMVM_VERSION"/libwasmvm_muslc."$(uname -m)".a \
        -O /lib/libwasmvm_muslc."$(uname -m)".a && \
    wget -q https://github.com/CosmWasm/wasmvm/releases/download/"$WASMVM_VERSION"/checksums.txt -O /tmp/checksums.txt && \
    sha256sum /lib/libwasmvm_muslc."$(uname -m)".a | grep "$(grep libwasmvm_muslc."$(uname -m)" /tmp/checksums.txt | cut -d ' ' -f 1)"

# Copy the rest of the files
COPY ./ /go/src/github.com/babylonlabs-io/covenant-emulator/

RUN BUILD_TAGS=$BUILD_TAGS \
    LINK_STATICALLY=true \
    LDFLAGS="-w -s" \
    make build

# FINAL IMAGE
FROM alpine:3.24 AS run

RUN addgroup --gid 1138 -S covenant-emulator && adduser --uid 1138 -S -G nobody covenant-emulator

# hadolint ignore=DL3018
RUN apk upgrade --no-cache && apk add --no-cache bash curl jq wget

COPY --from=builder /go/src/github.com/babylonlabs-io/covenant-emulator/build/covd /bin/covd

WORKDIR /home/covenant-emulator
RUN chown -R covenant-emulator /home/covenant-emulator && chmod 0755 /home/covenant-emulator
USER covenant-emulator

CMD ["bash"]
