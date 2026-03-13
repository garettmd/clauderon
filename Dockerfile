# Multi-stage build for Clauderon
# Stage 1: Build the web frontend
FROM oven/bun:1.1.40-alpine AS web-builder

WORKDIR /app/web

# Copy web workspace files
COPY web/package.json web/bun.lock ./
COPY web/shared ./shared
COPY web/client ./client
COPY web/frontend ./frontend

# Install dependencies and build frontend
RUN bun install --frozen-lockfile
RUN cd frontend && bun run build

# Stage 2: Build the docs
FROM oven/bun:1.1.40-alpine AS docs-builder

WORKDIR /app/docs

# Copy docs files
COPY docs/package.json ./
COPY docs/ ./

# Install dependencies and build docs
RUN bun install --frozen-lockfile
RUN bun run build

# Stage 3: Build the Rust application
FROM rust:1.88-slim AS rust-builder

WORKDIR /app

# Install build dependencies
RUN apt-get update && apt-get install -y \
    pkg-config \
    libssl-dev \
    && rm -rf /var/lib/apt/lists/*

# Install typeshare-cli
RUN cargo install typeshare-cli

# Copy Cargo files for dependency caching
COPY Cargo.toml Cargo.lock rust-toolchain.toml ./
COPY .cargo ./.cargo

# Create dummy src to build dependencies
RUN mkdir -p src && \
    echo "fn main() {}" > src/main.rs && \
    cargo build --release && \
    rm -rf src

# Copy the actual source code
COPY src ./src
COPY build.rs ./
COPY examples ./examples
COPY tests ./tests

# Copy web workspace for typeshare
COPY web ./web

# Copy built frontend and docs from previous stages
COPY --from=web-builder /app/web/frontend/dist ./web/frontend/dist
COPY --from=docs-builder /app/docs/dist ./docs/dist

# Build the application
RUN cargo build --release

# Stage 4: Runtime image
FROM debian:bookworm-slim

WORKDIR /app

# Install runtime dependencies
RUN apt-get update && apt-get install -y \
    ca-certificates \
    libssl3 \
    docker.io \
    git \
    && rm -rf /var/lib/apt/lists/*

# Copy the built binary
COPY --from=rust-builder /app/target/release/clauderon /usr/local/bin/clauderon

# Create necessary directories
RUN mkdir -p /root/.clauderon/secrets \
    && mkdir -p /var/lib/clauderon

# Expose ports
# 3000 = Web UI
# 3001 = API
EXPOSE 3000 3001

# Set environment variables
ENV RUST_LOG=info
ENV CLAUDERON_DATA_DIR=/var/lib/clauderon

# Run clauderon
CMD ["clauderon", "serve"]
