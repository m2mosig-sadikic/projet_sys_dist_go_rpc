package main

import (
    "fmt"
    "os"

    "sysd-make/internal/parser"
    "sysd-make/internal/graph"
)

func main() {

    // --- ARGUMENTS ---
    if len(os.Args) < 2 {
        fmt.Println("Usage: make_seq <path/to/Makefile>")
        os.Exit(1)
    }

    path := os.Args[1]
    fmt.Println("Lecture du Makefile :", path)

    // --- PARSING ---
    mf, err := parser.ParseMakefile(path)
    if err != nil {
        panic(err)
    }

    fmt.Printf("\nMakefile parsé : %+v\n\n", mf)

    // --- GRAPHE ---
    g, err := graph.BuildGraph(mf)
    if err != nil {
        panic(err)
    }

    fmt.Println("Graphe construit (format brut) :")
    for target, node := range g.Nodes {
        fmt.Printf("%s", target)
        for _, dep := range node.Deps {
            fmt.Printf("%s ", dep.Target)
        }
        fmt.Println()
    }

    fmt.Println()
    graph.PrintGraphASCII(g)

    // --- TOPOSORT ---
    order, err := graph.TopoSort(g)
    if err != nil {
        panic(err)
    }

    fmt.Println("Ordre d'exécution topologique :")
    for _, t := range order {
        fmt.Println(" -", t)
    }

    fmt.Println("\n Exécution complète (simulation, pas de commandes).")
}

