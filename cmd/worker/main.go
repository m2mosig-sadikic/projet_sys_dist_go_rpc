package main

import (
    "fmt"
    "os"
    "sysd-make/internal/distributed"
)

func main() {

    if len(os.Args) < 2 {
        fmt.Println("Usage: worker <port>")
        os.Exit(1)
    }

    port := os.Args[1]
    fmt.Println("Worker démarré sur port", port)

    err := distributed.StartWorker(port)
    if err != nil {
        panic(err)
    }
}
