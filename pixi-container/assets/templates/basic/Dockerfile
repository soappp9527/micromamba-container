# Build stage - contains pixi for dependency installation
# For CUDA projects, check https://github.com/prefix-dev/pixi-docker/pkgs/container/pixi
# and select appropriate CUDA image tag (e.g., noble-cuda-13.0.0)
FROM ghcr.io/prefix-dev/pixi:latest AS build

WORKDIR /app

# Copy pixi manifest and lockfile first (better layer caching)
COPY pixi.toml pixi.lock ./

# Configure mirrors based on location detection
COPY configs/ /tmp/configs/
RUN if [ "$(curl -s --connect-timeout 2 https://ipinfo.io/country 2>/dev/null)" = "CN" ]; then \
    mkdir -p /root/.pixi && \
    cp /tmp/configs/tsinghua.toml /root/.pixi/config.toml; \
fi

# Install dependencies with locked versions
RUN pixi install --locked

# Create shell-hook activation script
RUN pixi shell-hook -s bash > /shell-hook.sh && \
    echo 'exec "$@"' >> /shell-hook.sh

# Production stage - minimal image without pixi
# Use slim version of the same distro series as build stage for smaller size
# Rule: ubuntu → ubuntu:{version}-slim, debian → debian:{codename}-slim
# Infer from build stage base OS (e.g., noble → ubuntu:24.04-slim)
FROM ubuntu:24.04-slim AS production

WORKDIR /app

# Copy only the environment (not pixi itself)
# Note: path must stay the same as in build stage
COPY --from=build /app/.pixi/envs/default /app/.pixi/envs/default
COPY --from=build /shell-hook.sh /shell-hook.sh
RUN chmod +x /shell-hook.sh

# Copy application code
COPY . .

ENTRYPOINT ["/bin/bash", "/shell-hook.sh"]
CMD ["python", "main.py"]