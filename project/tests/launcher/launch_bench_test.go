package launcher_test

import (
    "project/pkg/launcher"
    "testing"
)

type NoopLogger struct{}
func (n *NoopLogger) Log(msg string) error { return nil }
func (n *NoopLogger) Close() error         { return nil }

func BenchmarkRunEmptyCommand(b *testing.B) {
    log := &NoopLogger{}
    l := launcher.NewLauncher(log)

    for i := 0; i < b.N; i++ {
        l.Run("") // commande vide → overhead pur du launcher
    }
}

func BenchmarkRunTrue(b *testing.B) {
    log := &NoopLogger{}
    l := launcher.NewLauncher(log)

    for i := 0; i < b.N; i++ {
        l.Run("true") // commande instantanée
    }
}

func BenchmarkRunEcho(b *testing.B) {
    log := &NoopLogger{}
    l := launcher.NewLauncher(log)

    for i := 0; i < b.N; i++ {
        l.Run("echo hello") // commande ultra-rapide
    }
}
