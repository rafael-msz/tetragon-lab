#!/bin/bash
# Etapa 1: (re)cria o "host falso" L2 em Sysbox e expoe o dockerd interno em 2375.
# Uso: sudo bash 01-host-falso.sh [IP_DE_PUBLICACAO]
#   IP_DE_PUBLICACAO padrao = 127.0.0.1 (nao expoe a isca na rede de casa).
#   Sem argumento: usa o IP_101 de /etc/hp/lab.env (versao local: a isca fica no IP da VM 101).
set -euo pipefail
if [ -n "${1:-}" ]; then BIND=$1; else . /etc/hp/lab.env 2>/dev/null; BIND=${IP_101:-}; fi
case "$BIND" in ""|*EDITE_AQUI*) echo "IP de publicacao indefinido: passe o IP ou edite /etc/hp/lab.env"; exit 1;; esac
IMG=nestybox/ubuntu-jammy-systemd-docker

docker network inspect isca >/dev/null 2>&1 || \
  docker network create --driver bridge -o com.docker.network.bridge.name=br-isca isca

docker rm -f host-falso 2>/dev/null || true
docker run -d --name host-falso --hostname srv-docker-01 \
  --runtime=sysbox-runc --network isca \
  --cpus 1 --memory 1g --pids-limit 512 \
  --dns 1.1.1.1 --dns 9.9.9.9 \
  --restart unless-stopped \
  -p "${BIND}:2222:22" -p "${BIND}:2375:2375" \
  "$IMG"

# espera o systemd e o dockerd interno subirem
for i in $(seq 1 30); do
  docker exec host-falso systemctl is-active docker >/dev/null 2>&1 && break
  sleep 2
done

# isca: API Docker sem TLS em 2375 (dentro de L2). -H fd:// usa o docker.socket da imagem.
docker exec host-falso sh -c 'mkdir -p /etc/systemd/system/docker.service.d && printf "[Service]\nExecStart=\nExecStart=/usr/bin/dockerd -H fd:// -H tcp://0.0.0.0:2375 --tls=false\n" > /etc/systemd/system/docker.service.d/isca.conf && systemctl daemon-reload && systemctl restart docker'

for i in $(seq 1 30); do
  curl -s -m 2 "http://${BIND}:2375/version" >/dev/null && break
  sleep 2
done
curl -s -m 5 "http://${BIND}:2375/version"; echo
