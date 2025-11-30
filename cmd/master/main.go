package main

import (
    "fmt"
    "os"

    "sysd-make/internal/distributed"
    "sysd-make/internal/parser"
)

func main() {

    if len(os.Args) < 3 {
        fmt.Println("Usage: master <makefile> <worker1:port> ...")
        os.Exit(1)
    }

    mf, err := parser.ParseMakefile(os.Args[1])
    if err != nil {
        panic(err)
    }

    workers := os.Args[2:]
    master := distributed.NewMaster(workers)

    err = master.RunDistributed(&mf)
    if err != nil {
        panic(err)
    }
}
