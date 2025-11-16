#!/bin/bash
# Script 2 : Lancement des expériences
# Usage: ./2_run_experiments.sh

set -e

echo "============================================"
echo "  SCRIPT 2 : LANCEMENT DES EXPÉRIENCES"
echo "============================================"

# Vérifier que nodes.txt existe
if [ ! -f "nodes.txt" ]; then
    echo "❌ Erreur: fichier nodes.txt introuvable"
    echo "   Exécutez d'abord: ./1_setup_g5k.sh"
    exit 1
fi

# Charger les nœuds
NODE1=$(sed -n '1p' nodes.txt)
NODE2=$(sed -n '2p' nodes.txt)

echo ""
echo "Nœuds utilisés:"
echo "  NODE1 (serveur): $NODE1"
echo "  NODE2 (client):  $NODE2"
echo ""

# Créer le répertoire de résultats avec timestamp
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
RESULTS_DIR="results_${TIMESTAMP}"
mkdir -p "$RESULTS_DIR"

echo "📁 Résultats sauvegardés dans: $RESULTS_DIR"
echo ""

# Sauvegarder les informations de l'expérience
cd ..
GIT_SHA=$(git rev-parse HEAD 2>/dev/null || echo "unknown")
GIT_BRANCH=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
cd scripts

cat > "$RESULTS_DIR/experiment_info.txt" << EOF
==============================================
INFORMATIONS SUR L'EXPÉRIENCE
==============================================
Date: $(date)
Git SHA: $GIT_SHA
Git Branch: $GIT_BRANCH
Node 1: $NODE1
Node 2: $NODE2
User: $(whoami)
Working Directory: $(pwd)
==============================================
EOF

# Tailles à tester (en octets)
# 1 byte, 1KB, 10KB, 100KB, 1MB, 10MB
SIZES=(1 1024 10240 102400 1048576 10485760)

# Paramètres des tests
ITERATIONS=50
WARMUP=5

echo "=== Configuration des tests ==="
echo "Tailles: ${SIZES[@]}"
echo "Itérations par taille: $ITERATIONS"
echo "Warmup: $WARMUP"
echo ""

# Charger Go sur les deux nœuds
ssh $NODE1 "module load go/1.18 2>/dev/null || module load go 2>/dev/null || true" || true
ssh $NODE2 "module load go/1.18 2>/dev/null || module load go 2>/dev/null || true" || true

# S'assurer que le binaire est présent
if ! ssh $NODE1 "[ -f ~/pingpong ]"; then
    echo "❌ Erreur: pingpong introuvable sur $NODE1"
    exit 1
fi

if ! ssh $NODE2 "[ -f ~/pingpong ]"; then
    echo "❌ Erreur: pingpong introuvable sur $NODE2"
    exit 1
fi

# Tuer tout processus pingpong existant
echo "=== Nettoyage des processus existants ==="
ssh $NODE1 "pkill -f pingpong" 2>/dev/null || true
ssh $NODE2 "pkill -f pingpong" 2>/dev/null || true
sleep 2

# Lancer le serveur sur NODE1
echo "=== Démarrage du serveur sur $NODE1:9000 ==="
ssh $NODE1 "cd ~ && nohup ./pingpong -listen 0.0.0.0:9000 > /tmp/pingpong_server.log 2>&1 &"
sleep 3

# Vérifier que le serveur tourne
if ! ssh $NODE1 "pgrep -f 'pingpong -listen'"; then
    echo "❌ Erreur: Le serveur n'a pas démarré"
    ssh $NODE1 "cat /tmp/pingpong_server.log" || true
    exit 1
fi

echo "✅ Serveur démarré"
echo ""
echo "============================================"
echo "  DÉBUT DES MESURES"
echo "============================================"
echo ""

# Variable pour stocker le RTT de size=1
RTT_SIZE1=""

# Boucle sur les différentes tailles
for SIZE in "${SIZES[@]}"; do
    echo "=========================================="
    echo "Test avec SIZE = $SIZE octets"
    echo "=========================================="
    
    if [ $SIZE -eq 1 ]; then
        # Cas spécial pour size=1 : mesurer le RTT
        echo "📊 Mesure du RTT (Round-Trip Time)..."
        
        OUTPUT=$(ssh $NODE2 "cd ~ && ./pingpong -listen 0.0.0.0:9001 -target $NODE1:9000 -size $SIZE -iters $ITERATIONS -warmup $WARMUP" 2>&1)
        
        echo "$OUTPUT" > "$RESULTS_DIR/raw_size_${SIZE}.txt"
        
        # Afficher un résumé
        echo "$OUTPUT" | grep -E "(Results for|Avg|RTT=|Latency=)" || echo "$OUTPUT" | tail -10
        
        # Extraire le RTT moyen
        RTT_SIZE1=$(echo "$OUTPUT" | grep "Avg (t2-t1):" | awk '{print $3}')
        
        if [ -z "$RTT_SIZE1" ]; then
            echo "❌ Erreur: Impossible d'extraire le RTT"
            echo "Sortie complète:"
            echo "$OUTPUT"
            exit 1
        fi
        
        echo ""
        echo "✅ RTT mesuré: $RTT_SIZE1"
        echo "$RTT_SIZE1" > "$RESULTS_DIR/rtt_size1.txt"
        
    else
        # Pour les autres tailles: utiliser le RTT mesuré
        if [ -z "$RTT_SIZE1" ]; then
            echo "❌ Erreur: RTT non mesuré. Exécutez d'abord le test avec size=1"
            exit 1
        fi
        
        echo "📊 Mesure du débit avec RTT=$RTT_SIZE1..."
        
        OUTPUT=$(ssh $NODE2 "cd ~ && ./pingpong -listen 0.0.0.0:9001 -target $NODE1:9000 -size $SIZE -iters $ITERATIONS -warmup $WARMUP -rtt $RTT_SIZE1" 2>&1)
        
        echo "$OUTPUT" > "$RESULTS_DIR/raw_size_${SIZE}.txt"
        
        # Afficher un résumé
        echo "$OUTPUT" | grep -E "(Results for|Avg|Throughput)" || echo "$OUTPUT" | tail -10
    fi
    
    echo ""
    sleep 2
done

echo "=========================================="
echo "  ✅ TOUTES LES MESURES TERMINÉES"
echo "=========================================="
echo ""
echo "Résultats sauvegardés dans: $RESULTS_DIR/"
echo ""

# Arrêter le serveur
echo "=== Arrêt du serveur ==="
ssh $NODE1 "pkill -f 'pingpong -listen'" || true
ssh $NODE2 "pkill -f pingpong" || true

echo ""
echo "Fichiers générés:"
ls -lh "$RESULTS_DIR"
echo ""
echo "Prochaine étape:"
echo "  ./3_collect_results.sh $RESULTS_DIR"
