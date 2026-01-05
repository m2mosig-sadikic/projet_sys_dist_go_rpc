# Cahier de Laboratoire — Projet Systèmes Distribués Go/RPC

## Projet : Makefile Distribué avec Go RPC sur Grid5000

**Cours** : Systèmes Distribués — Ensimag 2025-2026

**Membres de l'équipe** :
- AIT ALI Chaima
- NURNBERG Arthur
- SADIKI Chayma
- WANGA KOUDJO Dalice
- WOUAMBA Roy

---

## Table des matières

1. [Vue d'ensemble du projet](#1-vue-densemble-du-projet)
2. [Choix technologiques](#2-choix-technologiques)
3. [Organisation du dépôt](#3-organisation-du-dépôt)
4. [Axes de développement](#4-axes-de-développement)
   - 4.1 [Ping-Pong Message (RPC)](#41-ping-pong-message-rpc)
   - 4.2 [Ping-Pong File (I/O)](#42-ping-pong-file-io)
   - 4.3 [Parser Makefile](#43-parser-makefile)
   - 4.4 [Launcher](#44-launcher)
   - 4.5 [Application distribuée](#45-application-distribuée)
5. [Tests de performances](#5-tests-de-performances)
6. [Installation et déploiement](#6-installation-et-déploiement)
7. [Conclusions](#7-conclusions)

---

## 1. Vue d'ensemble du projet

Ce projet implémente un système de **Makefile distribué** permettant d'exécuter des tâches parallèles sur un cluster de machines. L'architecture repose sur le paradigme **Master/Worker** avec communication via **Go RPC**.

Le projet a été développé de manière incrémentale en plusieurs axes :

1. **Mesure des performances réseau** : Benchmarks ping-pong pour caractériser la latence et le débit
2. **Mesure des performances I/O** : Benchmarks de transfert de fichiers
3. **Parsing de Makefile** : Construction du graphe de dépendances (DAG)
4. **Launcher** : Exécution locale de commandes shell
5. **Application distribuée** : Intégration complète et déploiement sur Grid5000

L'application finale a été testée sur quatre sites Grid5000 (Nancy, Lyon, Strasbourg, Toulouse) avec jusqu'à 8 workers, atteignant une efficacité de 80%.

---

## 2. Choix technologiques

### Langage : Go

Nous avons choisi **Go** pour les raisons suivantes :

- **Simplicité** : Syntaxe claire, compilation rapide, binaires statiques
- **Concurrence native** : Goroutines et channels facilitent la programmation parallèle
- **RPC intégré** : Le package `net/rpc` offre une solution simple sans dépendances externes
- **Portabilité** : Compilation croisée facile pour Grid5000 (Linux amd64)

### Bibliothèques utilisées

| Bibliothèque | Usage |
|--------------|-------|
| `net/rpc` | Communication Master/Worker |
| `encoding/gob` | Sérialisation des messages RPC |
| `os/exec` | Exécution des commandes shell |
| `time` | Mesure des temps d'exécution |
| `sync` | Synchronisation (Mutex, WaitGroup) |

### Algorithmes

- **Tri topologique (Kahn)** : Ordonnancement des tâches selon les dépendances du DAG
- **Work-stealing dynamique** : Les workers demandent les tâches au master (pull model)
- **Régression linéaire** : Modélisation affine des performances réseau/I/O

---

## 3. Organisation du dépôt

Le projet est organisé en plusieurs branches, chacune correspondant à un axe de développement :

```
projet_sys_dist_go_rpc/
│
├── main                    # Branche principale (intégration)
├── pingpong-GoRPC          # Benchmarks réseau RPC
├── pingpong-Files          # Benchmarks transfert fichiers
├── parser                  # Parsing Makefile + Make séquentiel
├── launcher                # Module d'exécution de commandes
└── appli_dist              # Application distribuée complète
```

---

## 4. Axes de développement

### 4.1 Ping-Pong Message (RPC)

**Branche** : `pingpong-GoRPC`

**Objectif** : Mesurer la latence (RTT) et le débit des communications RPC sur Grid5000.

**Principe** :
- Un client envoie un message de taille variable au serveur
- Le serveur répond immédiatement (pong)
- On mesure le temps aller-retour (RTT)

**Méthodologie** :
- 5 warmups + 30 mesures par taille de message
- Tailles : 1 byte à 4 GB (progression logarithmique)
- Application du Théorème Central Limite pour les intervalles de confiance

**Résultats clés** :

| Site | Cluster | RTT min (ms) | Débit max (Gbps) |
|------|---------|--------------|------------------|
| Nancy | Gros | 0.50 | 10.6 |
| Strasbourg | Leckenstein | 1.00 | 11.8 |
| Lyon | Orion | 0.46 | 6.7 |
| Toulouse | Montcalm | 0.63 | 5.8 |

**Pour plus de détails** : Consulter la branche `pingpong-GoRPC` et le fichier `README.md` associé.

---

### 4.2 Ping-Pong File (I/O)

**Branche** : `pingpong-Files`

**Objectif** : Mesurer la latence et le débit des transferts de fichiers via RPC.

**Principe** :
```
Client                         Serveur
   │                              │
   │  1. Lire fichier local       │
   │  2. Envoyer via RPC ──────►  │
   │                              │  3. Écrire sur disque
   │  ◄────────── 4. Pong         │
   │                              │
   │  T = t2 - t1                 │
```

**Modèle affine** :
```
T(Size) = L + Size / B

Où :
- L = latence incompressible (ms)
- B = bande passante (MB/s)
```

**Résultats clés pour Nancy (Gros)** :

| Paramètre | Valeur |
|-----------|--------|
| L_file | 1.17 ms |
| B_file | 200 MB/s |
| R² | 0.998 |

Ces paramètres sont utilisés dans le modèle théorique de l'application distribuée.

**Pour plus de détails** : Consulter la branche `pingpong-Files` et le fichier `README.md` associé.

---

### 4.3 Parser Makefile

**Branche** : `parser`

**Objectif** : Implémenter une version séquentielle simplifiée de GNU Make.

**Composants** :
- **Parser** : Lecture du Makefile, extraction des cibles, dépendances et commandes
- **DAG** : Construction du graphe acyclique dirigé des dépendances
- **Scheduler** : Tri topologique (algorithme de Kahn) avec détection de cycles
- **Executor** : Exécution locale des commandes via `sh -c`

**Structure** :
```
internal/
├── parser/parser.go       # Parsing du Makefile
├── graph/graph.go         # Construction du DAG
├── graph/scheduler.go     # Tri topologique
├── types/types.go         # Structures de données
└── executor/executor.go   # Exécution des commandes
```

Cette partie constitue une étape préliminaire pour comprendre la structure d'un Makefile avant de passer à la version distribuée.

**Pour plus de détails** : Consulter la branche `parser` et le fichier `README.md` associé.

---

### 4.4 Launcher

**Branche** : `launcher`

**Objectif** : Module d'exécution fiable de commandes shell avec mesure du temps.

**Fonctionnalités** :
- Exécution via `/bin/sh -c`
- Capture stdout/stderr
- Code de retour du processus
- Mesure précise du temps d'exécution
- Logger dédié pour la traçabilité

**Benchmarks locaux** :

| Benchmark | Temps moyen |
|-----------|-------------|
| Commande vide | 503 µs |
| `echo hello` | 507 µs |
| `true` | 859 µs |

Ces mesures permettent d'isoler le coût intrinsèque du lancement de processus, indépendamment du réseau.

**Pour plus de détails** : Consulter la branche `launcher` et le fichier `README.md` associé.

---

### 4.5 Application distribuée

**Branche** : `appli_dist`

**Objectif** : Système complet de File Indexing distribué sur Grid5000.

**Architecture** :
```
         MASTER
    ┌──────────────┐
    │  - Parser    │
    │  - DAG       │
    │  - Scheduler │
    │  - Metrics   │
    └──────┬───────┘
           │ RPC (TCP:9001)
     ┌─────┼─────┐
     │     │     │
   Worker Worker Worker
     1     2     N
```

**Workflow** :
1. **Phase parallèle** : 20 fichiers (50-500 KB) indexés indépendamment
2. **Phase séquentielle** : Fusion des 20 index partiels en `global.idx`

**Protocole RPC** :
- `RequestTask()` : Worker demande une tâche
- `ReportResult()` : Worker rapporte le résultat

**Modélisation analytique** :
```
T_total(n) = T_launch + T_exec(n)

T_exec(n) = T_parallel(n) + T_global + T_comm(n)

T_tâche(i) = (L_file + Size_i/B_file) + k_cpu × Size_i
```

**Pour plus de détails** : Consulter la branche `appli_dist` et le fichier `README.md` associé.

---

## 5. Tests de performances

### 5.1 Méthodologie

**Protocole expérimental** :
- 4 sites Grid5000 : Nancy, Lyon, Strasbourg, Toulouse
- 1 à 8 workers par configuration
- 3 warmups + 5 mesures par configuration
- Données générées localement (évite NFS)

**Métriques collectées** :
- `t_launch` : Temps de déploiement des workers
- `t_execution` : Temps d'exécution des tâches
- `t_total` : Temps total
- Nombre de tâches complétées/échouées

### 5.2 Résultats

**Temps d'exécution (Nancy - Gros)** :

| Workers | T_exec (ms) | Speedup | Efficacité |
|---------|-------------|---------|------------|
| 1 | 10067 | 1.00 | 100% |
| 2 | 5069 | 1.99 | 99% |
| 4 | 2569 | 3.92 | 98% |
| 8 | 1570 | 6.41 | 80% |

### 5.3 Analyse

**Conformité aux attentes** :
- Le speedup est quasi-linéaire jusqu'à 5 workers
- L'efficacité de 80% à 8 workers est satisfaisante pour une architecture Master/Worker simple
- Le modèle théorique prédit correctement le comportement (erreur < 10% en moyenne)

**Passage à l'échelle** :
- Le système scale bien jusqu'à 5 workers
- Au-delà, des effets de saturation apparaissent (écart ~20%)

**Facteurs limitants identifiés** :

1. **Loi d'Amdahl** : La tâche finale séquentielle limite le speedup maximal
2. **Déséquilibre de charge** : Tâches hétérogènes (50-500 KB)
3. **Contention master** : Point unique de coordination
4. **Hétérogénéité cluster** : Performances variables entre nœuds

**Impact du nombre de cœurs** :
- Dans notre cas, le facteur limitant n'est pas le CPU mais l'ordonnancement et la synchronisation
- Chaque worker utilise un seul cœur pour exécuter `grep|sort|uniq`
- L'augmentation du nombre de workers (et donc de nœuds) améliore les performances jusqu'au point de saturation

### 5.4 Comparaison modèle/expérimental

| Workers | Écart (%) | Verdict |
|---------|-----------|---------|
| 1-5 | < 5% | Modèle valide |
| 6-8 | ~20% | Effets non modélisés |

Les écarts pour n > 5 s'expliquent par des phénomènes non capturés par le modèle affine simple : déséquilibre de charge, variabilité réseau, contention.

---

## 6. Installation et déploiement

### 6.1 Prérequis

- Go 1.21+
- Python 3.8+ (pour les scripts d'analyse)
- Accès Grid5000

### 6.2 Compilation

```bash
# Cloner le dépôt
git clone <url_gitlab>
cd projet_sys_dist_go_rpc

# Compiler l'application distribuée
cd appli_dist_minimal
go build -o master/main master/*.go
go build -o worker/main worker/*.go
```

### 6.3 Déploiement sur Grid5000

```bash
# 1. Connexion
ssh <login>@access.grid5000.fr
ssh nancy

# 2. Réservation
oarsub -I -l nodes=9,walltime=1:00:00

# 3. Exécution
./experiments/run_simple.sh nancy $(cat $OAR_NODEFILE | uniq)

# 4. Analyse
python3 scripts/generate_graphs.py
python3 scripts/compare_theo_exp_nancy.py
```

### 6.4 Test local

```bash
# Générer les données
python3 scripts/generate_docs.py -n 20

# Lancer le test
./scripts/test_local.sh
```

---

## 7. Conclusions

### 7.1 Objectifs atteints

- Implémentation complète d'un Makefile distribué en Go
- Déploiement et tests sur Grid5000 (4 sites, jusqu'à 8 workers)
- Modélisation analytique avec validation expérimentale
- Efficacité de 80% à 8 workers

### 7.2 Points forts de la solution

- **Simplicité** : Go RPC sans dépendances externes
- **Portabilité** : Binaires statiques, déploiement facile
- **Modularité** : Composants réutilisables (launcher, parser, pingpong)

### 7.3 Limites actuelles

- Architecture mono-master (goulot d'étranglement potentiel)
- Ordonnancement FIFO simple (pas d'optimisation LPT)
- Pas de tolérance aux pannes

### 7.4 Améliorations possibles

- Multi-master pour éliminer le SPOF
- Ordonnancement LPT (Longest Processing Time first)
- Réplication des tâches pour la tolérance aux pannes
- Extension à d'autres types d'applications MapReduce

---

## Références

1. Grid5000 : https://www.grid5000.fr/
2. Go RPC : https://pkg.go.dev/net/rpc
3. Amdahl, G. M. (1967). "Validity of the single processor approach to achieving large scale computing capabilities"

---

**Date de rédaction** : Janvier 2025