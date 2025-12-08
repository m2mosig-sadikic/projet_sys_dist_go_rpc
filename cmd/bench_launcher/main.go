package main

import (
    "fmt"
    "os"
    "os/exec"
    "time"
)

// Lance un petit process ("true") et mesure le temps
func runOnce() time.Duration {
    cmd := exec.Command("true") // processus minimal POSIX

    start := time.Now()
    _ = cmd.Run()
    return time.Since(start)
}

func main() {
    const warmups = 5
    const runs = 20

    f, err := os.Create("launcher_results.csv")
    if err != nil {
        panic(err)
    }
    defer f.Close()

    // en-tête CSV
    _, _ = f.WriteString("run_id,duration_us\n")

    fmt.Println("Warmup...")
    for i := 0; i < warmups; i++ {
        runOnce()
    }

    fmt.Println("Mesures...")
    for i := 1; i <= runs; i++ {
        d := runOnce().Microseconds()
        fmt.Printf("Run %d: %d µs\n", i, d)
        _, _ = f.WriteString(fmt.Sprintf("%d,%d\n", i, d))
    }

    fmt.Println("Terminé. Résultats dans launcher_results.csv")
}

