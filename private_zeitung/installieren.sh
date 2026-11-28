#!/usr/bin/env bash
# Installiert die private Morgenzeitung auf einem Raspberry Pi (Raspberry Pi OS).
# Aufruf im Projektordner:  ./installieren.sh
set -euo pipefail
cd "$(dirname "$0")"
DIR="$(pwd)"
BENUTZER="$(whoami)"

echo "==> Pakete installieren (CUPS, WeasyPrint-Bibliotheken, Schriften)"
sudo apt-get update
sudo apt-get install -y python3-venv cups libpango-1.0-0 libpangoft2-1.0-0 \
     libharfbuzz-subset0 fonts-dejavu-core
sudo usermod -aG lpadmin "$BENUTZER" || true

echo "==> Python-Umgebung"
python3 -m venv .venv
.venv/bin/pip install --upgrade pip
.venv/bin/pip install -r requirements.txt

[ -f config.yaml ] || { cp config.example.yaml config.yaml; echo "    config.yaml angelegt – bitte anpassen!"; }

if [ ! -f /etc/private-zeitung.env ]; then
  echo "==> API-Schlüssel (leer lassen = Zeitung ohne KI, nur Schlagzeilen)"
  read -r -s -p "    ANTHROPIC_API_KEY: " KEY; echo
  echo "ANTHROPIC_API_KEY=$KEY" | sudo tee /etc/private-zeitung.env >/dev/null
  sudo chmod 600 /etc/private-zeitung.env
  sudo chown "$BENUTZER" /etc/private-zeitung.env
fi

echo "==> Dienste einrichten"
for f in systemd/*; do
  sed "s|__DIR__|$DIR|g; s|__USER__|$BENUTZER|g" "$f" | sudo tee "/etc/systemd/system/$(basename "$f")" >/dev/null
done
sudo systemctl daemon-reload
sudo systemctl enable --now zeitung-kalender.service zeitung-pruefen.timer

IP="$(hostname -I | awk '{print $1}')"
echo
echo "Fertig!"
echo "  Schichtkalender:  http://$IP:8765"
echo "  Drucker einrichten (falls noch nicht): http://$IP:631  oder  lpadmin (siehe README)"
echo "  Probe-PDF:        .venv/bin/python -m zeitung pdf"
