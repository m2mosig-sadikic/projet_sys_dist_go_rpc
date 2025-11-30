package distributed

import (
    "bytes"
    "fmt"
    "net"
    "net/rpc"
    "os/exec"
)

// Worker structure RPC
type Worker struct{}

// Méthode RPC appelée par le master
func (w *Worker) Execute(req ExecRequest, res *ExecResponse) error {

    if req.Cmd == "" {
        res.Success = true
        return nil
    }

    fmt.Printf("[WORKER] Exécution de %s : %s\n", req.Target, req.Cmd)

    // Exécution réelle
    cmd := exec.Command("sh", "-c", req.Cmd)

    var out bytes.Buffer
    var stderr bytes.Buffer
    cmd.Stdout = &out
    cmd.Stderr = &stderr

    err := cmd.Run()

    res.Output = out.String() + stderr.String()

    if err != nil {
        res.Success = false
        res.Error = err.Error()
        return nil
    }

    res.Success = true
    return nil
}

// Lance un worker RPC sur un port donné
func StartWorker(port string) error {

    rpcServer := rpc.NewServer()
    err := rpcServer.Register(&Worker{})
    if err != nil {
        return fmt.Errorf("erreur register RPC: %w", err)
    }

    ln, err := net.Listen("tcp", ":"+port)
    if err != nil {
        return fmt.Errorf("listen error: %w", err)
    }

    fmt.Println("[WORKER] En écoute sur", port)
    for {
        conn, _ := ln.Accept()
        go rpcServer.ServeConn(conn)
    }
}
