package distributed

import (
    "fmt"
    "net/rpc"
    "os"
    "path/filepath"

    "sysd-make/internal/graph"
    "sysd-make/internal/types"
)

type DistributedMaster struct {
    Workers []string
    Next    int
}

func NewMaster(workers []string) *DistributedMaster {
    return &DistributedMaster{Workers: workers}
}

func (m *DistributedMaster) pickWorker() string {
    w := m.Workers[m.Next]
    m.Next = (m.Next + 1) % len(m.Workers)
    return w
}

// Envoi d'un fichier au worker
func sendFile(worker string, filePath string) error {

    data, err := os.ReadFile(filePath)
    if err != nil {
        return err
    }

    args := struct {
        Path string
        Data []byte
    }{
        Path: filepath.Base(filePath),
        Data: data,
    }

    var reply bool

    client, err := rpc.Dial("tcp", worker)
    if err != nil {
        return err
    }
    defer client.Close()

    return client.Call("Worker.PutFile", args, &reply)
}

// Exécution distante d'une règle
func (m *DistributedMaster) execOnWorker(worker string, rule types.Rule) error {

    client, err := rpc.Dial("tcp", worker)
    if err != nil {
        return err
    }
    defer client.Close()

    req := ExecRequest{
        Target: rule.Target,
        Cmd:    rule.Cmd,
    }

    var res ExecResponse

    err = client.Call("Worker.Execute", req, &res)
    if err != nil {
        return err
    }

    if !res.Success {
        return fmt.Errorf(res.Error)
    }

    fmt.Println("✓ OK :", rule.Target)
    return nil
}

func (m *DistributedMaster) RunDistributed(makefile types.Makefile) error {

    g, err := graph.BuildGraph(&makefile)
    if err != nil {
        return err
    }

    order, err := graph.TopoSort(g)
    if err != nil {
        return err
    }

    fmt.Println("\n=== Début exécution distribuée ===")

    for _, target := range order {

        rule := makefile.Rules[target]

        worker := m.pickWorker()
        fmt.Println("[MASTER] Envoi →", worker, "::", target)

        // ➤ TRANSFERT DES FICHIERS DE DÉPENDANCES
        for _, dep := range rule.Deps {
            depFile := dep + ".txt"
            if _, err := os.Stat(depFile); err == nil {
                sendFile(worker, depFile)
            }
        }

        // ➤ EXÉCUTION DISTANTE
        err := m.execOnWorker(worker, rule)
        if err != nil {
            return err
        }
    }

    fmt.Println("\n=== Exécution distribuée terminée ===")
    return nil
}

