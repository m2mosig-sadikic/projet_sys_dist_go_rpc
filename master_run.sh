#!/bin/bash

# master_run.sh - Script maître pour automatiser toute l'expérimentation
# Lance la réservation, les tests, l'analyse et génère le rapport final

set -e

# ============================================================================
# CONFIGURATION
# ============================================================================

SITE="nantes"
RESULTS_BASE_DIR="experiments"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
EXPERIMENT_NAME="pingpong_$TIMESTAMP"
EXPERIMENT_DIR="$RESULTS_BASE_DIR/$EXPERIMENT_NAME"

# ============================================================================
# COULEURS POUR L'AFFICHAGE
# ============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${BLUE}[INFO]${NC} $*"
}

log_success() {
    echo -e "${GREEN}[✓]${NC} $*"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $*"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $*"
}

# ============================================================================
# VÉRIFICATIONS PRÉALABLES
# ============================================================================

check_environment() {
    log_info "Vérification de l'environnement Grid5000..."

    # Vérifier les fichiers nécessaires
    if [ ! -f "pingpong.go" ]; then
        log_error "pingpong.go non trouvé dans le répertoire courant"
        exit 1
    fi

    # Vérifier R (optionnel, installation automatique possible)
    if ! command -v Rscript &> /dev/null; then
        log_warning "R n'est pas installé. Les graphiques ne seront pas générés automatiquement."
        log_warning "Vous pouvez installer R avec: module load r"
    fi

    log_success "Environnement OK"
}

# ============================================================================
# DÉTECTION DU MODE D'EXÉCUTION
# ============================================================================

detect_execution_mode() {
    log_info "Détection du mode d'exécution..."
    
    # Vérifier si on est déjà dans un job OAR (session interactive)
    if [ -n "$OAR_JOB_ID" ] && [ -n "$OAR_FILE_NODES" ]; then
        log_success "Mode détecté: Session interactive OAR (Job ID: $OAR_JOB_ID)"
        EXECUTION_MODE="interactive"
        
        # Récupérer les nœuds depuis OAR_FILE_NODES
        NODES=($(cat "$OAR_FILE_NODES" | uniq))
        
        if [ ${#NODES[@]} -lt 2 ]; then
            log_error "Nombre de nœuds insuffisant: ${#NODES[@]} (minimum 2 requis)"
            log_info "Nœuds disponibles:"
            cat "$OAR_FILE_NODES"
            exit 1
        fi
        
        NODE1=${NODES[0]}
        NODE2=${NODES[1]}
        
        log_success "Nœuds détectés: $NODE1, $NODE2"
        return 0
    else
        log_success "Mode détecté: Soumission de job"
        EXECUTION_MODE="batch"
        return 0
    fi
}

# ============================================================================
# CRÉATION DE LA STRUCTURE DE PROJET
# ============================================================================

setup_project_structure() {
    log_info "Création de la structure du projet..."

    mkdir -p "$EXPERIMENT_DIR"/{raw_results,plots,scripts,logs}

    # Copier les scripts
    cp pingpong.go "$EXPERIMENT_DIR/"
    cp run_experiments.sh "$EXPERIMENT_DIR/scripts/" 2>/dev/null || true
    cp analyse_results.R "$EXPERIMENT_DIR/scripts/" 2>/dev/null || true

    # Sauvegarder les informations sur les nœuds
    if [ "$EXECUTION_MODE" = "interactive" ]; then
        echo "$NODE1" > "$EXPERIMENT_DIR/node1.txt"
        echo "$NODE2" > "$EXPERIMENT_DIR/node2.txt"
        echo "$OAR_JOB_ID" > "$EXPERIMENT_DIR/job_id.txt"
    fi

    log_success "Structure créée dans: $EXPERIMENT_DIR"
}

# ============================================================================
# RÉSERVATION ET CONFIGURATION DES NŒUDS (MODE BATCH)
# ============================================================================

reserve_and_setup_nodes() {
    if [ "$EXECUTION_MODE" = "interactive" ]; then
        log_info "Mode interactif: utilisation des nœuds déjà réservés"
        return 0
    fi
    
    log_info "Réservation de 2 nœuds sur $SITE..."

    # Lancer la réservation
    JOB_OUTPUT=$(oarsub -l "/nodes=2,walltime=05:00:00" "sleep 7200" 2>&1)

    if echo "$JOB_OUTPUT" | grep -q "OAR_JOB_ID"; then
        JOB_ID=$(echo "$JOB_OUTPUT" | grep "OAR_JOB_ID" | cut -d'=' -f2)
        log_success "Job réservé avec ID: $JOB_ID"
        echo "$JOB_ID" > "$EXPERIMENT_DIR/job_id.txt"
    else
        log_error "Échec de la réservation"
        echo "$JOB_OUTPUT"
        exit 1
    fi

    # Attendre que les nœuds soient prêts
    log_info "Attente de l'allocation des nœuds..."
    sleep 30

    # Récupérer les noms des nœuds
    NODES=($(oarstat -j "$JOB_ID" -p | jq -r '.assigned_network_address[]' | sort -u))

    if [ ${#NODES[@]} -ne 2 ]; then
        log_error "Nombre de nœuds incorrect: ${#NODES[@]} au lieu de 2"
        exit 1
    fi

    NODE1=${NODES[0]}
    NODE2=${NODES[1]}

    log_success "Nœuds alloués: $NODE1, $NODE2"
    echo "$NODE1" > "$EXPERIMENT_DIR/node1.txt"
    echo "$NODE2" > "$EXPERIMENT_DIR/node2.txt"
}

# ============================================================================
# DÉPLOIEMENT DU CODE
# ============================================================================

deploy_code() {
    log_info "Déploiement du code sur les nœuds..."

    # Copier le code source
    for node in "$NODE1" "$NODE2"; do
        scp -o StrictHostKeyChecking=no pingpong.go "$node:~/" &
    done
    wait

    # Compiler sur NODE1
    log_info "Compilation du programme..."
    ssh -o StrictHostKeyChecking=no "$NODE1" << 'EOF'
module load go/1.18 2>/dev/null || module load go 2>/dev/null || true
cd ~
go build -o pingpong pingpong.go
chmod +x pingpong
EOF

    # Copier le binaire vers NODE2
    ssh -o StrictHostKeyChecking=no "$NODE1" "scp -o StrictHostKeyChecking=no ~/pingpong $NODE2:~/"

    log_success "Code déployé et compilé"
}

# ============================================================================
# EXÉCUTION DES TESTS
# ============================================================================

run_tests() {
    log_info "Exécution des tests de performance..."

    # Tailles à tester
    SIZES=(
    1
    64
    256
    1024
    4096
    16384
    65536
    262144
    1048576
    4194304
    16777216
    67108864
    268435456
    536870912
    1073741824       # 1 GB
    2147483648       # 2 GB
    4294967296       # 4 GB
    )


    ITERATIONS=30
    WARMUP=5

    # Phase 1: Mesure du RTT avec size=1
    log_info "Phase 1: Mesure du RTT (size=1)..."

    ssh -o StrictHostKeyChecking=no "$NODE1" "~/pingpong -listen 0.0.0.0:9000" > /dev/null 2>&1 &
    SERVER_PID=$!
    sleep 3

    RTT_OUTPUT="$EXPERIMENT_DIR/raw_results/size_0000000001.txt"
    ssh -o StrictHostKeyChecking=no "$NODE2" "~/pingpong -listen 0.0.0.0:9001 -target $NODE1:9000 -size 1 -iters $ITERATIONS -warmup $WARMUP" > "$RTT_OUTPUT" 2>&1

    kill $SERVER_PID 2>/dev/null || ssh -o StrictHostKeyChecking=no "$NODE1" "pkill -f 'pingpong.*9000'" 2>/dev/null
    sleep 2

    # Extraire le RTT
    RTT_VALUE=$(grep "Avg (t2-t1):" "$RTT_OUTPUT" | awk '{print $3}')
    log_success "RTT mesuré: $RTT_VALUE"
    echo "$RTT_VALUE" > "$EXPERIMENT_DIR/rtt.txt"

    # Phase 2: Tests pour toutes les tailles
    log_info "Phase 2: Tests pour toutes les tailles..."

    local total=${#SIZES[@]}
    local current=0

    for size in "${SIZES[@]}"; do
        current=$((current + 1))

        log_info "[$current/$total] Test pour taille: $size bytes"

        # Formater le nom de fichier
        size_padded=$(printf "%010d" "$size")
        output_file="$EXPERIMENT_DIR/raw_results/size_${size_padded}.txt"

        # Lancer le serveur
        ssh -o StrictHostKeyChecking=no "$NODE1" "~/pingpong -listen 0.0.0.0:9000" > /dev/null 2>&1 &
        SERVER_PID=$!
        sleep 2

        # Lancer le client
        local cmd="~/pingpong -listen 0.0.0.0:9001 -target $NODE1:9000 -size $size -iters $ITERATIONS -warmup $WARMUP"
        if [ "$size" -gt 1 ]; then
            cmd="$cmd -rtt $RTT_VALUE"
        fi

        ssh -o StrictHostKeyChecking=no "$NODE2" "$cmd" > "$output_file" 2>&1
        local exit_code=$?

        # Arrêter le serveur
        kill $SERVER_PID 2>/dev/null || ssh -o StrictHostKeyChecking=no "$NODE1" "pkill -f 'pingpong.*9000'" 2>/dev/null
        sleep 2

        if [ $exit_code -eq 0 ]; then
            log_success "  Test réussi pour taille=$size"
        else
            log_error "  Test échoué pour taille=$size"
        fi
    done

    log_success "Tous les tests terminés"
}

# ============================================================================
# TRAITEMENT DES RÉSULTATS
# ============================================================================

process_results() {
    log_info "Traitement des résultats bruts..."

    cd "$EXPERIMENT_DIR"

    # Créer le CSV des résultats
    CSV_FILE="results_summary.csv"
    echo "size_bytes,iteration,rtt_us,latency_us,throughput_mbps" > "$CSV_FILE"

    for raw_file in raw_results/size_*.txt; do
        if [ ! -f "$raw_file" ]; then
            continue
        fi

        size=$(basename "$raw_file" .txt | sed 's/size_0*//')

        # Extraire les temps individuels
        grep -E "^[0-9]+:" "$raw_file" | while read -r line; do
            iter=$(echo "$line" | cut -d: -f1 | xargs)
            time_str=$(echo "$line" | cut -d: -f2 | xargs)

            # Convertir en microsecondes
            if echo "$time_str" | grep -q "µs"; then
                time_us=$(echo "$time_str" | sed 's/µs//' | xargs)
            elif echo "$time_str" | grep -q "ms"; then
                time_ms=$(echo "$time_str" | sed 's/ms//' | xargs)
                time_us=$(echo "$time_ms * 1000" | bc -l 2>/dev/null || echo "0")
            elif echo "$time_str" | grep -q "s"; then
                time_s=$(echo "$time_str" | sed 's/s//' | xargs)
                time_us=$(echo "$time_s * 1000000" | bc)
            else
                time_us="$time_str"
            fi

            # Calculer latence
            latency_us=$(echo "scale=3; $time_us / 2" | bc)

            # Calculer throughput
            throughput=""
            if [ "$size" -gt 1 ]; then
                if [ "$time_us" != "0" ]; then 
throughput=$(echo "scale=3; ($size * 8) / $time_us" | bc -l) 
 fi
            fi

            echo "$size,$iter,$time_us,$latency_us,$throughput" >> "$CSV_FILE"
        done
    done

    log_success "Résultats traités: $CSV_FILE"
}

# ============================================================================
# GÉNÉRATION DES GRAPHIQUES
# ============================================================================

generate_plots() {
    log_info "Génération des graphiques..."

    cd "$EXPERIMENT_DIR"

    # 1) Vérifier que le script Python existe dans $HOME
    if [ ! -f "$HOME/analyse_results.py" ]; then
        log_error "Script analyse_results.py introuvable dans \$HOME"
        return 1
    fi

    # 2) Vérifier Python
    if ! command -v python3 &> /dev/null; then
        log_warning "Python3 non trouvé. Chargement du module..."
        module load python 2>/dev/null || {
            log_error "Impossible de charger Python. Analyse impossible."
            return 1
        }
    fi

    # 3) Exécuter le script Python d’analyse
    python3 "$HOME/analyse_results.py" "$(pwd)" 2>&1 | tee logs/analysis.log

    # 4) Déplacer les plots s’il y en a
    mkdir -p plots
    mv *.png plots/ 2>/dev/null || true

    log_success "Graphiques générés dans plots/"
}
# ============================================================================
# GÉNÉRATION DU RAPPORT FINAL
# ============================================================================

generate_final_report() {
    log_info "Génération du rapport final..."

    cd ""$HOME/$RESULTS_BASE_DIR/$EXPERIMENT_NAME""

    REPORT_FILE="RAPPORT_FINAL.md"

    cat > "$REPORT_FILE" << EOF
# Rapport d'Expérimentation - Ping-Pong RPC sur Grid5000

**Date**: $(date '+%Y-%m-%d %H:%M:%S')
**Site**: $SITE
**Nœuds**: $(cat node1.txt), $(cat node2.txt)
**Expérimentation**: $EXPERIMENT_NAME

---

## 1. Configuration

- **Nombre de nœuds**: 2
- **Technologie**: Go RPC
- **Itérations par test**: 30 (+ 5 warmup)
- **Tailles testées**: 1B à 1GB (15 tailles)

## 2. Résultats

### RTT mesuré
\`\`\`
$(cat rtt.txt 2>/dev/null || echo "N/A")
\`\`\`

Voir les autres fichiers pour les résultats détaillés.
EOF

    log_success "Rapport final généré: $REPORT_FILE"
}

# ============================================================================
# NETTOYAGE
# ============================================================================

cleanup() {
    log_info "Nettoyage des ressources..."

    # En mode interactif, on ne libère PAS le job (l'utilisateur le fait manuellement)
    if [ "$EXECUTION_MODE" = "batch" ] && [ -f "$EXPERIMENT_DIR/job_id.txt" ]; then
        JOB_ID=$(cat "$EXPERIMENT_DIR/job_id.txt")
        log_info "Libération du job $JOB_ID"
        oardel "$JOB_ID" 2>/dev/null || true
    fi

    log_success "Nettoyage terminé"
}

# ============================================================================
# FONCTION PRINCIPALE
# ============================================================================

main() {
    echo ""
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║         EXPÉRIMENTATION PING-PONG RPC - GRID5000              ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""

    # Détection du mode
    detect_execution_mode

    # Vérifications
    check_environment

    # Setup
    setup_project_structure

    # Réservation (seulement en mode batch)
    reserve_and_setup_nodes

    # Déploiement
    deploy_code

    # Tests
    run_tests

    # Traitement
    process_results

    # Analyse
    generate_plots || log_warning "Génération des graphiques échouée (peut être fait manuellement)"

    # Rapport
    generate_final_report

    echo ""
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║                   EXPÉRIMENTATION TERMINÉE                     ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    log_success "Tous les résultats sont dans: $EXPERIMENT_DIR"
    echo ""
    echo "Fichiers importants:"
    echo "  - results_summary.csv      : Données brutes"
    echo "  - RAPPORT_FINAL.md         : Rapport complet"
    echo "  - plots/                   : Tous les graphiques"
    echo ""
    
    if [ "$EXECUTION_MODE" = "interactive" ]; then
        log_info "Mode interactif: les nœuds restent réservés jusqu'à la fin de votre session"
    fi
}

# Gestion des signaux pour nettoyage (seulement en mode batch)
if [ "$EXECUTION_MODE" = "batch" ]; then
    trap cleanup EXIT INT TERM
fi

# Exécuter
main "$@"

