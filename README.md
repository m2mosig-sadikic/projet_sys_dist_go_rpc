# Distributed Makefile — Launcher Module (Go RPC Project)

Ce dossier contient le module **Launcher**, utilisé pour exécuter des commandes shell
dans le cadre du projet de Makefile distribué (Grid5000 + Go RPC).

Il s'agit d'un composant utilisé par les autres modules du projet (workers, scheduler,
coordinator, etc.).  
Le launcher fournit :

- l’exécution fiable d’une commande shell
- la capture du stdout/stderr
- le code de retour du processus
- la mesure précise du temps d’exécution
- un logger dédié pour la traçabilité

---

# 📦 Architecture du module
```bash
project
┣ 📂cmd
┃ ┗ 📂launcher
┃ └── main.go → point d’entrée exécutable
┣ 📂pkg
┃ ┗ 📂launcher
┃ ├── launcher.go → exécution des commandes
┃ ├── logger.go → gestion des logs
┃ └── types.go → structures de données
┣ 📂tests
┃ ┗ 📂launcher
┃ ├── launch_test.go → tests unitaires
| ├── launch_bench_test.go → benchmarks de performance
┃ ├── launcher.go → copie isolée pour tests
┃ ├── logger.go → copie isolée pour tests
┃ └── types.go → copie isolée pour tests
┣ go.mod
```

---

# 🚀 Utilisation

Le launcher peut être utilisé soit :

- en tant que **binaire** compilé
- via `go run`
- intégré comme **module** dans les autres composants du projet

## ▶️ 1. Exécution simple avec `go run`

go run ./cmd/launcher --cmd "echo Bonjour"

## ▶️ 2. Compilation

go build -o launcher ./cmd/launcher


Puis :

./launcher --cmd "uname -a"


## ▶️ 3. Intégration dans un autre module Go

```go
import "project/pkg/launcher"

func main() {
    log, _ := launcher.NewLogger("exec.log")
    l := launcher.NewLauncher(log)

    res := l.Run("ls -l")

    fmt.Println(res.Stdout)
}
```

# 📚 Description du comportement

Le launcher :

1. Exécute la commande via /bin/sh -c

2. Capture stdout et stderr

3. Récupère le code retour (Exit Code)

4. Mesure la durée dexécution

5. Log tout dans exec.log

Exemple d’entrée :
```bash
--cmd "sleep 1"
```
Exemple d’extrait de log :

EXEC: sleep 1
EXIT CODE: 0
STDOUT:
STDERR:
DURATION: 1.0027s


# 🧪 Tests unitaires

Les tests sont isolés dans :

tests/launcher/

Ils peuvent être exécutés avec :

go test ./tests/launcher -v


Les tests actuels couvrent :

- exécution d’une commande simple
- gestion des erreurs
- codes de retour non nuls
- commandes pipées
- enchaînements de commandes (cmd1 && cmd2)


⚡ Mesures de performance (Benchmarks)

Ce module inclut également des benchmarks Go permettant de mesurer :

la performance brute du launcher (overhead interne)

le coût minimal d’une commande vide (/bin/sh -c "")

le coût d’une commande courte (true, echo hello)

Ces benchmarks permettent d’isoler le coût intrinsèque du launcher, indépendamment du réseau, du RPC ou du système distribué.

▶️ Exécution des benchmarks
```bash
go test ./tests/launcher -bench=. -run=^$

```

Les résultats permettent de déterminer :

le coût du spawn de processus

la latence minimale locale

la limite de débit du launcher avant RPC

🌐 Intégration dans le système distribué

Dans la suite du projet (ping-pong RPC + Grid5000), le launcher servira de base pour mesurer :

1️⃣ Performance locale

Benchmark → coût intrinsèque du launcher.

2️⃣ Performance RPC

Ping-pong Go RPC → latence + débit.

3️⃣ Performance I/O

Ping-pong + lecture/écriture de fichiers.

4️⃣ Performance globale distribuée

Coût total : RPC + lancement de commande + I/O + orchestration.

Exemple de sortie

```bash
goos: linux
goarch: amd64
pkg: project/tests/launcher
cpu: 11th Gen Intel(R) Core(TM) i5-1135G7 @ 2.40GHz
BenchmarkLauncherEcho-8      	    2239	    512981 ns/op
BenchmarkRunEmptyCommand-8   	    2300	    503692 ns/op
BenchmarkRunTrue-8           	    2256	    859548 ns/op
BenchmarkRunEcho-8           	    2336	    507876 ns/op
PASS
ok  	project/tests/launcher	7.339s
```