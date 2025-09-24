#!/usr/bin/env bash
set -euo pipefail

ENV_NAME="${ENV_NAME:-worker-rapids-25.06-c12.6-p3.12}"
MINIFORGE_DIR="${MINIFORGE_DIR:-$HOME/miniforge3}"
INSTALL_OPTIONAL_PIP="${INSTALL_OPTIONAL_PIP:-0}"

log() {
    echo "[provision_cpu] $*" >&2
}

ensure_miniforge() {
    if [ -x "$MINIFORGE_DIR/bin/conda" ]; then
        log "Miniforge already present at $MINIFORGE_DIR"
        return
    fi

    local installer="Miniforge3-$(uname)-$(uname -m).sh"
    local installer_url="https://github.com/conda-forge/miniforge/releases/latest/download/${installer}"
    local installer_path="${TMPDIR:-/tmp}/${installer}"

    log "Downloading Miniforge installer from ${installer_url}"
    if ! command -v curl >/dev/null 2>&1; then
        if command -v apt >/dev/null 2>&1; then
            log "Installing 'curl' using 'apt'"
            if command -v sudo >/dev/null 2>&1; then
                sudo apt-get update && sudo apt-get install -y curl
            else
                log "Neither 'apt' nor 'yum' is available, and 'sudo' is not available. Running without sudo."
                apt-get update && apt-get install -y curl
            fi
        elif command -v yum >/dev/null 2>&1; then
            log "Installing 'curl' using 'yum'"
            if command -v sudo >/dev/null 2>&1; then
                sudo yum install -y curl
            else
                log "'sudo' not available. Attempting 'yum' install without sudo."
                yum install -y curl
            fi
        else
            log "Neither 'apt' nor 'yum' is available. Cannot auto-install 'curl'."
        fi
    fi
    curl -fsSL "${installer_url}" -o "${installer_path}"

    log "Installing Miniforge to ${MINIFORGE_DIR}"
    if command -v sudo >/dev/null 2>&1; then
        sudo bash "${installer_path}" -b -p "${MINIFORGE_DIR}"
    else
        log "Running without sudo. If installation fails, please re-run this script with sudo."
        bash "${installer_path}" -b -p "${MINIFORGE_DIR}"
    fi
    rm -f "${installer_path}"

}

activate_conda() {
    # shellcheck source=/dev/null
    source "${MINIFORGE_DIR}/etc/profile.d/conda.sh"
    eval "$("${MINIFORGE_DIR}/bin/conda" shell.bash hook)"
}

env_exists() {
    conda info --envs | awk '{print $1}' | grep -Fxq "${ENV_NAME}"
}

create_env_if_needed() {
    if env_exists; then
        log "Conda environment '${ENV_NAME}' already exists"
        return
    fi

    log "Creating CPU environment '${ENV_NAME}'"
    conda create -y -n "${ENV_NAME}" -c conda-forge python=3.12 jupyterlab jupytext
}

install_cpu_packages() {
    log "Installing core CPU packages into '${ENV_NAME}'"
    conda install -y -n "${ENV_NAME}" -c conda-forge \
        lightgbm \
        openpyxl \
        requests \
        shap \
        tpot \
        mlxtend \
        dask[complete] \
        asyncssh

    if [[ "${INSTALL_OPTIONAL_PIP}" == "1" ]]; then
        log "Installing optional pip packages (shap_select, probatus, feature-engine)"
        conda run -n "${ENV_NAME}" pip install shap_select probatus feature-engine
    else
        log "Skipping optional pip packages. Set INSTALL_OPTIONAL_PIP=1 to include shap_select, probatus, and feature-engine."
    fi
}

main() {
    ensure_miniforge
    activate_conda

    create_env_if_needed

    log "Activating environment '${ENV_NAME}'"
    conda activate "${ENV_NAME}"

    install_cpu_packages

    log "Provisioning complete for CPU environment '${ENV_NAME}'"
}

main "$@"
