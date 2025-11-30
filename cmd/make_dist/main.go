package main

import (
    "fmt"
    "os"

    "sysd-make/internal/parser"
    "sysd-make/internal/distributed"
)

func main() {

    if len(os.Args) < 3 {
        fmt.Println("Usage: make_dist <makefile> <worker1> <worker2> ...")
        os.Exit(1)
    }

    makefilePath := os.Args[1]
    workers := os.Args[2:]

    fmt.Println("Makefile:", makefilePath)
    fmt.Println("Workers :", workers)

    // Parser le Makefile
    mf, err := parser.ParseMakefile(makefilePath)
    if err != nil {
        panic(err)
    }

    // Construire le master distribué
    master := distributed.NewMaster(workers)

    // Lancer l'exécution distribuée
    err = master.RunDistributed(*mf)  // <-- correction ici
    if err != nil {
        panic(err)
    }

    fmt.Println("Make distribué terminé.")
}

