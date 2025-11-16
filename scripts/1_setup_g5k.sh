#!/bin/bash
# Script 1 : Configuration pour Grid5000
# Usage: ./1_setup_g5k.sh

set -e

echo "============================================"
echo "  SCRIPT 1 : CONFIGURATION"
echo "============================================"

# Vérifier qu'on est bien sur Grid5000
if [ -z "$OAR_FILE_NODES" ]; then
    echo "❌ Erreur: Ce script doit être exécuté depuis une réservation OAR"
    echo ""
    echo "Étapes à suivre:"
    echo "  1. ssh votre-login@access.grid5000.fr"
    echo "  2. ssh nancy"
    echo "  3. oarsub -l /nodes=2,walltime=01:00:00 -I"
    echo "  4. cd ~ && git clone https://gitlab.ensimag.fr/sadikic/projet_sys_dist_go_rpc.git"
    echo "  5. cd projet_sys_dist_go_rpc/scripts"
    echo "  6. ./1_setup_g5k.sh"
    exit 1
fi

# Récupérer les nœuds uniques
NODES=($(cat $OAR_FILE_NODES | uniq))
NODE1=${NODES[0]}
NODE2=${NODES[1]}

echo ""
echo "Nœuds réservés:"
echo "  NODE1: $NODE1"
echo "  NODE2: $NODE2"
echo ""

# Sauvegarder les nœuds
echo "$NODE1" > nodes.txt
echo "$NODE2" >> nodes.txt

# Charger Go
echo "=== Chargement du module Go ==="
module load go/1.18 2>/dev/null || module load go 2>/dev/null || true
go version

# Aller au répertoire racine du projet
cd ..

# Vérifier qu'on est sur la bonne branche
CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
echo "Branche actuelle: $CURRENT_BRANCH"

if [ "$CURRENT_BRANCH" != "pingpong-GoRPC" ]; then
    echo "⚠️  Attention: pas sur la branche pingpong-GoRPC"
    echo "   Tentative de checkout..."
    git checkout pingpong-GoRPC 2>/dev/null || echo "   Branche non trouvée, on continue..."
fi

# Compiler le programme
echo ""
echo "=== Compilation du programme pingpong ==="
if [ ! -f "pingpong.go" ]; then
    echo "❌ Erreur: pingpong.go introuvable"
    echo "   Vérifiez que vous êtes dans le bon répertoire"
    exit 1
fi

go build -o pingpong pingpong.go
chmod +x pingpong
ls -lh pingpong

# Copier le binaire sur le second nœud
echo ""
echo "=== Copie du binaire sur $NODE2 ==="
scp pingpong $NODE2:~/pingpong

# Copier aussi sur NODE1 pour être sûr
echo "=== Copie du binaire sur $NODE1 ==="
scp pingpong $NODE1:~/pingpong

echo ""
echo "✅ Configuration terminée avec succès!"
echo ""
echo "Fichiers créés:"
echo "  - scripts/nodes.txt : Liste des nœuds"
echo "  - pingpong : Binaire compilé"
echo ""
echo "Prochaine étape:"
echo "  cd scripts && ./2_run_experiments.sh"
