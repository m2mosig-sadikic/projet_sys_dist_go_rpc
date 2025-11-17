#!/bin/bash
# Script 1 : Configuration pour Grid5000 (VERSION SANS GIT)
set -e

echo "============================================"
echo "  SCRIPT 1 : CONFIGURATION"
echo "============================================"

if [ -z "$OAR_FILE_NODES" ]; then
    echo "❌ Erreur: Exécutez depuis une réservation OAR"
    exit 1
fi

NODES=($(cat $OAR_FILE_NODES | uniq))
NODE1=${NODES[0]}
NODE2=${NODES[1]}

echo ""
echo "Nœuds: $NODE1, $NODE2"
echo ""

echo "$NODE1" > nodes.txt
echo "$NODE2" >> nodes.txt

echo "=== Chargement du module Go ==="
module load go/1.18 2>/dev/null || module load go 2>/dev/null || true
go version

cd ..

echo ""
echo "=== Compilation ==="
if [ ! -f "pingpong.go" ]; then
    echo "❌ Erreur: pingpong.go introuvable"
    exit 1
fi

go build -o pingpong pingpong.go
chmod +x pingpong

echo ""
echo "=== Copie sur les nœuds ==="
scp pingpong $NODE1:~/pingpong
scp pingpong $NODE2:~/pingpong

echo ""
echo "✅ Configuration terminée!"