package launcher

import (
    "fmt"
    "os"
    "time"
)

// Interface pour tester
type LoggerInterface interface {
    Log(msg string) error
}

// Logger réel
type Logger struct {
    file *os.File
}

func NewLogger(path string) (*Logger, error) {
    f, err := os.OpenFile(path, os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0644)
    if err != nil {
        return nil, err
    }
    return &Logger{file: f}, nil
}

func (l *Logger) Close() {
    l.file.Close()
}

func (l *Logger) Log(line string) error {
    timestamp := time.Now().Format("2006-01-02 15:04:05")
    _, err := l.file.WriteString(fmt.Sprintf("%s | %s\n", timestamp, line))
    return err
}
