#!/bin/bash
# Script MASTER : Automatisation complète de l'étape 5
# Usage: ./master.sh

set -e

clear

cat << "EOF"
╔══════════════════════════════════════════════╗
║   AUTOMATISATION COMPLÈTE - ÉTAPE 5          ║
║   Projet Systèmes Distribués - Go RPC        ║
║   Ping-Pong Performance Measurement          ║
╚══════════════════════════════════════════════╝
EOF

echo ""

# Vérifier qu'on est dans une session OAR
if [ -z "$OAR_FILE_NODES" ]; then
    echo "❌ ERREUR: Vous devez d'abord réserver des nœuds OAR"
    echo ""
    echo "Étapes à suivre:"
    echo "  1. ssh votre-login@access.grid5000.fr"
    echo "  2. ssh nancy"
    echo "  3. oarsub -l /nodes=2,walltime=01:00:00 -I"
    echo "  4. git clone https://gitlab.ensimag.fr/sadikic/projet_sys_dist_go_rpc.git"
    echo "  5. cd projet_sys_dist_go_rpc/scripts"
    echo "  6. ./master.sh"
    echo ""
    exit 1
fi

echo "✅ Session OAR détectée"
echo "   Job ID: $OAR_JOB_ID"
echo ""

# Fonction pour afficher les étapes
run_step() {
    local step_num=$1
    local step_title=$2
    local step_script=$3
    
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "📍 ÉTAPE $step_num/4: $step_title"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    
    if [ -f "$step_script" ]; then
        bash "$step_script" "${@:4}"
    else
        echo "❌ Erreur: Script $step_script introuvable"
        exit 1
    fi
    
    echo ""
    echo "✅ Étape $step_num terminée"
    echo ""
    sleep 2
}

# Étape 1: Configuration
run_step 1 "Configuration de l'environnement" "./1_setup_g5k.sh"

# Étape 2: Exécution des expériences
run_step 2 "Lancement des expériences" "./2_run_experiments.sh"

# Trouver le dernier répertoire de résultats
LATEST_RESULTS=$(ls -td results_* 2>/dev/null | head -1)

if [ -z "$LATEST_RESULTS" ]; then
    echo "❌ ERREUR: Aucun répertoire de résultats trouvé"
    exit 1
fi

echo "📂 Répertoire de résultats: $LATEST_RESULTS"

# Étape 3: Collecte des résultats
run_step 3 "Collecte et formatage des résultats" "./3_collect_results.sh" "$LATEST_RESULTS"

# Étape 4: Génération des courbes (si R est disponible)
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📍 ÉTAPE 4/4: Génération des courbes"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

if command -v Rscript &> /dev/null; then
    echo "✅ R est installé"
    Rscript 4_generate_plots.R "$LATEST_RESULTS"
    echo ""
    echo "✅ Étape 4 terminée"
else
    echo "⚠️  Avertissement: R n'est pas disponible"
    echo ""
    echo "Pour générer les courbes manuellement:"
    echo "  module load R"
    echo "  Rscript 4_generate_plots.R $LATEST_RESULTS"
fi

echo ""
echo "╔══════════════════════════════════════════════╗"
echo "║        ✅ PIPELINE COMPLET TERMINÉ          ║"
echo "╚══════════════════════════════════════════════╝"
echo ""
echo "📁 Tous les résultats sont dans: $LATEST_RESULTS/"
echo ""
echo "📄 Fichiers générés:"
echo "   ├── experiment_info.txt      : Informations sur l'expérience"
echo "   ├── raw_size_*.txt           : Résultats bruts (par taille)"
echo "   ├── summary.csv              : Données en format CSV"
echo "   ├── statistics.txt           : Résumé statistique"
echo "   └── *.png                    : Graphiques de performance"
echo ""
echo "📊 Pour consulter les statistiques:"
echo "   cat $LATEST_RESULTS/statistics.txt"
echo ""
echo "🖼️  Pour voir les graphiques:"
echo "   ls $LATEST_RESULTS/*.png"
echo ""
echo "📥 Pour récupérer les résultats sur votre machine locale:"
echo "   scp -r votre-login@access.grid5000.fr:~/projet_sys_dist_go_rpc/scripts/$LATEST_RESULTS ./resultats/"
echo ""
