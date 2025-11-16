package launcher

import "time"

type CommandResult struct {
    Command     string
    Stdout      string
    Stderr      string
    ExitCode    int
    Duration    time.Duration
    Error       error
}
