FROM alpine:3.24.4 AS builder

ARG DOZZLE_VERSION=v8.14.12

RUN apk add --no-cache \
    git \
    go \
    nodejs \
    npm \
    protobuf \
    protobuf-dev \
    openssl \
    ca-certificates

WORKDIR /src

RUN git clone --depth 1 --branch "${DOZZLE_VERSION}" https://github.com/amir20/dozzle.git . && \
    npm install -g pnpm && \
    pnpm install --frozen-lockfile && \
    pnpm build

RUN if [ ! -f shared_cert.pem ]; then \
        openssl req -x509 -newkey rsa:2048 \
            -keyout shared_key.pem \
            -out shared_cert.pem \
            -days 3650 -nodes -subj "/CN=dozzle"; \
    fi && \
    go install google.golang.org/protobuf/cmd/protoc-gen-go@latest && \
    go install google.golang.org/grpc/cmd/protoc-gen-go-grpc@latest && \
    PATH="$PATH:$(go env GOPATH)/bin" protoc \
        --go_out=. --go-grpc_out=. \
        --proto_path=/usr/include --proto_path=./protos \
        ./protos/*.proto && \
    CGO_ENABLED=0 go build -ldflags "-s -w" -o /dozzle .

FROM alpine:3.24.4

RUN apk add --no-cache ca-certificates && \
    mkdir -p /data

COPY --from=builder /dozzle /usr/local/bin/dozzle

EXPOSE 8080

ENTRYPOINT ["/usr/local/bin/dozzle"]
