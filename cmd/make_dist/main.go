package main

import (
    "fmt"
    "os"
    "sysd-make/internal/distributed"
    "sysd-make/internal/parser"
)

func main() {

    if len(os.Args) < 3 {
        fmt.Println("Usage: make_dist <makefile> <worker1> <worker2> ...")
        os.Exit(1)
    }

    makefilePath := os.Args[1]
    workers := os.Args[2:]

    mf, err := parser.ParseMakefile(makefilePath)
    if err != nil {
        panic(err)
    }

    master := distributed.NewMaster(workers)

    err = master.RunDistributed(*mf)
    if err != nil {
        panic(err)
    }

    fmt.Println("Make distribué terminé.")
}

