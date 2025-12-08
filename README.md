# Grid5000 — Guide d'exécution du programme PingPong (Go)

Ce guide décrit étape par étape comment générer une clé SSH, accéder à Grid5000, réserver des nœuds, compiler et exécuter le programme PingPong écrit en Go. Cette version garantit que le Pong est envoyé uniquement après réception complète du message.

---

## 1. Générer une clé SSH

```bash
ssh-keygen -t ed25519 -C "ton_email@example.com"
```

Note : retenez le chemin où sont générées votre clé **privée** et **publique**. Et cette clé publique doit être la même que celle que vous avez fournie sur Grid5000. (Ouvrez l’e-mail que nous avons reçu de Mr.Mounier pour la configuration de Grid5000 : il contient une URL où vous devez définir votre mot de passe ainsi que votre clé SSH publique.)

---

## 2. Connexion au front-end Grid5000

```bash
ssh -i <chemin-vers-votre-cle-privee> <votre-login>@access.grid5000.fr
```

---

## 3. Se connecter à un site (ex : Nancy)

```bash
ssh nancy
```

---

## 4. Réserver 2 nœuds pendant 1 heure (ou autre durée)

```bash
oarsub -l /nodes=2,walltime=01:00:00 -I
```

Après exécution, vous serez automatiquement connecté à l'un des nœuds.

Pour afficher le nom des nœuds réservés :

```bash
cat $OAR_FILE_NODES
```

Pour vous connecter à l'autre nœud :

```bash
ssh <nom-du-node>
```

---

## 5. Créer le fichier `pingpong.go`

Sur l'un des nœuds :

```bash
nano pingpong.go
```

Collez le contenu du fichier disponible dans votre dépôt GitLab.

---

## 6. Installer Go sur le nœud

```bash
module load go/1.18
go version
```

---

## 7. Compiler le programme

```bash
go build -o pingpong pingpong.go
chmod +x pingpong
```

Un fichier exécutable `pingpong` sera généré.

---

## 8. Copier le binaire vers l'autre nœud

```bash
scp pingpong <nom-de-l-autre-node>:/home/<votre-login>/
```

---

## 9. Exécuter PingPong

### Sur le premier nœud :

```bash
./pingpong -listen 0.0.0.0:9000
```

Le serveur écoute les Pings entrants sur le port 9000 et affiche l’adresse à annoncer pour les callbacks.

### Sur le second nœud :

Reconnectez-vous si nécessaire :

```bash
ssh -i <chemin-vers-votre-cle-privee> <votre-login>@access.grid5000.fr
ssh nancy
ssh <nom-de-l-autre-node>
```

Puis lancez le client PingPong :

```bash
./pingpong -listen 0.0.0.0:9001 -target <adresse-premier-node>:9000 -size 1024 -iters 20 -warmup 3
```

* `-listen` : port sur lequel ce nœud écoute les Pongs
* `-target` : adresse du nœud cible (premier nœud)
* `-size` : taille du message Ping en octets
* `-iters` : nombre d’itérations de mesure
* `-warmup` : nombre d’itérations de chauffe (non comptées dans la moyenne)

Vous pouvez modifier la taille du message avec :

```bash
-size <taille-en-octets>
```

---

## 10. Mesure de la latence et débit

### 1️ RTT et Latence (size=1)

```bash
./pingpong -listen 0.0.0.0:9001 -target <premier-node>:9000 -size 1 -iters 50 -warmup 5
```
Par exemple:
RTT moyen (size=1) : 1.204074 ms
Latence A → B (RTT/2) : 602.037 µs

Cela correspond au temps aller-retour minimal d’un petit message RPC sur Grid5000.

### 2️ Débit réel pour size=1024 bytes

Après avoir mesuré le RTT, relancez avec `-size 1024` et l’option `-rtt` :

```bash
./pingpong -listen 0.0.0.0:9001 -target <premier-node>:9000 -size 1024 -iters 20 -warmup 3 -rtt 1.204074ms
```

Exemple de calcul automatique par le programme :

* RTT (size=1) = 1.204074 ms
* Temps total (t2-t1) = ~1.237717 ms
* Temps de transfert = (t2-t1) - RTT = ~0.033643 ms
* Débit = 1024 bytes / 0.033643 ms ≈ 30.42 MB/s ≈ 243.36 Mbps

Les valeurs réelles dépendent du site et des nœuds Grid5000.


## Scripts Automatisés pour effectuer les tests et tracer les graphes
### Structure & Rôle des Scripts

- **Makefile**  
  Contient les commandes pour réserver les ressources Grid5000.  
  - `make run-interactive` : réserve **2 nœuds** et ouvre une session interactive permettant d’exécuter les tests.

- **master_run.sh**  
  Script principal qui orchestre toute la procédure dans l’ordre :  
  1. `./run_experiments` — exécute tous les tests pour chaque taille de message (1B → 4GB), lance les warmups, collecte 30 mesures par taille.  
  2. `./analyse_results.py` — génère tous les graphiques (`.png`) et crée les fichiers statistiques (`.csv`), y compris le modèle affine.

- **test_results**  
  Les résultats des tests sont placés dans le dossier `test_results`.  
  Chaque sous-dossier porte le nom du **site** et du **serveur** sur lesquels les mesures ont été effectuées.

### Méthodologie de Mesure & Analyse Statistique

Nous avons exécuté des tests sur plusieurs serveurs **Grid5000** afin de mesurer :

- la **latence (RTT)**,
- le **débit** (throughput),
- la **variation statistique** des mesures,

pour des tailles de messages allant de **1 byte à 4 GB**.  
Pour chaque taille, nous avons effectué **5 warmups** puis **30 mesures réelles**.

### Pourquoi 30 mesures ?
Le **Théorème Central Limite (TCL)** indique qu’à partir de **30 échantillons**, la *distribution des moyennes* devient **approximativement normale**.  
Cela nous permet de calculer des **intervalles de confiance à 95%** fiables et de comparer rigoureusement les performances entre serveurs.

### Traitement statistique effectué pour chaque taille
Pour chaque ensemble de 30 mesures :

- **Moyenne (mean)** : estimation du RTT réel attendu  
- **Écart-type (std)** : stabilité / dispersion des mesures  
- **Intervalle de confiance (95%)** : fiabilité de l’estimation  
- **Médiane** : robuste aux outliers  
- **Min / Max** : identification des valeurs extrêmes

Ces valeurs sont enregistrées dans `statistics.csv`.

---

## Interprétation des Graphiques (exemples du serveur Gros)

### 1. `plot_rtt_raw_log_log.png` — Points bruts
![](test_results/nancy-gros/pingpong_20251202_013454/plots/plot_rtt_raw_log_log.png)
Montre les **510 mesures individuelles** (30 mesures × 17 tailles).  
Utile pour :

- repérer les **outliers**,  
- observer la **dispersion**,  
- détecter une tendance générale.

Une forte dispersion indique une instabilité du réseau.

---

### 2. `plot_rtt_ci_log_log.png` — Moyennes + IC à 95%

![](test_results/nancy-gros/pingpong_20251202_013454/plots/plot_rtt_ci_log_log.png)
Affiche :

- la **moyenne du RTT** pour chaque taille,  
- un **intervalle de confiance** (zone grisée).

Un intervalle étroit ⇒ mesures stables  
Un intervalle large ⇒ réseau variable ou congestionné

---

### 3. `plot_rtt_boxplot.png` — Boîtes à moustaches

![](test_results/nancy-gros/pingpong_20251202_013454/plots/plot_rtt_boxplot.png)
Montre la distribution des 30 mesures :

- boîte = 50% des valeurs  
- ligne rouge = médiane  
- moustaches = min/max  
- points = outliers  

Idéal pour visualiser la variabilité et les anomalies ponctuelles.

---

### 4. `plot_throughput.png` — Débit (Mbps)

![](test_results/nancy-gros/pingpong_20251202_013454/plots/plot_throughput.png)
Montre comment le **débit évolue avec la taille des messages**.  
La courbe atteint typiquement un **plateau**, correspondant à la **bande passante maximale** du réseau.

---

### 5. `plot_affine_model.png` — Modèle Affine vs Mesures Réelles

![](test_results/nancy-gros/pingpong_20251202_013454/plots/plot_affine_model.png)
Nous comparons les mesures au **modèle affine** :

- Points = valeurs mesurées  
- Ligne rouge = prédiction du modèle affine

Un **R² proche de 1** signifie que le modèle explique bien les variations observées.

---

### 6. `plot_distribution_*.png` — Histogrammes par taille

![](test_results/nancy-gros/pingpong_20251202_013454/plots/plot_distribution_65536.png)
Pour chaque taille, nous analysons la distribution :

- histogramme des 30 valeurs  
- courbe de densité  
- ligne verticale = moyenne  
- test de normalité (Shapiro-Wilk)

Distribution en cloche ⇒ moyenne pertinente  
Distribution asymétrique ⇒ médiane plus fiable

---

## Modèle Affine (Latence + Bande Passante)

Nous ajustons les données au modèle suivant :

Les paramètres obtenus (`affine_model_params.csv`) sont :

- **latency_ms** : latence incompressible du réseau  
- **bandwidth_mbps** : bande passante effective  
- **r_squared** : qualité du modèle (0.99 = excellent)

### Utilisations du modèle :
- **Prédire** le RTT pour des tailles non testées  
- **Comparer** mesures réelles vs théoriques  
- **Détecter anomalies** (écarts importants)
---

### Comparaison des résultats des tests entre les serveurs

### 1. Comparaison du Throughput (Débit)

![Comparaison de débit en fonction de la taille du message](comparaison_serveurs_plots/comparison_throughput.png)

Cette courbe révèle deux groupes distincts de performances :

**Groupe haute performance (>10 Gbps) :**
- **Leckenstein** domine avec un plateau maximal autour de 11 800 Mbps (~11.5 Gbps)
- **Gros** suit de près avec environ 10 600 Mbps (~10.3 Gbps)

**Groupe performance standard (~6 Gbps) :**
- Montcalm, Parasilo, Econome et Orion atteignent tous un plateau entre 5 800 et 6 700 Mbps

**Observations clés :**
- Tous les serveurs montrent une courbe caractéristique en S :
  - démarrage lent pour les petits messages (<1 KB),
  - montée rapide entre 1 MB et 10 MB,
  - puis stabilisation vers un plateau
- Le plateau est atteint autour de 10-100 MB, indiquant la saturation de la bande passante disponible
- Les écarts de performance entre sites (×2 entre Leckenstein et Orion) suggèrent des différences matérielles (cartes réseau 10G vs 25G/40G) ou des configurations réseau spécifiques à chaque site

---

### 2. Throughput Maximal par Site

![Description de l'image](comparaison_serveurs_plots/comparison_throughput_max.png)

Ce graphique en barres confirme la hiérarchie des performances :

**Interprétations possibles :**
- Leckenstein et Gros sont probablement équipés de cartes réseau plus récentes ou bénéficient d'une infrastructure réseau optimisée
- La différence de ~5 000 Mbps entre les deux groupes correspond typiquement à l'écart entre des interfaces 10G "classiques" et des configurations optimisées ou des interfaces 25G
- La relative homogénéité du groupe standard (écart de seulement 900 Mbps) suggère une génération matérielle commune

---

### 3. Comparaison de la Latence Moyenne

![Comparaison de latence moyenne en fonction de la taille du message](comparaison_serveurs_plots/comparison_latency.png)

**Pour les petits messages (<1 MB) :**
- Toutes les latences restent dans une fourchette très serrée (0.4 à 1 ms)
- Leckenstein montre une latence légèrement supérieure (~0.8-1 ms) pour les messages <10 KB, probablement due à un overhead de traitement plus important sur des équipements haute performance

**Pour les grands messages (>10 MB) :**
- Les courbes divergent significativement, reflétant directement les différences de bande passante
- Gros et Leckenstein maintiennent les latences les plus basses grâce à leur débit élevé
- Les sites du groupe standard montrent une convergence des latences pour les très gros messages (>1 GB), indiquant que tous sont limités par des facteurs similaires (saturation du lien, buffers réseau, etc.)

**Point remarquable :**
- L'échelle logarithmique révèle une croissance quasi-linéaire de la latence avec la taille du message au-delà de 1 MB
- Cohérent avec le modèle affine : **Latence + Taille/Bande_passante**

---

### 4. Latence Minimale par Site

![Comparaison de la latence minimale entre les serveurs](comparaison_serveurs_plots/comparison_latency_min.png)

Ce graphique capture la latence incompressible du réseau (mesurée avec des messages de 1 byte) :

- **Orion : 0.46 ms** (meilleure latence minimale)
- **Econome : 0.48 ms**
- **Gros : 0.50 ms**
- **Parasilo : 0.55 ms**
- **Montcalm : 0.63 ms**
- **Leckenstein : 1.00 ms** (latence minimale la plus élevée)

**Analyse :**
- Leckenstein, malgré son débit exceptionnel, présente une latence de base 2× supérieure aux meilleurs sites, suggérant soit :
  - une topologie réseau plus complexe,
  - un overhead de traitement additionnel (pare-feu, switch de niveau supérieur, etc.)

- La corrélation inverse entre débit maximal et latence minimale (Leckenstein vs Orion) confirme le compromis classique latence/bande passante :
  - les infrastructures optimisées pour le très haut débit introduisent souvent des traitements supplémentaires qui augmentent la latence de base

---




