# Système Distribué de File Indexing avec Go/RPC

## Table des matières

1. [Introduction](#1-introduction)
2. [Architecture du système](#2-architecture-du-système)
   - 2.1 [Vue d'ensemble](#21-vue-densemble)
   - 2.2 [Composants du système](#22-composants-du-système)
   - 2.3 [Protocole de communication RPC](#23-protocole-de-communication-rpc)
3. [Workflow des données](#3-workflow-des-données)
   - 3.1 [Graphe de dépendances (DAG)](#31-graphe-de-dépendances-dag)
   - 3.2 [Cycle de vie d'une tâche](#32-cycle-de-vie-dune-tâche)
   - 3.3 [Échanges Master-Worker](#33-échanges-master-worker)
4. [Déploiement sur Grid5000](#4-déploiement-sur-grid5000)
   - 4.1 [Configuration expérimentale](#41-configuration-expérimentale)
   - 4.2 [Procédure de déploiement](#42-procédure-de-déploiement)
5. [Résultats expérimentaux](#5-résultats-expérimentaux)
   - 5.1 [Temps d'exécution](#51-temps-dexécution)
   - 5.2 [Speedup et efficacité](#52-speedup-et-efficacité)
6. [Modélisation analytique](#6-modélisation-analytique)
   - 6.1 [Formulation du modèle](#61-formulation-du-modèle)
   - 6.2 [Paramètres du modèle](#62-paramètres-du-modèle)
   - 6.3 [Comparaison théorique et expérimentale](#63-comparaison-théorique-et-expérimentale)
7. [Structure du code source](#7-structure-du-code-source)
8. [Guide d'utilisation](#8-guide-dutilisation)
9. [Références](#9-références)

---

## 1. Introduction

Ce projet implémente un système distribué de type **File Indexing** utilisant le paradigme **Master/Worker** avec la technologie **Go/RPC**. L'objectif est de paralléliser le traitement d'un ensemble de fichiers texte pour construire un index global des mots uniques.

Le système a été concu pour être déployé sur l'infrastructure **Grid5000**, une plateforme de recherche permettant d'expérimenter sur des clusters de machines interconnectées.

Les contributions principales de ce travail sont :

1. L'implémentation d'une application distribuée avec ordonnancement dynamique des tâches
2. Le déploiement et l'évaluation des performances sur plusieurs sites Grid5000
3. La construction d'un modèle analytique permettant de prédire le temps d'exécution
4. La comparaison entre les prédictions théoriques et les mesures expérimentales

---

## 2. Architecture du système

### 2.1 Vue d'ensemble

Le système adopte une architecture **Master/Worker** centralisée. Un noeud master orchestre l'exécution de l'ensemble des tâches, tandis que plusieurs noeuds workers exécutent les tâches qui leur sont assignées de manière dynamique.

```
                    +------------------+
                    |      MASTER      |
                    |                  |
                    |  - Scheduler     |
                    |  - DAG Manager   |
                    |  - Metrics       |
                    +--------+---------+
                             |
                             | RPC (TCP:9001)
                             |
         +-------------------+-------------------+
         |                   |                   |
   +-----+-----+       +-----+-----+       +-----+-----+
   |  WORKER 1 |       |  WORKER 2 |       |  WORKER N |
   |           |       |           |       |           |
   | Executor  |       | Executor  |       | Executor  |
   +-----------+       +-----------+       +-----------+
```

Figure 1 : Architecture Master/Worker du système

### 2.2 Composants du système

#### 2.2.1 Master

Le master est composé de plusieurs modules :

- **Scheduler** (`scheduler.go`) : Gère la file d'attente des tâches et leur assignation aux workers. Implémente un ordonnancement dynamique de type "work-stealing" où les workers demandent des tâches lorsqu'ils sont disponibles.

- **DAG Manager** (`dag.go`) : Construit et maintient le graphe acyclique dirigé (DAG) représentant les dépendances entre les tâches. Une tâche ne peut être exécutée que lorsque toutes ses dépendances sont satisfaites.

- **Metrics** (`metrics.go`) : Collecte les métriques de performance (temps de lancement, temps d'exécution, nombre de tâches complétées).

- **Types** (`types.go`) : Définit les structures de données partagées (Task, Result, etc.).

#### 2.2.2 Worker

Le worker est composé de :

- **Main** (`main.go`) : Point d'entrée qui établit la connexion RPC avec le master et lance la boucle principale de demande de tâches.

- **Executor** (`executor.go`) : Exécute les commandes shell associées aux tâches et retourne les résultats au master.

### 2.3 Protocole de communication RPC

La communication entre le master et les workers utilise le package `net/rpc` de Go avec l'encodage Gob. Deux méthodes RPC sont exposées par le master :

| Méthode | Direction | Description |
|---------|-----------|-------------|
| `RequestTask()` | Worker -> Master | Le worker demande une nouvelle tâche à exécuter |
| `ReportResult()` | Worker -> Master | Le worker rapporte le résultat d'une tâche terminée |

Le protocole de communication est le suivant :

```
Worker                                    Master
   |                                         |
   |  -------- RequestTask() ------------->  |
   |                                         |  [Sélectionne une tâche prête]
   |  <------- {TaskName, Command} --------  |
   |                                         |
   |  [Exécute la commande]                  |
   |                                         |
   |  -------- ReportResult() ------------>  |
   |                                         |  [Met à jour le DAG]
   |  <------- {ACK} ----------------------  |
   |                                         |
   |  [Répète jusqu'à "FINISHED"]            |
```

Figure 2 : Protocole de communication RPC

---

## 3. Workflow des données

### 3.1 Graphe de dépendances (DAG)

L'application traite un ensemble de 20 fichiers texte (`doc1.txt` à `doc20.txt`) de tailles variables (50 KB à 500 KB). Le traitement est organisé en deux phases :

**Phase 1 - Indexation parallèle** : Chaque fichier est traité indépendamment pour extraire les mots uniques.

```
doc1.txt  -->  [grep|sort|uniq]  -->  doc1.idx
doc2.txt  -->  [grep|sort|uniq]  -->  doc2.idx
   ...              ...                 ...
doc20.txt -->  [grep|sort|uniq]  -->  doc20.idx
```

**Phase 2 - Fusion séquentielle** : Tous les index partiels sont fusionnés en un index global.

```
doc1.idx  --+
doc2.idx  --+
   ...      +--> [cat|sort|uniq] --> global.idx
doc19.idx --+
doc20.idx --+
```

Le DAG résultant est représenté ci-dessous :

```
    doc1.idx    doc2.idx    doc3.idx   ...   doc20.idx
        \           \           \              /
         \           \           \            /
          \           \           \          /
           +-----+-----+-----+-----+--------+
                         |
                         v
                    global.idx
```

Figure 3 : Graphe de dépendances des tâches (DAG)

### 3.2 Cycle de vie d'une tâche

Chaque tâche passe par les états suivants :

1. **PENDING** : La tâche est en attente, ses dépendances ne sont pas encore satisfaites
2. **READY** : Toutes les dépendances sont satisfaites, la tâche peut être assignée
3. **RUNNING** : La tâche est en cours d'exécution sur un worker
4. **COMPLETED** : La tâche s'est terminée avec succès
5. **FAILED** : La tâche a échoué (timeout, erreur d'exécution)

```
PENDING --> READY --> RUNNING --> COMPLETED
                          |
                          +--> FAILED
```

Figure 4 : Machine à états du cycle de vie d'une tâche

### 3.3 Échanges Master-Worker

Le diagramme de séquence suivant illustre les échanges lors de l'exécution d'une tâche :

```
Master                          Worker
   |                               |
   |  [Démarre, écoute sur :9001]  |
   |                               |
   |<---- Connexion TCP -----------|
   |                               |
   |<---- RequestTask() -----------|
   |                               |
   |  [Vérifie les tâches prêtes]  |
   |  [Sélectionne doc5.idx]       |
   |                               |
   |---- {doc5.idx, "grep..."}---->|
   |                               |
   |                               |  [Exécute grep|sort|uniq]
   |                               |  [Écrit doc5.idx]
   |                               |
   |<---- ReportResult(OK) --------|
   |                               |
   |  [Marque doc5.idx COMPLETED]  |
   |  [Met à jour les dépendances] |
   |                               |
   |---- {ACK} ------------------->|
   |                               |
```

Figure 5 : Diagramme de séquence d'exécution d'une tâche

---

## 4. Déploiement sur Grid5000

### 4.1 Configuration expérimentale

Les expériences ont été réalisées sur quatre sites Grid5000 :

| Site | Cluster | Nombre de noeuds | Configuration |
|------|---------|------------------|---------------|
| Nancy | Gros | 9 (1 master + 8 workers) | 1-8 workers |
| Lyon | Taurus | 9 (1 master + 8 workers) | 1-8 workers |
| Strasbourg | Fleckenstein | 9 (1 master + 8 workers) | 1-8 workers |
| Toulouse | Montcalm | 9 (1 master + 8 workers) | 1-8 workers |

Pour chaque configuration (nombre de workers de 1 à 8), le protocole suivant a été appliqué :

- 3 rounds de warmup (non comptabilisés)
- 5 rounds de mesure
- Génération locale des données sur chaque noeud (évite le goulot d'étranglement NFS)

### 4.2 Procédure de déploiement

La procédure de déploiement est automatisée par le script `experiments/run_simple.sh` :

1. **Réservation des noeuds** :
   ```bash
   oarsub -I -l nodes=9,walltime=1:00:00
   ```

2. **Compilation des binaires** :
   ```bash
   go build -o master/main master/*.go
   go build -o worker/main worker/*.go
   ```

3. **Déploiement sur les noeuds** :
   ```bash
   # Copie des binaires
   scp master/main $MASTER_NODE:~/appli_dist/master/
   scp worker/main $WORKER_NODE:~/appli_dist/worker/
   ```

4. **Génération des données de test** :
   ```bash
   # Sur chaque noeud
   python3 scripts/generate_docs.py -n 20
   ```

5. **Exécution** :
   ```bash
   # Lancement du master
   ssh $MASTER_NODE "./master/main -port 9001 -makefile Makefile.sample"
   
   # Lancement des workers
   for node in $WORKER_NODES; do
       ssh $node "./worker/main -master $MASTER_IP:9001"
   done
   ```

---

## 5. Résultats expérimentaux

### 5.1 Temps d'exécution

Le graphique suivant présente le temps d'exécution moyen en fonction du nombre de workers pour le site Nancy (cluster Gros) :

![Temps d'exécution](appli_dist_minimal/results/execution_time.png)

Figure 6 : Temps d'exécution en fonction du nombre de workers

Les résultats numériques pour Nancy sont les suivants :

| Workers | T_exec (ms) | Écart-type (ms) |
|---------|-------------|-----------------|
| 1 | 10067 | 2 |
| 2 | 5069 | 2 |
| 3 | 3476 | 182 |
| 4 | 2569 | 3 |
| 5 | 2072 | 2 |
| 6 | 2072 | 3 |
| 7 | 1574 | 3 |
| 8 | 1570 | 2 |

On observe une diminution quasi-linéaire du temps d'exécution jusqu'à 5 workers, puis un ralentissement de la progression pour 6 à 8 workers.

### 5.2 Speedup et efficacité

Le **speedup** est défini comme le rapport entre le temps d'exécution avec 1 worker et le temps avec n workers :

```
S(n) = T(1) / T(n)
```

L'**efficacité** mesure l'utilisation des ressources :

```
E(n) = S(n) / n
```

![Speedup](appli_dist_minimal/results/speedup.png)

Figure 7 : Speedup et efficacité en fonction du nombre de workers

| Workers | Speedup | Efficacité |
|---------|---------|------------|
| 1 | 1.00 | 100.0% |
| 2 | 1.99 | 99.3% |
| 3 | 2.90 | 96.5% |
| 4 | 3.92 | 98.0% |
| 5 | 4.86 | 97.2% |
| 6 | 4.86 | 81.0% |
| 7 | 6.40 | 91.4% |
| 8 | 6.41 | 80.1% |

Le speedup maximal atteint est de 6.41x pour 8 workers, soit une efficacité de 80%. Cette valeur inférieure à l'idéal (8x) s'explique par plusieurs facteurs analysés dans la section suivante.

---

## 6. Modélisation analytique

### 6.1 Formulation du modèle

Le temps total d'exécution est modélisé par la formule suivante :

```
T_total(n) = T_launch + T_exec(n)
```

Où :

- `T_launch` : Temps de lancement des workers (constant, environ 2.5 s)
- `T_exec(n)` : Temps d'exécution des tâches avec n workers

Le temps d'exécution se décompose en :

```
T_exec(n) = T_parallel(n) + T_global + T_comm(n)
```

Avec :

- `T_parallel(n)` : Temps d'exécution des 20 tâches parallèles
- `T_global` : Temps de la tâche finale (merge séquentiel)
- `T_comm(n)` : Overhead de communication RPC

#### Temps des tâches parallèles

```
T_parallel(n) = (1/n) * Somme_{i=1}^{20} T_tache(i)
```

Où le temps d'une tâche individuelle est :

```
T_tache(i) = T_IO(i) + T_CPU(i)
           = (L_file + Size_i / B_file) + k_cpu * Size_i
```

- `T_IO(i)` : Temps d'entrée/sortie (lecture/écriture fichier)
- `T_CPU(i)` : Temps de calcul CPU (grep, sort, uniq)

#### Temps de la tâche finale

```
T_global = L_file
```

La tâche finale consiste principalement en des opérations d'E/S sur les fichiers d'index.

#### Overhead de communication

```
T_comm(n) = (42 * RTT) / n
```

Où 42 = 21 tâches * 2 appels RPC (RequestTask + ReportResult), parallélisés sur n workers.

### 6.2 Paramètres du modèle

Les paramètres ont été mesurés expérimentalement via des benchmarks ping-pong sur Grid5000 :

| Paramètre | Description | Source | Valeur |
|-----------|-------------|--------|--------|
| L_file | Latence E/S fichier | Ping-pong FILE (size=1) | 1.170 ms |
| B_file | Débit E/S fichier | Ping-pong FILE (régression) | 200 MB/s |
| RTT | Latence réseau RPC | Ping-pong MESSAGE | 0.250 ms |
| k_cpu | Coefficient temps CPU | Calibré sur T_exec(1) | 1.776 us/byte |
| T_launch | Temps de lancement | Mesuré (CSV) | 2.500 s |

La calibration du paramètre `k_cpu` est effectuée à partir du temps d'exécution expérimental avec 1 worker :

```
k_cpu = (T_exec(1) - T_IO_total - T_global - T_comm(1)) / Somme(Size_i)
```

### 6.3 Comparaison théorique et expérimentale

Le graphique suivant compare les prédictions du modèle avec les mesures expérimentales :

![Comparaison théorique et expérimentale](appli_dist_minimal/results/theo_vs_exp_nancy.png)

Figure 8 : Comparaison entre le modèle théorique et les mesures expérimentales (gauche : temps d'exécution, droite : analyse des écarts)

| Workers | T_exp (ms) | T_theo (ms) | Écart (ms) | Écart (%) |
|---------|------------|-------------|------------|-----------|
| 1 | 10067 | 10067 | 0 | 0.0% |
| 2 | 5069 | 5034 | +35 | +0.7% |
| 3 | 3476 | 3356 | +120 | +3.4% |
| 4 | 2569 | 2518 | +52 | +2.0% |
| 5 | 2072 | 2014 | +58 | +2.8% |
| 6 | 2072 | 1679 | +393 | +19.0% |
| 7 | 1574 | 1439 | +135 | +8.5% |
| 8 | 1570 | 1259 | +311 | +19.8% |

#### Analyse des écarts

Le modèle présente une bonne précision (écart < 5%) pour 1 à 5 workers. Au-delà, l'écart augmente jusqu'à environ 20%. Les sources d'écart identifiées sont :

1. **Déséquilibre de charge** : Les tâches ont des tailles hétérogènes (50 KB à 500 KB). Le modèle suppose une répartition parfaite (Somme/n), mais en réalité certains workers terminent avant d'autres.

2. **Hétérogénéité du cluster** : Les performances CPU et la latence réseau varient d'un noeud à l'autre au sein du même cluster.

3. **Loi d'Amdahl** : La tâche finale `global.idx` est séquentielle et doit attendre la complétion de toutes les tâches parallèles, ce qui limite le speedup maximal atteignable.

4. **Contention sur le master** : Avec un nombre élevé de workers, les requêtes RPC simultanées peuvent créer une file d'attente sur le master.

---

## 7. Structure du code source

```
appli_dist_minimal/
|
+-- master/                     # Code du noeud master
|   +-- main.go                 # Point d'entrée, serveur RPC
|   +-- scheduler.go            # Ordonnancement des tâches
|   +-- dag.go                  # Gestion du graphe de dépendances
|   +-- metrics.go              # Collecte des métriques
|   +-- types.go                # Structures de données partagées
|
+-- worker/                     # Code des noeuds workers
|   +-- main.go                 # Point d'entrée, client RPC
|   +-- executor.go             # Exécution des commandes
|
+-- scripts/                    # Scripts utilitaires
|   +-- generate_docs.py        # Génération des fichiers de test
|   +-- generate_graphs.py      # Génération des graphiques
|   +-- compare_theo_exp_nancy.py  # Comparaison modèle/expérimental
|   +-- run_g5k.sh              # Script de déploiement Grid5000
|   +-- test_local.sh           # Script de test local
|
+-- experiments/                # Scripts d'expérimentation
|   +-- run_simple.sh           # Exécution des expériences
|
+-- results/                    # Résultats des expériences
|   +-- nancy.csv               # Mesures Nancy
|   +-- lyon.csv                # Mesures Lyon
|   +-- strasbourg.csv          # Mesures Strasbourg
|   +-- toulouse.csv            # Mesures Toulouse
|   +-- execution_time.png      # Graphique temps d'exécution
|   +-- speedup.png             # Graphique speedup
|   +-- theo_vs_exp_nancy.png   # Comparaison théorique/expérimental
|
+-- Makefile.sample             # Exemple de Makefile pour le DAG
+-- go.mod                      # Fichier de module Go
```

---

## 8. Guide d'utilisation

### 8.1 Prérequis

- Go 1.21 ou supérieur
- Python 3.8 ou supérieur (pour les scripts d'analyse)
- Accès à Grid5000 (pour les expériences distribuées)

### 8.2 Compilation

```bash
cd appli_dist_minimal

# Compilation du master
go build -o master/main master/*.go

# Compilation du worker
go build -o worker/main worker/*.go
```

### 8.3 Test local

```bash
# Générer les fichiers de test
python3 scripts/generate_docs.py -n 20 -o ./data/docs

# Lancer le test local
./scripts/test_local.sh
```

### 8.4 Déploiement sur Grid5000

```bash
# Connexion à Grid5000
ssh nancy.g5k

# Réservation des noeuds
oarsub -I -l nodes=9,walltime=1:00:00

# Exécution des expériences
./experiments/run_simple.sh nancy $(cat $OAR_NODEFILE | uniq)
```

### 8.5 Analyse des résultats

```bash
# Génération des graphiques
python3 scripts/generate_graphs.py

# Comparaison théorique/expérimental
python3 scripts/compare_theo_exp_nancy.py
```

---

## 9. Références

1. Grid5000 : https://www.grid5000.fr/
2. Go RPC : https://pkg.go.dev/net/rpc
3. Amdahl, G. M. (1967). "Validity of the single processor approach to achieving large scale computing capabilities". AFIPS Conference Proceedings.

---

Auteurs : Projet réalisé dans le cadre du cours de Systèmes Distribués, Ensimag, 2024-2025.
