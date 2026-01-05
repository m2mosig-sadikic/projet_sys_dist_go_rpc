#!/bin/bash
#
# Usage: ./run_simple.sh <site> <master> <worker1> <worker2> ... <workerN>
#
# Exemple:
# ./run_simple.sh toulouse $(cat $OAR_NODEFILE | uniq)
#

if [ $# -lt 3 ]; then
    echo "Usage: $0 <site> <master> <worker1> [worker2 ... workerN]"
    echo "Exemple: $0 lyon \$(cat \$OAR_NODEFILE | uniq)"
    exit 1
fi

SITE=$1
MASTER_NODE=$2
shift 2
WORKERS=("$@")

MAX_WORKERS=${#WORKERS[@]}
WARMUP_ROUNDS=3
MEASURE_ROUNDS=5
TOTAL_ROUNDS=$((WARMUP_ROUNDS + MEASURE_ROUNDS))
TOTAL=$((MAX_WORKERS * TOTAL_ROUNDS))
COUNT=0

MASTER_IP=$(ssh "$MASTER_NODE" "hostname -I | awk '{print \$1}'")

CSV_FILE=~/appli_dist_minimal_v2/results/${SITE}.csv
rm -f "$CSV_FILE"

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║              EXPÉRIMENTATION - $SITE"
echo "╠════════════════════════════════════════════════════════════════╣"
echo "║ Master    : $MASTER_NODE ($MASTER_IP)"
echo "║ Workers   : $MAX_WORKERS"
echo "║ Warmup    : $WARMUP_ROUNDS rounds"
echo "║ Mesures   : $MEASURE_ROUNDS rounds"
echo "║ CSV       : $CSV_FILE"
echo "╚════════════════════════════════════════════════════════════════╝"

for NUM_WORKERS in $(seq 1 $MAX_WORKERS); do
    for ROUND in $(seq 1 $TOTAL_ROUNDS); do
        COUNT=$((COUNT + 1))

        if [ $ROUND -le $WARMUP_ROUNDS ]; then
            ROUND_TYPE="WARMUP"
            ACTUAL_ROUND=$ROUND
        else
            ROUND_TYPE="MESURE"
            ACTUAL_ROUND=$((ROUND - WARMUP_ROUNDS))
        fi

        echo "[$COUNT/$TOTAL] $NUM_WORKERS workers, round $ROUND ($ROUND_TYPE)"

        # Nettoyage
        killall -9 main 2>/dev/null
        for w in "${WORKERS[@]}"; do
            ssh "$w" "killall -9 main" &>/dev/null &
        done
        wait
        rm -f ~/appli_dist/*.idx
        sleep 1

        ACTIVE=("${WORKERS[@]:0:$NUM_WORKERS}")
        WORKER_STR=$(IFS=,; echo "${ACTIVE[*]}")

        # Lancer master
        ssh "$MASTER_NODE" "
            cd ~/appli_dist &&
            ./master/main \
                -port 9001 \
                -makefile Makefile.sample \
                -num-workers $NUM_WORKERS \
                -site $SITE \
                -master-node $MASTER_NODE \
                -worker-nodes '$WORKER_STR' \
                -round $ACTUAL_ROUND \
                -csv results_tmp.csv
        " &

        sleep 2

        # Lancer workers
        for i in "${!ACTIVE[@]}"; do
            ssh "${ACTIVE[$i]}" "
                cd ~/appli_dist &&
                ./worker/main -id worker_$i -master $MASTER_IP:9001
            " &
        done

        wait

        # CSV (uniquement mesures)
        if [ "$ROUND_TYPE" = "MESURE" ]; then
            if [ ! -f "$CSV_FILE" ]; then
                cat ~/appli_dist/results_tmp.csv >> "$CSV_FILE"
            else
                tail -1 ~/appli_dist/results_tmp.csv >> "$CSV_FILE"
            fi
            echo "  ✓ Ajouté"
        else
            echo "  ○ Warmup"
        fi

        sleep 1
    done
done

echo ""
echo "╔════════════════════════════════════════════════════════════════╗"
echo "║              TERMINÉ"
echo "╠════════════════════════════════════════════════════════════════╣"
echo "║ CSV: $CSV_FILE"
echo "║ Lignes: $(wc -l < $CSV_FILE)"
echo "╚════════════════════════════════════════════════════════════════╝"
