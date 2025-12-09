#!/bin/bash

# Arrêt propre des workers sur Grid5000

set -e

WORKER_LIST="workers.txt"

if [ ! -f "$WORKER_LIST" ]; then
    echo "❌ Fichier $WORKER_LIST introuvable"
    echo "   Assure-toi d'avoir lancé deploy_g5k.sh avant"
    exit 1
fi

echo "🛑 Arrêt des workers..."

while read worker_addr; do
    worker=$(echo $worker_addr | cut -d: -f1)
    echo "   → $worker"
    ssh $worker "pkill -f './worker' || true"
done < $WORKER_LIST

echo "✅ Tous les workers sont arrêtés"