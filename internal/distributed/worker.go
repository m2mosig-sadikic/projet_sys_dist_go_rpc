package distributed

import (
    "bytes"
    "fmt"
    "net"
    "net/rpc"
    "os"
    "os/exec"
    "path/filepath"
)

type Worker struct {
    BaseDir string
}

// Lecture d’un fichier depuis le worker
func (w *Worker) GetFile(path string, reply *[]byte) error {
    full := filepath.Join(w.BaseDir, path)

    data, err := os.ReadFile(full)
    if err != nil {
        return err
    }

    *reply = data
    return nil
}

// Écriture d’un fichier reçu du master
func (w *Worker) PutFile(args struct {
    Path string
    Data []byte
}, reply *bool) error {

    full := filepath.Join(w.BaseDir, args.Path)

    os.MkdirAll(filepath.Dir(full), 0o755)

    err := os.WriteFile(full, args.Data, 0o644)
    if err != nil {
        return err
    }

    *reply = true
    return nil
}

// Exécution d’une commande dans le répertoire du worker
func (w *Worker) Execute(req ExecRequest, res *ExecResponse) error {

    if req.Cmd == "" {
        res.Success = true
        return nil
    }

    fmt.Printf("[WORKER] (%s) Exécution : %s\n", req.Target, req.Cmd)

    cmd := exec.Command("sh", "-c", req.Cmd)
    cmd.Dir = w.BaseDir

    var out bytes.Buffer
    cmd.Stdout = &out
    cmd.Stderr = &out

    err := cmd.Run()

    res.Output = out.String()

    if err != nil {
        res.Success = false
        res.Error = err.Error()
        return nil
    }

    res.Success = true
    return nil
}

func StartWorker(port string) error {

    base := "/tmp/sysd_worker_" + port
    os.MkdirAll(base, 0o755)

    w := &Worker{BaseDir: base}

    server := rpc.NewServer()
    server.Register(w)

    ln, err := net.Listen("tcp", ":"+port)
    if err != nil {
        return err
    }

    fmt.Println("[WORKER] En écoute sur port", port, "— répertoire :", base)

    for {
        conn, _ := ln.Accept()
        go server.ServeConn(conn)
    }
}

