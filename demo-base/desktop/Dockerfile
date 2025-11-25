# dev-desktop: contenedor de escritorio para RSA, ACE Toolkit y MQ Explorer
FROM accetto/ubuntu-vnc-xfce:latest

ENV DEBIAN_FRONTEND=noninteractive
ARG USER=developer
ARG HOME_DIR=/home/${USER}

RUN apt-get update && apt-get install -y --no-install-recommends \
    wget curl unzip tar git ca-certificates gnupg2 apt-transport-https \
    default-jdk-headless \
    libgtk-3-0 libglib2.0-0 libxrender1 libxtst6 libxi6 libxrandr2 \
  && rm -rf /var/lib/apt/lists/*

RUN useradd -m -s /bin/bash ${USER} || true
RUN mkdir -p /home/${USER}/installer /home/${USER}/workspace \
  && chown -R ${USER}:${USER} /home/${USER}/installer /home/${USER}/workspace

COPY install_tools.sh /home/developer/installer/install_tools.sh
RUN chmod +x /home/developer/installer/install_tools.sh \
  && chown developer:developer /home/developer/installer/install_tools.sh

USER developer
WORKDIR /home/developer
ENV HOME /home/developer
