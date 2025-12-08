#!/bin/bash

#############################################
# USAGE :
#   ./run_make_experiments.sh instance_name worker1 worker2 worker3 ...
#
# Exemple :
#   ./run_make_experiments.sh nancy \
#      gros-83.nancy.grid5000.fr \
#      gros-84.nancy.grid5000.fr \
#      gros-95.nancy.grid5000.fr \
#      gros-96.nancy.grid5000.fr \
#      gros-97.nancy.grid5000.fr \
#      gros-98.nancy.grid5000.fr \
#      gros-99.nancy.grid5000.fr \
#      gros-100.nancy.grid5000.fr
#############################################

if [ $# -lt 3 ]; then
    echo "Usage: $0 <instance_name> <worker1> <worker2> ..."
    exit 1
fi

instance="$1"
shift
all_workers=("$@")

#############################################
# CONFIG
#############################################

sizes=("small" "medium" "large")
workers_counts=(1 2 4 8)

warmups=3
measures=5

OUTPUT="results_${instance}.csv"

#############################################
# CSV HEADER
#############################################

echo "instance,size,workers,run_id,time_ms" > "$OUTPUT"


#############################################
# BOUCLE EXPÉRIMENTALE
#############################################

for size in "${sizes[@]}"; do
for nw in "${workers_counts[@]}"; do

    # Vérifier que nous avons assez de workers
    if [ ${#all_workers[@]} -lt $nw ]; then
        echo "✘ Instance $instance : Pas assez de workers pour nw=$nw → ignoré"
        continue
    fi

    # Prendre les nw premiers workers
    selected_workers=("${all_workers[@]:0:$nw}")

    echo ""
    echo "===================================================="
    echo "INSTANCE: $instance | SIZE: $size | WORKERS: $nw"
    echo "Workers: ${selected_workers[*]}"
    echo "===================================================="

    #############################################
    # WARMUPS
    #############################################
    for ((w=1; w<=warmups; w++)); do
        echo "[Warmup $w] — ignoré"

        start=$(date +%s%3N)

        go run cmd/make_dist/main.go \
            tests/makefiles/$size.mk \
            "${selected_workers[@]/%/:8001}"

        end=$(date +%s%3N)
        echo "  Warmup=$(($end - $start)) ms"
    done


    #############################################
    # MESURES
    #############################################
    for ((m=1; m<=measures; m++)); do
        echo "[Mesure $m]"

        start=$(date +%s%3N)

        go run cmd/make_dist/main.go \
            tests/makefiles/$size.mk \
            "${selected_workers[@]/%/:8001}"

        end=$(date +%s%3N)
        duration=$((end - start))

        echo " → Mesure $m = $duration ms"

        echo "$instance,$size,$nw,$m,$duration" >> "$OUTPUT"
    done

done
done

echo ""
echo "✔ Expérimentation terminée."
echo "✔ Résultats dans : $OUTPUT"

