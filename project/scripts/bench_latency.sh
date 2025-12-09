#!/bin/bash

# Benchmark de latence et débit RPC
# Mesure le coût de l'appel RPC + exécution distante

set -e

WORKER_LIST="workers.txt"
RESULTS_DIR="results"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

mkdir -p $RESULTS_DIR

echo "📊 Benchmark de latence RPC"
echo "==========================="

# 1. Latence minimale (commande vide)
echo ""
echo "🔹 Test 1: Latence minimale (commande vide)"
LATENCY_FILE="$RESULTS_DIR/latency_empty_$TIMESTAMP.csv"
echo "worker,iteration,latency_ms" > $LATENCY_FILE

while read worker; do
    echo "   Testing $worker..."
    for i in {1..100}; do
        # Mesure le temps total (RPC + exec)
        START=$(date +%s%N)
        ./master --host $worker --cmd "true" > /dev/null 2>&1
        END=$(date +%s%N)
        
        LATENCY=$(echo "scale=3; ($END - $START) / 1000000" | bc)
        echo "$worker,$i,$LATENCY" >> $LATENCY_FILE
    done
done < $WORKER_LIST

echo "   ✅ Résultats: $LATENCY_FILE"

# 2. Débit (commandes echo de tailles variables)
echo ""
echo "🔹 Test 2: Débit (taille de message variable)"
THROUGHPUT_FILE="$RESULTS_DIR/throughput_$TIMESTAMP.csv"
echo "worker,size_bytes,iteration,latency_ms" > $THROUGHPUT_FILE

SIZES=(10 100 1000 10000 100000 1000000)

while read worker; do
    echo "   Testing $worker..."
    for size in "${SIZES[@]}"; do
        # Génère une chaîne de la taille voulue
        DATA=$(head -c $size /dev/urandom | base64 | tr -d '\n')
        
        for i in {1..20}; do
            START=$(date +%s%N)
            ./master --host $worker --cmd "echo $DATA" > /dev/null 2>&1
            END=$(date +%s%N)
            
            LATENCY=$(echo "scale=3; ($END - $START) / 1000000" | bc)
            echo "$worker,$size,$i,$LATENCY" >> $THROUGHPUT_FILE
        done
    done
done < $WORKER_LIST

echo "   ✅ Résultats: $THROUGHPUT_FILE"

# 3. Coût de différentes commandes
echo ""
echo "🔹 Test 3: Coût de commandes réelles"
CMD_FILE="$RESULTS_DIR/commands_$TIMESTAMP.csv"
echo "worker,command,iteration,exec_time_ms,rpc_overhead_ms" > $CMD_FILE

COMMANDS=(
    "true"
    "echo hello"
    "ls -la"
    "sleep 0.1"
    "find /tmp -maxdepth 1"
)

while read worker; do
    echo "   Testing $worker..."
    for cmd in "${COMMANDS[@]}"; do
        for i in {1..50}; do
            # Mesure avec RPC
            START=$(date +%s%N)
            OUTPUT=$(./master --host $worker --cmd "$cmd" 2>&1)
            END=$(date +%s%N)
            
            TOTAL=$(echo "scale=3; ($END - $START) / 1000000" | bc)
            
            # Extrait le temps d'exec du résultat (si disponible)
            EXEC_TIME=$(echo "$OUTPUT" | grep "Durée exec" | awk '{print $4}')
            
            echo "$worker,\"$cmd\",$i,$EXEC_TIME,$TOTAL" >> $CMD_FILE
        done
    done
done < $WORKER_LIST

echo "   ✅ Résultats: $CMD_FILE"

echo ""
echo "✅ Benchmark terminé !"
echo "📂 Résultats dans: $RESULTS_DIR/"
echo ""
echo "▶️  Pour générer les graphiques:"
echo "   python3 scripts/plot_results.py $RESULTS_DIR"