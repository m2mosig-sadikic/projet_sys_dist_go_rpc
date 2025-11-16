package main

import (
    "flag"
    "fmt"
    "os"
    "project/pkg/launcher"
)

func main() {
    cmd := flag.String("cmd", "", "Commande shell à exécuter")
    flag.Parse()

    if *cmd == "" {
        fmt.Println("Usage : launcher --cmd \"commande shell\"")
        os.Exit(1)
    }

    logger, err := launcher.NewLogger("exec.log")
    if err != nil {
        panic(err)
    }
    defer logger.Close()

    l := launcher.NewLauncher(logger)
    result := l.Run(*cmd)

    fmt.Println("STDOUT :", result.Stdout)
    fmt.Println("STDERR :", result.Stderr)
    fmt.Println("ExitCode :", result.ExitCode)
    fmt.Println("Durée :", result.Duration)
}
