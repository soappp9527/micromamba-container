# Deep Learning in Containers

## The Problem: conda-installed frameworks pull the complete CUDA toolkit

When you install PyTorch (or TensorFlow, JAX) via conda, it pulls the **entire CUDA toolkit** as conda package dependencies:

```
pytorch (conda-forge)
  → libcublas (468MB)
  → libcudnn (527MB)
  → libtorch (877MB)
  → nccl (293MB)
  → cuda-crt-tools, cuda-nvcc-tools, cuda-nvvm-tools, cuda-cuobjdump, cuda-nvdisasm...
```

This happens because conda-forge's pytorch package declares explicit dependencies on all CUDA runtime and development libraries. **conda cannot know that your base image already has CUDA installed** — it installs its own complete copy, duplicating everything and adding 4-6GB to your image.

### The Solution: Always use pip for deep learning frameworks

**Golden rule: PyTorch, TensorFlow, and JAX should always be installed via pip, never conda.**

```yaml
# ❌ WRONG: squidpy via conda pulls pytorch + full CUDA toolkit from conda-forge
name: myapp
dependencies:
  - python=3.9
  - scanpy
  - squidpy          # conda squidpy → conda pytorch → 4GB of CUDA libs

# ✅ CORRECT: install via pip, use pip torch separately
name: myapp
dependencies:
  - python=3.9
  - scanpy
  - pip:
    - squidpy         # pip squidpy uses existing pip torch, no conda CUDA bloat
```

### Dockerfile Pattern for GPU Projects

See [assets/gpu/Dockerfile](assets/gpu/Dockerfile) for the complete template.

**Key principle**: Split pip install steps so the large PyTorch wheel is in its own Docker layer. This prevents changing smaller dependencies from triggering a 4GB re-download.

### CUDA Version Matching

| PyTorch wheel | Compatible CUDA | Notes |
|---|---|---|
| `cu121` | CUDA 12.1 runtime | Backward compatible with CUDA 12.4 base images. Widest DGL compatibility. |
| `cu124` | CUDA 12.4 runtime | Exact match with base image, but limited C++ extension support. |

**Recommendation**: Prefer `cu121` for widest compatibility (DGL, etc.). Use `cu124` only for pure PyTorch.

---

## Deep Learning Version Compatibility

Deep learning ecosystem compatibility is **three-dimensional**. Package managers (conda/pip) only handle the first and are blind to the other two.

```
Compatibility = f(Python package version, CUDA version, C extension build environment)
```

### 🛡️ Universal Defense Strategy (Quick Reference)

| Strategy | Action |
|---|---|
| **Lock critical versions** | Pin versions *after* successful build to prevent drift. Example: `torch==2.2.0+cu121`, `dgl==1.1.0`, `numpy<2`. |
| **Verify third-party deps** | Use `scripts/detect_cuda_pull.sh` to ensure packages like `squidpy` don't silently pull conda-pytorch. |
| **Isolate heavy layers** | Put PyTorch in a separate `RUN` step so changing other deps doesn't re-download 4GB. |
| **Build with minimum version** | Use DGL 1.x for build stages (no graphbolt/GPU driver needed). Use 2.x only at runtime. |
| **Verify imports** | Run `import torch` inside the container. `dry-run` passes ≠ runnable (C ABI errors surface at import). |

### Fracture Layer 1: NumPy ABI Break

**The Issue**: NumPy 2.0 rewrote the C API (`_ARRAY_API`), breaking ALL C extensions compiled against NumPy 1.x (PyTorch < 2.4, scipy < 1.14, numba, etc.).
**Why it happens**: Dependency resolution checks Python versions, not C ABI compatibility.
**Symptoms**: `_ARRAY_API not found`, segfaults on import.

**Fix**:
- **Pin `numpy<2`** in `environment.yml` when using PyTorch < 2.4.
- Upgrade path: first upgrade PyTorch ≥ 2.4, then upgrade to NumPy 2.x.

### Fracture Layer 2: CUDA Version Triangle

**The Issue**: Three independent CUDA versions must be mutually compatible:
1. **pip wheel CUDA version** (e.g., `cu121`)
2. **system CUDA driver version** (base image 12.4.1)
3. **C++ extension compiled CUDA version** (DGL graphbolt, etc.)

**Why cu124 isn't always better**: DGL 2.1.0's graphbolt only compiled `.so` files for `cu121` with PyTorch 2.0-2.2. The `cu124` repo has DGL 2.1.0 but its graphbolt `.so` is for PyTorch 2.6, which requires NumPy ≥ 2 — but that breaks everything else.
**Fix**:
- **Prefer `cu121` wheels** for widest C++ extension compatibility (DGL, etc.). Use `cu124` only for pure PyTorch.
- See "The Solution" above for why conda must be avoided.

### Fracture Layer 3: DGL 2.x Architecture Change

**The Issue**: DGL 2.x introduced `graphbolt`, a C++ extension that:
- Links to specific PyTorch internal symbols (`libgraphbolt_pytorch_X.Y.Z.so`).
- Dynamically links `libcuda.so.1` (host GPU driver) at load time.
- Has undeclared dependencies on `torchdata` (deprecated API) and `pydantic`.

**Strategy**: Use DGL 1.x for build stages (no graphbolt/GPU driver needed). Use DGL 2.x only at runtime with pinned versions.

**Common Errors**:

| Error | Root cause | Fix |
|---|---|---|
| `ImportError: Cannot load Graphbolt C++ library` | graphbolt needs host GPU driver | Use DGL 1.x for build stages |
| `ModuleNotFoundError: ... 'torchdata.datapipes'` | torchdata >=0.8 removed `datapipes` | Pin `torchdata==0.7.1` |
| `ModuleNotFoundError: ... 'pydantic'` | DGL 2.x undeclared dependency | Explicitly `pip install pydantic` |
