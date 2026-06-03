# R Source Install Checklist

## When This Applies

Any time an R package is installed from source rather than from conda:
- `devtools::install_github()` / `pak::pak()` — GitHub, GitLab, Bitbucket
- `install.packages()` from CRAN (inside Dockerfile, not via conda)
- `BiocManager::install()` (inside Dockerfile, not via conda)
- `R CMD INSTALL` from a tarball or local source

## Pre-Install Checklist

Before writing the Dockerfile `RUN` step that installs the package, complete ALL items:

### 1. Confirm the source location

- **GitHub**: search the web for `<package-name> github R` to find the correct `owner/repo`. NEVER guess the owner — common mistakes include using the wrong fork, a deprecated repo, or a completely different project.
- **CRAN**: confirm the package exists at `https://cran.r-project.org/web/packages/<pkg>/`
- **Bioconductor**: confirm at `https://bioconductor.org/packages/<pkg>/`

### 2. Read the DESCRIPTION file

Fetch the `DESCRIPTION` file from the source (e.g. `https://raw.githubusercontent.com/owner/repo/main/DESCRIPTION`) and extract its dependencies. Use the bundled script to automatically parse `Imports:` and `Depends:` fields:

```bash
bash scripts/scan_r_deps.sh https://raw.githubusercontent.com/owner/repo/main/DESCRIPTION
```

This outputs a sorted list of dependencies with `r-` prefix, ready to be added to `environment.yml`.

### 3. Pre-install build tools

Add `r-devtools` to `environment.yml`. Do NOT install devtools via `install.packages('devtools')` in the Dockerfile — the CRAN mirror may not be configured yet, and it adds an unnecessary network call.

### 4. Pre-install all dependencies via conda

For each dependency found in the DESCRIPTION file:
- **R packages on CRAN**: install as `r-<pkgname>` from conda-forge
- **R packages on Bioconductor**: install as `bioconductor-<pkgname>` from bioconda
- **System libraries** (e.g. `libxml2`, `curl`, `openssl`): install as conda packages
- **Python packages** (if the R package has Python bindings): install as conda or pip packages

Add ALL resolvable dependencies to `environment.yml` so they are installed in the `micromamba install` step. Only dependencies NOT available on conda will need to be fetched during the source install.

### 5. Document the source package in environment.yml

Add a comment in `environment.yml` for every R package that is installed from source. This documents which packages are NOT managed by conda:

```yaml
name: r-viz
dependencies:
  - r-base=4.4.3
  - r-devtools
  - r-ggplot2=4.0.2
  - bioconductor-complexheatmap=2.22.0
  # installed from GitHub: raerose01/deconstructSigs
  # (deconstructSigs itself is not on conda; all its deps are listed above)
```

### 6. Configure mirrors and install from source

Get the correct CRAN mirror URL based on your location (China uses Tsinghua, others use official):

```bash
if [ "$(curl -s --connect-timeout 2 https://ipinfo.io/country 2>/dev/null)" == "CN" ]; then
    CRAN_MIRROR_URL="https://mirrors.tuna.tsinghua.edu.cn/CRAN/"
else
    CRAN_MIRROR_URL="https://cran.r-project.org"
fi
```

Substitute `$CRAN_MIRROR_URL` directly into the Dockerfile (Docker does not inherit host shell variables).

```dockerfile
# Step A: install conda packages (includes R and r-devtools)
COPY environment.yml /tmp/environment.yml
RUN micromamba install -y -n base -f /tmp/environment.yml && \
    micromamba clean --all --yes && \
    rm /tmp/environment.yml

# Step B: configure CRAN mirror (R is now installed)
# Replace <CRAN_URL> with the value of $CRAN_MIRROR_URL
RUN mkdir -p /opt/conda/lib/R/etc && \
    echo 'options(repos = c(CRAN = "<CRAN_URL>"))' > /opt/conda/lib/R/etc/Rprofile.site

# Step C: install from source (all deps already present from Step A)
RUN micromamba run R -e "devtools::install_github('raerose01/deconstructSigs', dependencies=FALSE)" && \
    micromamba clean --all --yes
```

**Why `dependencies=FALSE` is critical:**

- **We already installed dependencies via conda in Step 4.** Setting `dependencies=FALSE` tells R to skip fetching dependencies and only compile the target package itself.
- **Prevents version conflicts:** If `dependencies=TRUE`, R will download the latest versions from CRAN/Bioconductor, which may conflict with the specific versions already installed via conda. This can break the environment or cause subtle runtime errors.
- **Saves time and bandwidth:** R won't re-download packages that are already present in the conda environment.
- **When to use `dependencies=TRUE`:** Only if some dependencies truly aren't available on conda (rare). In that case, ensure CRAN/Bioconductor mirrors are correctly configured in Step B, and be prepared for potential version mismatches.
