#!/bin/bash
#
# Script de TEST LOCAL - Vérifie que tout fonctionne avant G5K
# Usage: ./test_local.sh [num_workers]
#

set -e

NUM_WORKERS=${1:-2}
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_ROOT"

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║                    TEST LOCAL                                  ║"
echo "╠════════════════════════════════════════════════════════════════╣"
echo "║ Workers: $NUM_WORKERS"
echo "║ Projet : $PROJECT_ROOT"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""

# Nettoyage initial
echo "[1/6] Nettoyage..."
pkill -f 'master/main' 2>/dev/null || true
pkill -f 'worker/main' 2>/dev/null || true
rm -f *.idx results/test_local.csv
sleep 1

# Compilation
echo "[2/6] Compilation..."
go build -o master/main master/*.go
go build -o worker/main worker/*.go
echo "  ✓ Compilation OK"

# Créer les données de test
echo "[3/6] Génération des données..."
mkdir -p ~/data/docs
for i in {1..20}; do
    echo "Ceci est le document numéro $i avec du contenu texte pour tester l'indexation." > ~/data/docs/doc${i}.txt
    echo "Mots additionnels: alpha beta gamma delta epsilon zeta eta theta iota kappa" >> ~/data/docs/doc${i}.txt
done
echo "  ✓ 20 documents créés dans ~/data/docs/"

# Créer le répertoire results
mkdir -p results

# Lancer le master
echo "[4/6] Lancement du master..."
./master/main \
    -makefile Makefile.sample \
    -num-workers $NUM_WORKERS \
    -site local \
    -master-node localhost \
    -worker-nodes "$(seq -s, 0 $((NUM_WORKERS-1)) | sed 's/[0-9]*/worker&/g')" \
    -round 1 \
    -csv results/test_local.csv &
MASTER_PID=$!
echo "  Master PID: $MASTER_PID"

# Attendre que le master écoute
sleep 2
if ! netstat -tuln 2>/dev/null | grep -q :9001; then
    echo "  [ERREUR] Master n'écoute pas sur le port 9001"
    kill $MASTER_PID 2>/dev/null || true
    exit 1
fi
echo "  ✓ Master écoute sur :9001"

# Lancer les workers
echo "[5/6] Lancement de $NUM_WORKERS workers..."
WORKER_PIDS=()
for i in $(seq 0 $((NUM_WORKERS-1))); do
    ./worker/main -id "worker_$i" -master localhost:9001 &
    WORKER_PIDS+=($!)
    echo "  Worker $i PID: ${WORKER_PIDS[$i]}"
done

# Attendre la fin (max 2 minutes)
echo ""
echo "[6/6] Attente de la fin de l'exécution..."
TIMEOUT=120
for t in $(seq 1 $TIMEOUT); do
    if ! ps -p $MASTER_PID > /dev/null 2>&1; then
        echo ""
        echo "  ✓ Exécution terminée en ${t}s"
        break
    fi
    
    # Afficher la progression
    if [ $((t % 10)) -eq 0 ]; then
        echo "  ... ${t}s écoulées"
    fi
    sleep 1
done

# Vérifier si timeout
if ps -p $MASTER_PID > /dev/null 2>&1; then
    echo ""
    echo "  [TIMEOUT] Arrêt forcé après ${TIMEOUT}s"
    kill $MASTER_PID 2>/dev/null || true
    for pid in "${WORKER_PIDS[@]}"; do
        kill $pid 2>/dev/null || true
    done
fi

# Nettoyage des workers restants
for pid in "${WORKER_PIDS[@]}"; do
    kill $pid 2>/dev/null || true
done

echo ""
echo "════════════════════════════════════════════════════════════════"
echo "                      RÉSULTATS"
echo "════════════════════════════════════════════════════════════════"

# Vérifier les fichiers créés
echo ""
echo "Fichiers .idx créés:"
ls -la *.idx 2>/dev/null | head -5 || echo "  (aucun)"
IDX_COUNT=$(ls *.idx 2>/dev/null | wc -l)
echo "  Total: $IDX_COUNT fichiers .idx"

# Vérifier le CSV
echo ""
echo "Fichier CSV:"
if [ -f results/test_local.csv ]; then
    cat results/test_local.csv
    echo ""
    echo "  ✓ CSV généré avec succès"
else
    echo "  [ERREUR] CSV non généré"
    exit 1
fi

# Vérifier le contenu de global.idx
echo ""
echo "Contenu de global.idx (premiers mots):"
if [ -f global.idx ]; then
    head -10 global.idx
    echo "  ... ($(wc -l < global.idx) mots uniques au total)"
else
    echo "  [WARN] global.idx non créé"
fi

echo ""
echo "════════════════════════════════════════════════════════════════"
echo "                    TEST TERMINÉ"
echo "════════════════════════════════════════════════════════════════"

# Nettoyage final
rm -f *.idx
