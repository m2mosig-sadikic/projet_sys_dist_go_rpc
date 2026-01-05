#!/bin/bash
#
# Script de lancement simple sur Grid5000
# Usage: ./run_g5k.sh <master_node> <worker_node1> [worker_node2 ...]
#

set -e

MASTER_NODE=$1
shift
WORKER_NODES=("$@")

MASTER_PORT=9001
MAKEFILE="Makefile.sample"
DEPLOY_DIR="\$HOME/appli_dist"

if [ -z "$MASTER_NODE" ] || [ ${#WORKER_NODES[@]} -eq 0 ]; then
    echo "Usage: $0 <master_node> <worker_node1> [worker_node2 ...]"
    exit 1
fi

echo "[INFO] Déploiement sur Grid5000"
echo "  Master: $MASTER_NODE"
echo "  Workers: ${#WORKER_NODES[@]}"

# Compilation locale
echo "[INFO] Compilation..."
cd "$(dirname "$0")/.."
go build -o master/main master/*.go
go build -o worker/main worker/*.go

# Déploiement master
echo "[INFO] Déploiement master..."
ssh "$MASTER_NODE" "mkdir -p \$HOME/appli_dist/{master,worker}" 2>/dev/null || true
scp master/main "$MASTER_NODE:\$HOME/appli_dist/master/" > /dev/null
scp "$MAKEFILE" "$MASTER_NODE:\$HOME/appli_dist/" > /dev/null

# Déploiement workers
for WORKER in "${WORKER_NODES[@]}"; do
    echo "[INFO] Déploiement worker: $WORKER"
    ssh "$WORKER" "mkdir -p \$HOME/appli_dist/worker" 2>/dev/null || true
    scp worker/main "$WORKER:\$HOME/appli_dist/worker/" > /dev/null
done

# Génération des données sur toutes les machines
echo "[INFO] Génération des données..."
for NODE in "$MASTER_NODE" "${WORKER_NODES[@]}"; do
    ssh "$NODE" "mkdir -p ~/data/docs && cd ~/data/docs && for i in {1..20}; do echo 'test data document \$i' > doc\${i}.txt; done" 2>/dev/null
done

# Récupérer l'IP du master
MASTER_IP=$(ssh "$MASTER_NODE" "hostname -I | awk '{print \$1}'")
echo "[INFO] Master IP: $MASTER_IP"

# Lancer le master
echo "[INFO] Lancement du master..."
ssh "$MASTER_NODE" "cd \$HOME/appli_dist && nohup ./master/main \
    -port $MASTER_PORT \
    -makefile $MAKEFILE \
    -num-workers ${#WORKER_NODES[@]} \
    > master.log 2>&1 &"

sleep 3

# Vérifier que le master écoute
LISTENING=$(ssh "$MASTER_NODE" "netstat -tuln | grep :$MASTER_PORT || echo 'NOT_LISTENING'")
if echo "$LISTENING" | grep -q "NOT_LISTENING"; then
    echo "[ERREUR] Master n'écoute pas"
    ssh "$MASTER_NODE" "cat \$HOME/appli_dist/master.log"
    exit 1
fi
echo "[OK] Master écoute"

# Lancer les workers avec ssh -f (détachement immédiat)
echo "[INFO] Lancement des workers..."
for i in "${!WORKER_NODES[@]}"; do
    WORKER=${WORKER_NODES[$i]}
    WORKER_ID="worker_${i}"
    
    echo "  Worker $i: $WORKER"
    ssh -f "$WORKER" "cd \$HOME/appli_dist && nohup ./worker/main \
        -id $WORKER_ID \
        -master $MASTER_IP:$MASTER_PORT \
        > worker_${i}.log 2>&1 &"
done

echo "[OK] Système lancé"
echo ""
echo "Commandes utiles:"
echo "  ssh $MASTER_NODE 'tail -f \$HOME/appli_dist/master.log'"
echo "  ssh $MASTER_NODE 'pkill -f master/main'"
echo "  for w in ${WORKER_NODES[@]}; do ssh \$w 'pkill -f worker/main'; done"
