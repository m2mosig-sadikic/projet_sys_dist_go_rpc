package launcher

import (
    "os"
    "time"
)

type Logger interface {
    Log(message string) error
    Close() error
}

type FileLogger struct {
    file *os.File
}

func NewLogger(path string) (*FileLogger, error) {
    f, err := os.OpenFile(path, os.O_CREATE|os.O_WRONLY|os.O_APPEND, 0644)
    if err != nil {
        return nil, err
    }
    return &FileLogger{file: f}, nil
}

func (l *FileLogger) Log(msg string) error {
    timestamp := time.Now().Format(time.RFC3339)
    _, err := l.file.WriteString(timestamp + " " + msg + "\n")
    return err
}

func (l *FileLogger) Close() error {
    return l.file.Close()
}
