FROM mambaorg/micromamba:debian12-slim

# Ensure conda binaries are on PATH even without micromamba run
ENV PATH=/opt/conda/bin:$PATH

USER root

# Configure mirror channels and pip
COPY configs/tsinghua/.condarc /opt/conda/.condarc
COPY configs/tsinghua/pip.conf /etc/pip.conf

# Copy environment file first (layer caching)
COPY environment.yml /tmp/environment.yml

# Validate all packages exist before downloading (fails fast)
RUN micromamba install --dry-run -n base -f /tmp/environment.yml && \
    micromamba install -y -n base -f /tmp/environment.yml && \
    micromamba clean --all --yes && \
    rm /tmp/environment.yml

# Application
WORKDIR /app
COPY --chown=mambauser:mambauser . .

# Switch to non-root user
USER mambauser

CMD ["/bin/bash"]
