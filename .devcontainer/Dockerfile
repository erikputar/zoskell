FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    build-essential \
    curl \
    libffi-dev \
    libgmp-dev \
    libncurses-dev \
    zlib1g-dev \
    pkg-config \
    && rm -rf /var/lib/apt/lists/*

# Non-root user (Dev Containers convention — avoids volume permission issues)
ARG USERNAME=vscode
ARG USER_UID=1000
ARG USER_GID=${USER_UID}

RUN groupadd --gid ${USER_GID} ${USERNAME} \
    && useradd --uid ${USER_UID} --gid ${USER_GID} -m ${USERNAME}

USER ${USERNAME}

# GHCup non-interactive: installs GHC (recommended), Cabal (recommended), HLS
ENV BOOTSTRAP_HASKELL_NONINTERACTIVE=1
ENV BOOTSTRAP_HASKELL_INSTALL_NO_STACK=1
ENV BOOTSTRAP_HASKELL_GHC_VERSION=recommended
ENV BOOTSTRAP_HASKELL_CABAL_VERSION=recommended
ENV BOOTSTRAP_HASKELL_INSTALL_HLS=1

RUN curl --proto '=https' --tlsv1.2 -sSf https://get-ghcup.haskell.org | sh

ENV PATH="/home/vscode/.ghcup/bin:/home/vscode/.cabal/bin:${PATH}"

# Standalone tools: fourmolu (formatter) + ghcid (file watcher)
RUN cabal update \
    && cabal install fourmolu ghcid
