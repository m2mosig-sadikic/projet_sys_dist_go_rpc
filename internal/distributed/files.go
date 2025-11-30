package distributed

import (
    "io"
    "os"
    "path/filepath"
)

// CopyFile recopie un fichier local (non utilisé mais disponible si besoin)
func CopyFile(src, dst string) error {
    os.MkdirAll(filepath.Dir(dst), 0o755)

    in, err := os.Open(src)
    if err != nil {
        return err
    }
    defer in.Close()

    out, err := os.Create(dst)
    if err != nil {
        return err
    }
    defer out.Close()

    _, err = io.Copy(out, in)
    return err
}

