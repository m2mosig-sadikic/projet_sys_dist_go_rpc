# 📊 Scripts d'Automatisation - Étape 5

Ce dossier contient tous les scripts nécessaires pour automatiser les mesures de performance du ping-pong Go RPC sur Grid5000.

## 📁 Structure des fichiers

```
scripts/
├── 1_setup_g5k.sh          # Configuration initiale
├── 2_run_experiments.sh    # Lancement des expériences
├── 3_collect_results.sh    # Collecte des résultats
├── 4_generate_plots.R      # Génération des courbes
├── master.sh               # Script tout-en-un
└── README_SCRIPTS.md       # Ce fichier
pingpong.go
```

## 🚀 Utilisation rapide (recommandé)

### Sur votre machine locale

```bash
# 1. Cloner le projet (avec HTTPS pour éviter les problèmes SSH)
git clone https://gitlab.ensimag.fr/sadikic/projet_sys_dist_go_rpc.git
```

### Sur Grid5000

```bash
# 1. Connexion à Grid5000
ssh votre-login@access.grid5000.fr
ssh nancy

# 2. Réserver 2 nœuds pour 1 heure
oarsub -l /nodes=2,walltime=01:00:00 -I

mkdir -p ~/scripts
cd ~

# 3. Créer les fichiers
# Créer pingpong.go
nano pingpong.go
# Copie-colle le contenu de pingpong.go, sauvegarde (Ctrl+X, Y, Enter)

# Créer chaque script
cd scripts
nano 1_setup_g5k.sh
# Copie-colle le contenu, sauvegarde

nano 2_run_experiments.sh
# Copie-colle le contenu, sauvegarde

nano 3_collect_results.sh
# Copie-colle le contenu, sauvegarde

nano 4_generate_plots.R
# Copie-colle le contenu, sauvegarde

nano master.sh
# Copie-colle le contenu, sauvegarde

# 4. Rendre exécutables
chmod +x *.sh

# 5. Lancer le script master (tout automatique!)
./master.sh
```

## 📝 Utilisation pas à pas (pour déboguer)

Si vous voulez exécuter chaque étape séparément :

```bash
# Étape 1 : Configuration
./1_setup_g5k.sh

# Étape 2 : Lancer les expériences
./2_run_experiments.sh

# Étape 3 : Collecter les résultats
./3_collect_results.sh results_YYYYMMDD_HHMMSS

# Étape 4 : Générer les courbes (nécessite R)
module load R
Rscript 4_generate_plots.R results_YYYYMMDD_HHMMSS
```

## 📊 Résultats générés

Après exécution, un dossier `results_YYYYMMDD_HHMMSS/` est créé avec :

```
results_20241116_143022/
├── experiment_info.txt      # Info sur l'expérience (date, SHA git, nœuds)
├── raw_size_1.txt           # Résultats bruts pour size=1 byte
├── raw_size_1024.txt        # Résultats bruts pour size=1KB
├── raw_size_10240.txt       # Résultats bruts pour size=10KB
├── raw_size_102400.txt      # Résultats bruts pour size=100KB
├── raw_size_1048576.txt     # Résultats bruts pour size=1MB
├── raw_size_10485760.txt    # Résultats bruts pour size=10MB
├── rtt_size1.txt            # RTT mesuré pour size=1
├── summary.csv              # Toutes les données en CSV
├── statistics.txt           # Résumé statistique
├── 1_rtt_vs_size.png        # Courbe: RTT vs Taille
├── 2_latency_vs_size.png    # Courbe: Latence vs Taille
├── 3_throughput_vs_size.png # Courbe: Débit vs Taille
└── 4_rtt_distribution.png   # Courbe: Distribution des mesures
```

## 📥 Récupérer les résultats sur votre machine locale

```bash
# Depuis votre machine locale
scp -r votre-login@access.grid5000.fr:~/projet_sys_dist_go_rpc/scripts/results_* ./resultats_locaux/
```

## 🎯 Ce qui est automatisé

✅ Réservation et identification des nœuds OAR  
✅ Compilation du programme Go  
✅ Distribution du binaire sur les nœuds  
✅ Lancement du serveur RPC  
✅ Mesures pour 6 tailles différentes (1B, 1KB, 10KB, 100KB, 1MB, 10MB)  
✅ 50 itérations par taille avec 5 warmup  
✅ Calcul automatique du RTT et du débit  
✅ Sauvegarde des résultats bruts  
✅ Extraction et formatage en CSV  
✅ Génération automatique de 4 graphiques  
✅ Traçabilité complète (SHA git, date, nœuds utilisés)  

## 📈 Graphiques générés

### 1. RTT vs Taille (échelle log-log)
- Points individuels de toutes les mesures
- Ligne moyenne avec intervalle de confiance à 95%

### 2. Latence vs Taille
- Latence unidirectionnelle (RTT/2)
- Évolution en fonction de la taille du message

### 3. Débit vs Taille
- Débit effectif en Mbps
- Calculé comme: `Taille / (RTT - RTT_size1)`

### 4. Distribution des mesures
- Boxplots pour 4 tailles représentatives
- Montre la variabilité des mesures

## ⚠️ Résolution de problèmes

### Problème : Module Go non trouvé

```bash
module avail go  # Voir les versions disponibles
module load go   # Charger la dernière version
```

### Problème : R n'est pas installé

```bash
module load R
# Puis relancer : Rscript 4_generate_plots.R results_YYYYMMDD_HHMMSS
```

### Problème : Le serveur ne démarre pas

```bash
# Vérifier qu'aucun processus n'est déjà en cours
pkill -f pingpong

# Vérifier les logs
ssh NODE1 "cat /tmp/pingpong_server.log"
```

## 📞 Besoin d'aide ?

Si quelque chose ne fonctionne pas :
1. Vérifiez que vous êtes bien dans une session OAR
2. Vérifiez que le binaire `pingpong` existe
3. Consultez les logs : `cat /tmp/pingpong_server.log`
4. Vérifiez les nœuds : `cat $OAR_FILE_NODES`

