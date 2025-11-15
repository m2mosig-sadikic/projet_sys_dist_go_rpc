package main

import (
    "flag"
    "fmt"
    "log"
    "net"
    "net/rpc"
    "os"
    "sync"
    "time"
)

type PingArgs struct {
    Data      []byte
    ReplyAddr string
}

type PingReply struct{}

type PongArgs struct{
    Data []byte
}

type PongReply struct{}

type RPCNode struct {
    pongChan chan time.Time
    mu       sync.Mutex
}

func (n *RPCNode) Ping(args *PingArgs, reply *PingReply) error {
    conn, err := net.DialTimeout("tcp", args.ReplyAddr, 5*time.Second)
    if err != nil {
        return fmt.Errorf("cannot dial back to %s: %v", args.ReplyAddr, err)
    }
    client := rpc.NewClient(conn)
    defer client.Close()

    pongArgs := &PongArgs{Data: []byte{1}}
    var pongReply PongReply

    if err := client.Call("RPCNode.Pong", pongArgs, &pongReply); err != nil {
        return fmt.Errorf("pong error: %v", err)
    }
    return nil
}

func (n *RPCNode) Pong(args *PongArgs, reply *PongReply) error {
    n.mu.Lock()
    defer n.mu.Unlock()
    select {
    case n.pongChan <- time.Now():
    default:
        log.Println("Warning: pongChan full")
    }
    return nil
}

func startRPCServer(listenAddr string, node *RPCNode) error {
    if err := rpc.Register(node); err != nil {
        return err
    }
    l, err := net.Listen("tcp", listenAddr)
    if err != nil {
        return err
    }
    go rpc.Accept(l)
    return nil
}

func runPingPong(targetAddr, myListenAddr string, size int, iterations int, warmup int, node *RPCNode) ([]time.Duration, error) {
    conn, err := net.DialTimeout("tcp", targetAddr, 5*time.Second)
    if err != nil {
        return nil, fmt.Errorf("connection failed: %v", err)
    }
    client := rpc.NewClient(conn)
    defer client.Close()

    times := make([]time.Duration, 0, iterations)

    for i := 0; i < warmup+iterations; i++ {
        data := make([]byte, size)
        for j := range data {
            data[j] = byte(j % 256)
        }

        t1 := time.Now()

        pingArgs := &PingArgs{Data: data, ReplyAddr: myListenAddr}
        var pingReply PingReply

        done := make(chan error, 1)
        go func() {
            done <- client.Call("RPCNode.Ping", pingArgs, &pingReply)
        }()

        var t2 time.Time

        select {
        case t2 = <-node.pongChan:
            select {
            case err := <-done:
                if err != nil {
                    return nil, fmt.Errorf("ping RPC error: %v", err)
                }
            case <-time.After(5 * time.Second):
                return nil, fmt.Errorf("timeout waiting for ping RPC to complete")
            }
        case <-time.After(10 * time.Second):
            return nil, fmt.Errorf("timeout waiting for pong")
        }

        elapsed := t2.Sub(t1)
        if i >= warmup {
            times = append(times, elapsed)
        }
    }
    return times, nil
}

func avg(durations []time.Duration) time.Duration {
    if len(durations) == 0 {
        return 0
    }
    var sum time.Duration
    for _, d := range durations {
        sum += d
    }
    return sum / time.Duration(len(durations))
}

func main() {
    listen := flag.String("listen", "0.0.0.0:9000", "listen address")
    target := flag.String("target", "", "target address")
    advertise := flag.String("advertise", "", "callback address")
    size := flag.Int("size", 1, "message size")
    iters := flag.Int("iters", 10, "iterations")
    warmup := flag.Int("warmup", 2, "warmup iterations")
    rttSize1 := flag.Duration("rtt", 0, "RTT for size=1")
    flag.Parse()

    node := &RPCNode{pongChan: make(chan time.Time, 100)}

    if err := startRPCServer(*listen, node); err != nil {
        fmt.Fprintf(os.Stderr, "Cannot start RPC server: %v\n", err)
        os.Exit(1)
    }
    log.Printf("RPC server listening on %s\n", *listen)

    if *target == "" {
        log.Println("Server mode: waiting...")
        select{}
    }

    if *target == *listen {
        fmt.Fprintln(os.Stderr, "Error: target must differ from listen")
        os.Exit(1)
    }

    myAddr := *advertise
    if myAddr == "" {
        _, port, _ := net.SplitHostPort(*listen)
        hostname, _ := os.Hostname()
        myAddr = net.JoinHostPort(hostname, port)
    }

    log.Printf("Using callback address: %s\n", myAddr)

    time.Sleep(100 * time.Millisecond)

    log.Printf("Starting measurements to %s...\n", *target)

    times, err := runPingPong(*target, myAddr, *size, *iters, *warmup, node)
    if err != nil {
        fmt.Fprintf(os.Stderr, "Ping-pong error: %v\n", err)
        os.Exit(1)
    }

    avgt := avg(times)
    fmt.Printf("\n=== Results for size=%d bytes ===\n", *size)
    for i, d := range times {
        fmt.Printf("%02d: %v\n", i+1, d)
    }
    fmt.Printf("Avg (t2-t1): %v\n", avgt)

    if *size == 1 {
        latency := avgt / 2
        fmt.Printf("\n=== Affine model ===\nRTT=%v\nLatency=%v\n", avgt, latency)
        return
    }

    fmt.Printf("\n=== Affine model ===\n")
    if *rttSize1 > 0 {
        transfer := avgt - *rttSize1
        if transfer > 0 {
            tput := float64(*size) / transfer.Seconds()
            mbps := tput * 8 / 1_000_000
            fmt.Printf("RTT(size=1): %v\nTransfer: %v\nThroughput: %.2f MBps (%.2f Mbps)\n", *rttSize1, transfer, tput/1_000_000, mbps)
        } else {
            fmt.Println("Warning: negative transfer time")
        }
    } else {
        fmt.Println("Run size=1 first to compute RTT, then rerun with -rtt <RTT>")
    }
}
