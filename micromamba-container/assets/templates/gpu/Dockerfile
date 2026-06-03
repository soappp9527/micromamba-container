FROM mambaorg/micromamba:cuda12.4.1-ubuntu22.04

# Ensure conda binaries are on PATH even without micromamba run
ENV PATH=/opt/conda/bin:$PATH

USER root

# Configure mirror channels and pip
COPY configs/tsinghua/.condarc /opt/conda/.condarc
COPY configs/tsinghua/pip.conf /etc/pip.conf

# Step 1: conda dependencies (NO pytorch, NO packages that depend on pytorch)
COPY environment.yml /tmp/environment.yml
RUN micromamba install -y -n base -f /tmp/environment.yml && \
    micromamba clean --all --yes && \
    rm /tmp/environment.yml

# Step 2: PyTorch — HEAVY, isolated in its own layer for caching
RUN pip install --no-cache-dir torch==2.2.0 torchvision==0.17.0 \
    --index-url https://download.pytorch.org/whl/cu121

# Step 3: Other pip packages (lightweight, can change without re-downloading torch)
RUN pip install --no-cache-dir squidpy dgl==1.1.0

# Step 4: Application code
WORKDIR /app
COPY --chown=mambauser:mambauser . .

USER mambauser

CMD ["/bin/bash"]
