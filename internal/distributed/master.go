package distributed

import (
    "fmt"
    "log"
    "net/rpc"

    "sysd-make/internal/types"
    "sysd-make/internal/graph"
)

// Master distribué : attribut les tâches aux workers
type DistributedMaster struct {
    Workers []string // adresses worker ex: ["localhost:8001", "localhost:8002"]
    Next    int      // index round-robin
}

// Constructeur
func NewMaster(workers []string) *DistributedMaster {
    return &DistributedMaster{
        Workers: workers,
        Next:    0,
    }
}

// Attribution round-robin
func (m *DistributedMaster) pickWorker() string {
    w := m.Workers[m.Next]
    m.Next = (m.Next + 1) % len(m.Workers)
    return w
}

// Exécution distribuée
func (m *DistributedMaster) RunDistributed(makefile types.Makefile) error {

    // Construire le graphe
    g, err := graph.BuildGraph(&makefile)
    if err != nil {
        return fmt.Errorf("erreur construction graphe : %w", err)
    }

    // Tri topologique
    order, err := graph.TopoSort(g)
    if err != nil {
        return fmt.Errorf("erreur topo sort : %w", err)
    }

    fmt.Println("\n=== Début exécution distribuée ===")

    // Exécuter les règles une par une
    for _, target := range order {

        rule := makefile.Rules[target]

        // pas de commande → rien à faire
        if rule.Cmd == "" {
            continue
        }

        workerAddr := m.pickWorker()
        fmt.Println("[MASTER] Envoi à", workerAddr, "->", target)

        // Connexion RPC
        client, err := rpc.Dial("tcp", workerAddr)
        if err != nil {
            return fmt.Errorf("erreur connexion worker %s : %w", workerAddr, err)
        }

        req := ExecRequest{
            Target: rule.Target,
            Cmd:    rule.Cmd,
        }

        var res ExecResponse

        // Appel RPC
        err = client.Call("Worker.Execute", req, &res)
        if err != nil {
            return fmt.Errorf("RPC error: %w", err)
        }

        // Vérification résultat
        if !res.Success {
            log.Println("[MASTER] Erreur exécutée :", res.Error)
        } else {
            fmt.Println("✓", target, "OK")
        }
    }

    fmt.Println("\n=== Exécution distribuée terminée ===")
    return nil
}

