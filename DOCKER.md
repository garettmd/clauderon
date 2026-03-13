# Docker Setup for Clauderon

This document explains how to build and run Clauderon using Docker.

## Quick Start

```bash
# Build and start
docker-compose up -d

# View logs
docker-compose logs -f

# Stop
docker-compose down
```

Access the web UI at http://localhost:3000

## Build Process

The Dockerfile uses a multi-stage build:

1. **Stage 1**: Build web frontend (Bun + TypeScript)
2. **Stage 2**: Build documentation (Bun + Astro)
3. **Stage 3**: Build Rust application with typeshare integration
4. **Stage 4**: Create minimal runtime image

## Configuration

### Using Environment Variables

Set credentials in your shell before running docker-compose:

```bash
export GITHUB_TOKEN="ghp_..."
export CLAUDE_CODE_OAUTH_TOKEN="sk-ant-..."
export OPENAI_API_KEY="sk-..."

docker-compose up -d
```

Or create a `.env` file in the same directory as docker-compose.yml:

```bash
# .env
GITHUB_TOKEN=ghp_...
CLAUDE_CODE_OAUTH_TOKEN=sk-ant-...
OPENAI_API_KEY=sk-...
RUST_LOG=debug
```

### Using Secrets Files

Store credentials in `~/.clauderon/secrets/`:

```bash
mkdir -p ~/.clauderon/secrets
echo "ghp_..." > ~/.clauderon/secrets/github_token
echo "sk-ant-..." > ~/.clauderon/secrets/anthropic_oauth_token
echo "sk-..." > ~/.clauderon/secrets/openai_api_key
chmod 600 ~/.clauderon/secrets/*
```

The docker-compose.yml mounts this directory into the container.

## Ports

- **3000**: Web UI
- **3001**: API server

## Volumes

- `clauderon-data`: Persistent data (sessions, database)
- `/var/run/docker.sock`: Docker socket (for spawning containers)
- `~/.clauderon/secrets`: Credentials (optional, read-only)

## Building Manually

```bash
# Build the image
docker build -t clauderon:latest .

# Run manually
docker run -d \
  -p 3000:3000 \
  -p 3001:3001 \
  -v /var/run/docker.sock:/var/run/docker.sock \
  -v clauderon-data:/var/lib/clauderon \
  -e RUST_LOG=info \
  --name clauderon \
  clauderon:latest
```

## Troubleshooting

### Build fails at frontend/docs stage

Ensure you have a working internet connection. The build downloads dependencies from npm/bun registries.

### "typeshare command not found"

The Dockerfile installs typeshare-cli automatically. If you see this error, the Rust builder stage may have failed.

### "Frontend dist directory not found"

The multi-stage build should handle this automatically. If you see this error, check the web-builder stage logs.

### Sessions not starting

Ensure the Docker socket is mounted correctly:

```bash
docker-compose exec clauderon ls -la /var/run/docker.sock
```

Should show the socket file. If not, check your docker-compose.yml volumes section.

### Credentials not working

Check that your secrets directory is mounted and accessible:

```bash
docker-compose exec clauderon ls -la /root/.clauderon/secrets/
```

Or verify environment variables are set:

```bash
docker-compose exec clauderon env | grep TOKEN
```

## Development

For development, you may want to mount the source code:

```yaml
volumes:
  - .:/app:ro  # Mount source code read-only
  - /app/target  # Exclude target directory
```

Then rebuild on changes:

```bash
docker-compose up --build
```

## Production Considerations

1. **Use secrets management**: Don't store tokens in environment variables or .env files in production
2. **Resource limits**: Add memory/CPU limits to docker-compose.yml
3. **Logging**: Configure log rotation and external log aggregation
4. **Updates**: Pin specific Rust and Bun versions in the Dockerfile
5. **Security**: Run as non-root user (requires modifying Dockerfile)
