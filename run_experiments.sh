#!/bin/bash
# run_experiments.sh - Script principal pour automatiser les expérimentations sur Grid5000

set -e  # Arrêt en cas d'erreur

# ============================================================================
# CONFIGURATION
# ============================================================================
SITE="nancy"                    # Site Grid5000 à utiliser
WALLTIME="02:00:00"            # Durée de réservation
NUM_NODES=2                     # Nombre de nœuds
RESULTS_DIR="results_$(date +%Y%m%d_%H%M%S)"
LOG_FILE="experiment.log"

# Tailles de messages à tester (en bytes)
# De petits messages (1B) à très grands messages (2GB)
MESSAGE_SIZES=(
    1                # 1 byte - pour mesure RTT/latence
    64               # 64 bytes
    256              # 256 bytes
    1024             # 1 KB
    4096             # 4 KB
    16384            # 16 KB
    65536            # 64 KB
    262144           # 256 KB
    1048576          # 1 MB
    4194304          # 4 MB
    16777216         # 16 MB
    67108864         # 64 MB
    268435456        # 256 MB
    536870912        # 512 MB
    1073741824       # 1 GB
    2147483648       # 2 GB
    4294967296       # 4 GB
)


ITERATIONS=30                   # Nombre d'itérations par test (min 30 pour IC)
WARMUP=5                        # Itérations de chauffe

# ============================================================================
# FONCTIONS UTILITAIRES
# ============================================================================

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

log_error() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: $*" | tee -a "$LOG_FILE" >&2
}

check_requirements() {
    log "Vérification des prérequis..."

    if [ ! -f "pingpong.go" ]; then
        log_error "pingpong.go non trouvé dans le répertoire courant"
        exit 1
    fi

    if ! command -v oarsub &> /dev/null; then
        log_error "oarsub non disponible. Êtes-vous sur Grid5000 ?"
        exit 1
    fi

    log "Prérequis OK"
}

# ============================================================================
# RÉSERVATION DES NŒUDS
# ============================================================================

reserve_nodes() {
    log "Réservation de $NUM_NODES nœuds sur le site $SITE pour $WALLTIME..."

    # Réservation interactive
    oarsub -l "/nodes=$NUM_NODES,walltime=$WALLTIME" -I &
    OAR_PID=$!

    # Attendre que la réservation soit active
    sleep 10

    if [ ! -f "$OAR_FILE_NODES" ]; then
        log_error "Fichier OAR_FILE_NODES non trouvé. Réservation échouée."
        exit 1
    fi

    # Récupérer les noms des nœuds
    NODES=($(sort -u "$OAR_FILE_NODES"))

    if [ ${#NODES[@]} -ne $NUM_NODES ]; then
        log_error "Nombre de nœuds incorrect: ${#NODES[@]} au lieu de $NUM_NODES"
        exit 1
    fi

    NODE1=${NODES[0]}
    NODE2=${NODES[1]}

    log "Nœuds réservés: $NODE1, $NODE2"
    echo "$NODE1" > "$RESULTS_DIR/node1.txt"
    echo "$NODE2" > "$RESULTS_DIR/node2.txt"
}

# ============================================================================
# INSTALLATION ET DÉPLOIEMENT
# ============================================================================

setup_nodes() {
    log "Configuration des nœuds..."

    for node in "${NODES[@]}"; do
        log "Configuration de $node..."

        # Installer Go si nécessaire
        ssh "$node" "module load go/1.18 2>/dev/null || true" &

    done
    wait

    log "Installation de Go terminée sur tous les nœuds"
}

compile_and_deploy() {
    log "Compilation de pingpong.go..."

    # Compiler sur le premier nœud
    ssh "$NODE1" << 'EOF'
module load go/1.18
cd ~
go build -o pingpong pingpong.go
chmod +x pingpong
EOF

    # Copier vers les autres nœuds
    log "Déploiement du binaire sur les nœuds..."
    for node in "${NODES[@]:1}"; do
        ssh "$NODE1" "scp ~/pingpong $node:~/" &
    done
    wait

    log "Déploiement terminé"
}

copy_source() {
    log "Copie du code source vers les nœuds..."

    for node in "${NODES[@]}"; do
        scp pingpong.go "$node:~/" &
    done
    wait

    log "Code source copié"
}

# ============================================================================
# EXÉCUTION DES TESTS
# ============================================================================

run_single_test() {
    local size=$1
    local rtt_value=$2
    local output_file=$3

    log "Test pour taille=$size bytes..."

    # Lancer le serveur sur NODE1
    ssh "$NODE1" "~/pingpong -listen 0.0.0.0:9000" > /dev/null 2>&1 &
    SERVER_PID=$!
    sleep 2

    # Lancer le client sur NODE2
    local cmd="~/pingpong -listen 0.0.0.0:9001 -target $NODE1:9000 -size $size -iters $ITERATIONS -warmup $WARMUP"

    if [ -n "$rtt_value" ] && [ "$size" -gt 1 ]; then
        cmd="$cmd -rtt $rtt_value"
    fi

    ssh "$NODE2" "$cmd" > "$output_file" 2>&1
    local exit_code=$?

    # Arrêter le serveur
    kill $SERVER_PID 2>/dev/null || true
    sleep 1

    if [ $exit_code -eq 0 ]; then
        log "  ✓ Test réussi pour taille=$size"
        return 0
    else
        log_error "  ✗ Test échoué pour taille=$size"
        return 1
    fi
}

run_all_tests() {
    log "Démarrage des tests de performance..."

    mkdir -p "$RESULTS_DIR/raw"

    # Première étape: mesurer RTT avec size=1
    log "=== PHASE 1: Mesure du RTT (size=1) ==="
    local rtt_file="$RESULTS_DIR/raw/size_0001.txt"

    if ! run_single_test 1 "" "$rtt_file"; then
        log_error "Impossible de mesurer le RTT. Abandon."
        exit 1
    fi

    # Extraire le RTT
    RTT_VALUE=$(grep "Avg (t2-t1):" "$rtt_file" | awk '{print $3}')
    log "RTT mesuré: $RTT_VALUE"
    echo "$RTT_VALUE" > "$RESULTS_DIR/rtt.txt"

    # Deuxième étape: tester toutes les tailles
    log "=== PHASE 2: Tests de performance pour toutes les tailles ==="

    local total=${#MESSAGE_SIZES[@]}
    local current=0

    for size in "${MESSAGE_SIZES[@]}"; do
        current=$((current + 1))
        log "[$current/$total] Taille: $size bytes"

        # Formater le nom de fichier avec padding
        local size_padded=$(printf "%010d" "$size")
        local output_file="$RESULTS_DIR/raw/size_${size_padded}.txt"

        # Retry logic en cas d'échec
        local retry=0
        local max_retries=3

        while [ $retry -lt $max_retries ]; do
            if run_single_test "$size" "$RTT_VALUE" "$output_file"; then
                break
            else
                retry=$((retry + 1))
                if [ $retry -lt $max_retries ]; then
                    log "  Nouvelle tentative ($retry/$max_retries)..."
                    sleep 5
                else
                    log_error "  Échec après $max_retries tentatives"
                fi
            fi
        done

        # Petit délai entre les tests
        sleep 2
    done

    log "Tous les tests terminés"
}

# ============================================================================
# TRAITEMENT DES RÉSULTATS
# ============================================================================

process_results() {
    log "Traitement des résultats bruts..."

    # Créer le fichier CSV des résultats
    local csv_file="$RESULTS_DIR/results_summary.csv"
    echo "size_bytes,iteration,rtt_us,latency_us,throughput_mbps" > "$csv_file"

    for raw_file in "$RESULTS_DIR"/raw/size_*.txt; do
        if [ ! -f "$raw_file" ]; then
            continue
        fi

        local size=$(basename "$raw_file" .txt | sed 's/size_0*//')

        # Extraire les temps individuels
        grep -E "^[0-9]+:" "$raw_file" | while read -r line; do
            local iter=$(echo "$line" | cut -d: -f1 | xargs)
            local time_str=$(echo "$line" | cut -d: -f2 | xargs)

            # Convertir en microsecondes
            local time_us=$(echo "$time_str" | sed 's/[^0-9.]//g')

            # Calculer latence (RTT/2)
            local latency_us=$(echo "scale=3; $time_us / 2" | bc)

            # Calculer throughput si size > 1
            local throughput=""
            if [ "$size" -gt 1 ]; then
                # throughput = size * 8 / time (en Mbps)
                throughput=$(echo "scale=3; $size * 8 / ($time_us / 1000000) / 1000000" | bc)
            fi

            echo "$size,$iter,$time_us,$latency_us,$throughput" >> "$csv_file"
        done
    done

    log "Résumé CSV créé: $csv_file"
}

# ============================================================================
# SCRIPT PRINCIPAL
# ============================================================================

main() {
    log "========================================="
    log "Démarrage des expérimentations Grid5000"
    log "========================================="

    # Créer le répertoire de résultats
    mkdir -p "$RESULTS_DIR"

    # Sauvegarder la configuration
    cat > "$RESULTS_DIR/config.txt" << EOF
Site: $SITE
Walltime: $WALLTIME
Nombre de nœuds: $NUM_NODES
Itérations: $ITERATIONS
Warmup: $WARMUP
Tailles testées: ${MESSAGE_SIZES[@]}
Date: $(date)
EOF

    # Exécution des étapes
    check_requirements
    reserve_nodes
    copy_source
    setup_nodes
    compile_and_deploy
    run_all_tests
    process_results

    log "========================================="
    log "Expérimentations terminées avec succès !"
    log "Résultats dans: $RESULTS_DIR"
    log "========================================="

    # Créer le fichier de métadonnées
    cat > "$RESULTS_DIR/metadata.json" << EOF
{
    "site": "$SITE",
    "nodes": ["$NODE1", "$NODE2"],
    "date": "$(date -Iseconds)",
    "num_iterations": $ITERATIONS,
    "warmup": $WARMUP,
    "message_sizes": [$(IFS=,; echo "${MESSAGE_SIZES[*]}")],
    "rtt": "$RTT_VALUE"
}
EOF
}

# Exécuter le script principal
main "$@"

