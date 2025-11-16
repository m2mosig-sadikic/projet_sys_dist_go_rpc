#!/bin/bash
# Script 3 : Collecte et formatage des résultats
# Usage: ./3_collect_results.sh <results_directory>

if [ -z "$1" ]; then
    echo "Usage: $0 <results_directory>"
    echo "Exemple: $0 results_20241116_143022"
    exit 1
fi

RESULTS_DIR=$1

if [ ! -d "$RESULTS_DIR" ]; then
    echo "❌ Erreur: Le répertoire $RESULTS_DIR n'existe pas"
    exit 1
fi

echo "============================================"
echo "  SCRIPT 3 : COLLECTE DES RÉSULTATS"
echo "============================================"
echo ""
echo "Répertoire: $RESULTS_DIR"
echo ""

# Créer le fichier CSV pour les résultats
CSV_FILE="$RESULTS_DIR/summary.csv"
echo "size_bytes,iteration,rtt_ms,latency_ms,throughput_mbps" > "$CSV_FILE"

# Fonction pour convertir les durées en millisecondes
parse_duration() {
    local duration=$1
    
    if [[ $duration == *"ms" ]]; then
        echo $duration | sed 's/ms//'
    elif [[ $duration == *"µs"* ]]; then
        local us=$(echo $duration | sed 's/µs//')
        echo "scale=6; $us / 1000" | bc
    elif [[ $duration == *"us"* ]]; then
        local us=$(echo $duration | sed 's/us//')
        echo "scale=6; $us / 1000" | bc
    elif [[ $duration == *"s"* ]] && [[ $duration != *"m"* ]]; then
        local s=$(echo $duration | sed 's/s//')
        echo "scale=6; $s * 1000" | bc
    else
        echo "0"
    fi
}

echo "=== Traitement des fichiers bruts ==="
echo ""

# Parcourir tous les fichiers de résultats bruts
for RAW_FILE in "$RESULTS_DIR"/raw_size_*.txt; do
    if [ ! -f "$RAW_FILE" ]; then
        continue
    fi
    
    # Extraire la taille depuis le nom du fichier
    SIZE=$(basename "$RAW_FILE" | sed 's/raw_size_//' | sed 's/.txt//')
    
    echo "  📊 Taille: $SIZE octets"
    
    # Extraire les temps individuels
    ITER=1
    while IFS= read -r line; do
        if [[ $line =~ ^[0-9]+:\ (.+)$ ]]; then
            DURATION="${BASH_REMATCH[1]}"
            RTT_MS=$(parse_duration "$DURATION")
            LATENCY_MS=$(echo "scale=6; $RTT_MS / 2" | bc)
            
            # Ajouter au CSV
            echo "$SIZE,$ITER,$RTT_MS,$LATENCY_MS," >> "$CSV_FILE"
            
            ((ITER++))
        fi
    done < "$RAW_FILE"
    
    # Extraire et afficher le débit pour les tailles > 1
    if [ "$SIZE" -gt 1 ]; then
        THROUGHPUT_LINE=$(grep "Throughput:" "$RAW_FILE" | head -1)
        if [ ! -z "$THROUGHPUT_LINE" ]; then
            THROUGHPUT_MBPS=$(echo "$THROUGHPUT_LINE" | grep -oP '\d+\.\d+(?= Mbps)')
            echo "     Débit: $THROUGHPUT_MBPS Mbps"
        fi
    fi
done

echo ""
echo "=== Génération du résumé statistique ==="
echo ""

# Créer un fichier de résumé statistique
SUMMARY_FILE="$RESULTS_DIR/statistics.txt"

cat > "$SUMMARY_FILE" << 'HEADER'
==============================================
RÉSUMÉ STATISTIQUE DES MESURES
==============================================
HEADER

echo "" >> "$SUMMARY_FILE"
echo "Date: $(date)" >> "$SUMMARY_FILE"
echo "" >> "$SUMMARY_FILE"

# Pour chaque taille, calculer les statistiques
for RAW_FILE in "$RESULTS_DIR"/raw_size_*.txt; do
    if [ ! -f "$RAW_FILE" ]; then
        continue
    fi
    
    SIZE=$(basename "$RAW_FILE" | sed 's/raw_size_//' | sed 's/.txt//')
    
    echo "Taille: $SIZE octets" >> "$SUMMARY_FILE"
    echo "-------------------------------------------" >> "$SUMMARY_FILE"
    
    # Extraire la moyenne
    AVG=$(grep "Avg (t2-t1):" "$RAW_FILE" | awk '{print $3}')
    echo "  RTT moyen: $AVG" >> "$SUMMARY_FILE"
    
    if [ "$SIZE" -eq 1 ]; then
        LATENCY=$(grep "Latency=" "$RAW_FILE" | cut -d'=' -f2)
        if [ ! -z "$LATENCY" ]; then
            echo "  Latence (RTT/2): $LATENCY" >> "$SUMMARY_FILE"
        fi
    else
        THROUGHPUT=$(grep "Throughput:" "$RAW_FILE" | head -1)
        if [ ! -z "$THROUGHPUT" ]; then
            echo "  $THROUGHPUT" >> "$SUMMARY_FILE"
        fi
    fi
    
    echo "" >> "$SUMMARY_FILE"
done

# Afficher le résumé
cat "$SUMMARY_FILE"

echo "============================================"
echo "  ✅ RÉSULTATS COLLECTÉS"
echo "============================================"
echo ""
echo "Fichiers générés:"
echo "  - $CSV_FILE"
echo "  - $SUMMARY_FILE"
echo ""
echo "Prochaine étape: générer les courbes"
echo "  Rscript 4_generate_plots.R $RESULTS_DIR"
