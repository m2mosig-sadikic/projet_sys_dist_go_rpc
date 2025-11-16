package launcher

import (
    "bytes"
    "os/exec"
    "strconv"
    "syscall"
    "time"
)

type Launcher struct {
    logger Logger   // <-- interface, plus struct *
}

func NewLauncher(logger Logger) *Launcher {
    return &Launcher{logger}
}

func (l *Launcher) Run(command string) CommandResult {
    start := time.Now()

    cmd := exec.Command("/bin/sh", "-c", command)

    var stdoutBuf, stderrBuf bytes.Buffer
    cmd.Stdout = &stdoutBuf
    cmd.Stderr = &stderrBuf

    err := cmd.Run()
    duration := time.Since(start)

    exitCode := 0
    if err != nil {
        if exitErr, ok := err.(*exec.ExitError); ok {
            if status, ok := exitErr.Sys().(syscall.WaitStatus); ok {
                exitCode = status.ExitStatus()
            }
        } else {
            exitCode = -1
        }
    }

    result := CommandResult{
        Command:  command,
        Stdout:   stdoutBuf.String(),
        Stderr:   stderrBuf.String(),
        ExitCode: exitCode,
        Duration: duration,
        Error:    err,
    }

    l.logger.Log("EXEC: " + command)
    l.logger.Log("EXIT CODE: " + strconv.Itoa(exitCode))
    if result.Stdout != "" {
        l.logger.Log("STDOUT: " + result.Stdout)
    }
    if result.Stderr != "" {
        l.logger.Log("STDERR: " + result.Stderr)
    }
    l.logger.Log("DURATION: " + result.Duration.String())

    return result
}
