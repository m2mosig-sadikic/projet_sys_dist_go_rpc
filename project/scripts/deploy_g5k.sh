#!/bin/bash

# Script de déploiement sur Grid5000
# Usage: ./scripts/deploy_g5k.sh [nb_nodes]

set -e

# Configuration
NB_NODES=${1:-4}         # Nombre de nœuds (défaut: 4)
WALLTIME="01:00:00"
PROJECT_DIR="$(pwd)"     # Dossier actuel

echo "🚀 Déploiement sur Grid5000..."
echo "   Nœuds demandés: $NB_NODES"
echo "   Durée: $WALLTIME"

# 1. Vérifier qu'on a déjà une réservation
if [ -z "$OAR_JOB_ID" ]; then
    echo ""
    echo "❌ ERREUR: Pas de réservation active"
    echo ""
    echo "📝 Pour réserver des nœuds, lance d'abord:"
    echo "   oarsub -I -l nodes=$NB_NODES,walltime=$WALLTIME"
    echo ""
    echo "Puis relance ce script depuis la session OAR"
    exit 1
fi

echo "✅ Réservation active: Job $OAR_JOB_ID"

# 2. Récupération de la liste des nœuds
NODES=$(uniq $OAR_NODE_FILE)
MASTER_NODE=$(echo "$NODES" | head -n1)
WORKER_NODES=$(echo "$NODES" | tail -n+2)

echo ""
echo "✅ Nœuds alloués:"
echo "   Master: $MASTER_NODE"
echo "   Workers:"
for worker in $WORKER_NODES; do
    echo "      - $worker"
done
echo ""

# 3. Compilation locale sur le frontend
echo "🔨 Compilation des binaires..."
cd $PROJECT_DIR
make build || { echo "❌ Erreur de compilation"; exit 1; }
echo "✅ Binaires compilés"
echo ""

# 4. Distribution des binaires sur tous les nœuds
echo "📤 Distribution des binaires..."
for node in $NODES; do
    echo "   → $node"
    scp -q worker master launcher $node:~/
done
echo "✅ Binaires distribués"
echo ""

# 5. Démarrage des workers
echo "🚀 Démarrage des workers..."
WORKER_PORT=1234
for worker in $WORKER_NODES; do
    echo "   → Démarrage sur $worker:$WORKER_PORT"
    ssh $worker "nohup ./worker --port $WORKER_PORT --log worker.log > worker_stdout.log 2>&1 &"
done

sleep 3  # Attendre que les workers démarrent
echo "✅ Workers démarrés"
echo ""

# 6. Vérification que les workers écoutent bien
echo "🔍 Vérification des workers..."
for worker in $WORKER_NODES; do
    if ssh $worker "netstat -tln | grep -q :$WORKER_PORT"; then
        echo "   ✅ $worker:$WORKER_PORT OK"
    else
        echo "   ❌ $worker:$WORKER_PORT KO"
    fi
done
echo ""

# 7. Préparation du fichier de configuration
WORKER_LIST="workers.txt"
rm -f $WORKER_LIST
for worker in $WORKER_NODES; do
    echo "$worker:$WORKER_PORT" >> $WORKER_LIST
done

echo "✅ Déploiement terminé !"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📋 Workers disponibles (voir workers.txt):"
cat $WORKER_LIST
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "▶️  Pour tester manuellement:"
FIRST_WORKER=$(head -n1 $WORKER_LIST)
echo "   ./master --host $FIRST_WORKER --cmd 'uname -a'"
echo ""
echo "▶️  Pour lancer les benchmarks:"
echo "   ./scripts/bench_latency.sh"
echo ""
echo "▶️  Pour arrêter les workers:"
echo "   ./scripts/stop_workers.sh"