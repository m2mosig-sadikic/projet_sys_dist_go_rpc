package launcher

import (
    "strings"
    "testing"
    "time"
)

type FakeLogger struct{}
func (f *FakeLogger) Log(msg string) error { return nil }

func TestEcho(t *testing.T) {
    launcher := NewLauncher(&FakeLogger{})
    result := launcher.Run("echo Yo yo yooooooo")

    if strings.TrimSpace(result.Stdout) != "Yo yo yooooooo" {
        t.Errorf("STDOUT incorrect, attendu 'Yo yo yooooooo', obtenu '%s'", result.Stdout)
    }
    if result.ExitCode != 0 {
        t.Errorf("ExitCode incorrect, attendu 0, obtenu '%d'", result.ExitCode)
    }
    if result.Error != nil {
        t.Errorf("Erreur inattendue: %v", result.Error)
    }
}

func TestCommandNotFound(t *testing.T) {
    launcher := NewLauncher(&FakeLogger{})
    result := launcher.Run("commande_qui_n_existe_pas")

    if result.ExitCode == 0 {
        t.Errorf("ExitCode incorrect, attendu != 0, obtenu '%d'", result.ExitCode)
    }
    if result.Error == nil {
        t.Errorf("Erreur attendue mais obtenue nil")
    }
}

func TestSleepDuration(t *testing.T) {
    launcher := NewLauncher(&FakeLogger{})

    start := time.Now()
    result := launcher.Run("sleep 1")
    elapsed := time.Since(start)

    if result.Duration < time.Second {
        t.Errorf("Durée trop courte : %v", result.Duration)
    }
    if elapsed < time.Second {
        t.Errorf("Durée mesurée incorrecte : %v", elapsed)
    }
}

func TestStderr(t *testing.T) {
    launcher := NewLauncher(&FakeLogger{})

    result := launcher.Run("ls fichier_inexistant")

    if len(result.Stderr) == 0 {
        t.Errorf("Aucune erreur STDERR retournée")
    }
    if result.ExitCode == 0 {
        t.Errorf("ExitCode attendu non 0, obtenu %d", result.ExitCode)
    }
}

func TestPipedCommand(t *testing.T) {
	launcher := NewLauncher(&FakeLogger{})

	result := launcher.Run(`echo "hello" | wc -c`)

	// wc -c compte le nombre de caractères, donc 6 avec retour à la ligne
	trim := strings.TrimSpace(result.Stdout)
	if trim != "6" {
		t.Errorf("Résultat incorrect pour la commande pipée, attendu 6, obtenu '%s'", trim)
	}

	if result.ExitCode != 0 {
		t.Errorf("ExitCode incorrect, attendu 0, obtenu %d", result.ExitCode)
	}

	if result.Error != nil {
		t.Errorf("Erreur inattendue : %v", result.Error)
	}
}


func TestAndCommand(t *testing.T) {
	launcher := NewLauncher(&FakeLogger{})

	result := launcher.Run(`echo "ok" && echo "done"`)

	output := strings.TrimSpace(result.Stdout)

	if output != "ok\ndone" && output != "ok done" {
		t.Errorf("Sortie incorrecte pour '&&', obtenu : %s", result.Stdout)
	}

	if result.ExitCode != 0 {
		t.Errorf("ExitCode incorrect, attendu 0, obtenu %d", result.ExitCode)
	}
}


func TestOrCommand(t *testing.T) {
	launcher := NewLauncher(&FakeLogger{})

	result := launcher.Run(`false || echo "fallback"`)

	if strings.TrimSpace(result.Stdout) != "fallback" {
		t.Errorf("Sortie incorrecte pour '||', obtenu : %s", result.Stdout)
	}

	if result.ExitCode != 0 {
		t.Errorf("ExitCode attendu non 0, obtenu %d", result.ExitCode)
	}
}


func BenchmarkLauncherEcho(b *testing.B) {
	launcher := NewLauncher(&FakeLogger{})

	for i := 0; i < b.N; i++ {
		launcher.Run("echo test")
	}
}
