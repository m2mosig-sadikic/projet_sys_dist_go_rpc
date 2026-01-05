#!/bin/bash
#
# Ping-Pong FILE simplifié
# Usage: ./run_pingpong_file.sh <site> <node1> <node2>
#

SITE=$1
NODE_A=$2
NODE_B=$3
PORT=9002
WARMUP=3
MEASURES=10

# Tailles en bytes (1B à 100MB, exécutable en ~10 min)
SIZES=(1 1024 10240 102400 1048576 10485760 104857600)

if [ -z "$SITE" ] || [ -z "$NODE_A" ] || [ -z "$NODE_B" ]; then
    echo "Usage: $0 <site> <node1> <node2>"
    exit 1
fi

CLUSTER=$(echo "$NODE_A" | sed 's/-.*//')
CSV_FILE="results/${SITE}_${CLUSTER}.csv"
mkdir -p results

echo "Site: $SITE | Cluster: $CLUSTER"
echo "Node A: $NODE_A (client) | Node B: $NODE_B (serveur)"
echo ""

# Compilation
echo "Compilation..."
go build -o pingpong_file pingpong_file.go 2>/dev/null

# Déploiement
echo "Déploiement..."
ssh $NODE_A "mkdir -p ~/pp/data" 2>/dev/null
ssh $NODE_B "mkdir -p ~/pp/data" 2>/dev/null
scp -q pingpong_file $NODE_A:~/pp/
scp -q pingpong_file $NODE_B:~/pp/

# Générer les fichiers de test sur NODE_A
# echo "Génération des fichiers..."
# for SIZE in "${SIZES[@]}"; do
#     ssh $NODE_A "dd if=/dev/urandom of=~/pp/data/pingpong_${SIZE}.bin bs=1 count=$SIZE 2>/dev/null"
# done

# Lancer serveur sur NODE_B
echo "Lancement serveur..."
ssh $NODE_B "pkill -9 -f pingpong_file" 2>/dev/null
sleep 2
ssh -f $NODE_B "cd ~/pp && ./pingpong_file -mode server -port $PORT -data ./data"
sleep 3

# Vérifier que le serveur écoute
if ! ssh $NODE_B "ss -tuln | grep -q :$PORT"; then
    echo "ERREUR: serveur ne démarre pas"
    exit 1
fi

# Obtenir IP serveur
SERVER_IP=$(ssh $NODE_B "hostname -I | awk '{print \$1}'")
echo "Serveur IP: $SERVER_IP"

# CSV header
echo "site,cluster,size_bytes,iteration,time_ns" > $CSV_FILE

echo ""
echo "Mesures en cours..."

for SIZE in "${SIZES[@]}"; do
    FILENAME="pingpong_${SIZE}.bin"
    
    # Affichage taille
    if [ $SIZE -lt 1024 ]; then
        echo -n "  $SIZE B: "
    elif [ $SIZE -lt 1048576 ]; then
        echo -n "  $((SIZE/1024)) KB: "
    else
        echo -n "  $((SIZE/1048576)) MB: "
    fi
    
    # Warmup
    for i in $(seq 1 $WARMUP); do
        ssh $NODE_A "cd ~/pp && ./pingpong_file -mode client -server $SERVER_IP:$PORT -data ./data -file $FILENAME -size $SIZE" > /dev/null 2>&1
    done
    
    # Mesures
    for i in $(seq 1 $MEASURES); do
        TIME_NS=$(ssh $NODE_A "cd ~/pp && ./pingpong_file -mode client -server $SERVER_IP:$PORT -data ./data -file $FILENAME -size $SIZE" 2>/dev/null)
        echo "$SITE,$CLUSTER,$SIZE,$i,$TIME_NS" >> $CSV_FILE
        echo -n "."
    done
    echo " OK"
done

# Cleanup
ssh $NODE_B "pkill -f pingpong_file 2>/dev/null"

echo ""
echo "Terminé: $CSV_FILE"
cat $CSV_FILE
