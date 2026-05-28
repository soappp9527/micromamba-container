# micromamba-container

使用 [micromamba](https://mamba.readthedocs.io/) 构建 Docker/Podman 容器镜像，实现快速、可复现的依赖管理。支持 Python、R 和 Node.js 项目。

## 功能

- 基于 `mambaorg/micromamba` 创建生产级 Dockerfile
- 管理 `environment.yml`，包含 conda-forge、bioconda 和 pip 依赖
- 配置清华镜像源，避免 SSL/DNS 失败
- 在容器内通过 `import` / `library()` 验证已安装的包
- 构建后将解析的版本号锁定回 `environment.yml`

## 镜像源策略

本项目默认仅使用 **`conda-forge`** 和 **`bioconda`**，**不使用** `pkgs/main` (Anaconda Defaults)。

**原因：**
- **合规性**：`pkgs/main` 包含受 Anaconda 商业条款限制的包，移除可避免企业合规风险。
- **一致性**：`conda-forge` 已覆盖绝大多数开源数据科学包，且更新更及时。
- **避免冲突**：在开启 `strict` 优先级模式下，混合使用 `defaults` 容易引发构建冲突。

镜像配置（清华/阿里/中科大）已预置在 `assets/configs/` 中，自动通过 `.condarc` 注入容器。

## 快速开始

告诉 agent 你需要哪些包：

```
用 micromamba 构建镜像，装这些包：ggplot2, ComplexHeatmap, deconstructSigs
```

agent 会自动执行：
1. 在 conda-forge / bioconda / PyPI 上验证每个包名
2. 创建 `environment.yml` 和 `Dockerfile`
3. 构建镜像并打上版本标签（`myapp:20260403-abc1234`）
4. 将锁定的版本号导出回 `environment.yml`
5. 在容器内验证所有包都能正常加载

## 项目结构

```
micromamba-container/
├── SKILL.md                          # 核心规则（10 条）和主流程
├── scripts/
│   ├── detect_runtime.sh             # 容器运行时检测（docker/podman）
│   ├── detect_cuda_pull.sh           # 自动检测包是否拉取重型 CUDA 依赖
│   ├── lock_versions.sh              # 从容器导出锁定版本
│   ├── scan_pip_imports.sh           # 扫描 pip 包的 import 依赖
│   └── scan_r_deps.sh                # 解析 R 包 DESCRIPTION 提取依赖
├── assets/
│   ├── configs/                    # 镜像源配置（清华/阿里/中科大）
│   │   ├── tsinghua/
│   │   ├── aliyun/
│   │   └── ustc/
│   └── templates/
│       ├── basic/                  # 基础 Python 项目模板
│       ├── mixed-pip/              # conda + pip 混合项目模板
│       ├── mixed-npm/              # conda + npm 混合项目模板
│       ├── jupyter/                # Jupyter / 数据科学模板
│       └── gpu/                    # GPU / 深度学习模板
└── references/
    ├── deep-learning.md              # DL 专题：conda CUDA 问题、三层断裂分析、版本组合表
    └── r-source-install.md           # R 源码安装 7 步清单
```

## 关键特性

| 特性 | 说明 |
|------|------|
| **运行时** | Docker 和 Podman（自动检测） |
| **基础镜像** | `debian12-slim`（CPU）、`cuda12.4.1-ubuntu22.04`（GPU） |
| **镜像源** | `conda-forge` + `bioconda` (移除 `pkgs/main` 以规避商业风险) |
| **包验证** | Python 用 `import`，R 用 `library()`，在容器内执行 |
| **版本锁定** | 只导出用户请求的包 + 基础包，不导出 300+ 传递依赖 |
| **R 源码安装** | GitHub/CRAN 包安装清单：确认仓库地址、读取 DESCRIPTION、预装依赖 |

## 核心规则

1. `environment.yml` 中绝不写 `channels` — 镜像源只配在 `.condarc` 中
2. 绝不猜测包名 — 必须搜索 conda-forge / bioconda / PyPI 确认
3. 绝不用 `useradd` 创建新用户 — 使用基础镜像自带的 `mambauser`
4. 构建后必须验证包能正常加载 — 每个包都 `import` / `library()`
5. 从源码安装的 R 包必须在 `environment.yml` 中加注释标明来源
6. 必须清理缓存 — `micromamba clean --all --yes`
