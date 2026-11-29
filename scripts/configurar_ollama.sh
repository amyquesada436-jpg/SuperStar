#!/bin/bash
# configurar_ollama.sh <A|B|C> - Ajusta Ollama segun el perfil de hardware.
# Ademas hace que Ollama escuche en 0.0.0.0 para que los contenedores
# (host.docker.internal) puedan alcanzarlo.
set -e
PERFIL="${1:?Uso: $0 <A|B|C>}"
case "$PERFIL" in
  A) KEEP="5m"; MODELO="qwen2.5-coder:1.5b" ;;
  B) KEEP="0";  MODELO="qwen2.5:0.5b" ;;
  C) KEEP="0";  MODELO="gemma3:270m" ;;
  *) echo "Perfil invalido: use A, B o C"; exit 1 ;;
esac
sudo mkdir -p /etc/systemd/system/ollama.service.d
sudo tee /etc/systemd/system/ollama.service.d/memoria.conf > /dev/null <<CONF
[Service]
Environment="OLLAMA_HOST=0.0.0.0:11434"
Environment="OLLAMA_MAX_LOADED_MODELS=1"
Environment="OLLAMA_KEEP_ALIVE=$KEEP"
Environment="OLLAMA_NUM_PARALLEL=1"
CONF
sudo systemctl daemon-reload
sudo systemctl restart ollama
echo ">>> Ollama configurado para el perfil $PERFIL. Descargue el modelo con:"
echo "    ollama pull $MODELO"
