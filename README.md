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
┃ ├── launcher.go → copie isolée pour tests
┃ ├── logger.go → copie isolée pour tests
┃ └── types.go → copie isolée pour tests
┣ go.mod
└ README.md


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

# 📚 Description du comportement

Le launcher :

1. Exécute la commande via /bin/sh -c

2. Capture stdout et stderr

3. Récupère le code retour (Exit Code)

4. Mesure la durée d'exécution

5. Log tout dans exec.log

Exemple d’entrée :

--cmd "sleep 1"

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