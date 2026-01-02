package main

import (
	"flag"
	"fmt"
	"io"
	"log"
	"net"
	"net/rpc"
	"os"
	"path/filepath"
	"sync"
	"time"
)

type PingArgs struct {
	Data      []byte
	ReplyAddr string
}

type PingReply struct{}

type PongArgs struct {
	Data []byte
}

type PongReply struct{}

type RPCNode struct {
	pongChan chan time.Time
	mu       sync.Mutex
	fileCache map[string]*os.File
	fileMu    sync.Mutex
}

type FileChunk struct {
	Filename string
	Offset   int64
	Data     []byte
	Final    bool
}

type FileChunkReply struct{}

type ReadFileArgs struct {
	Name string
}

type ReadFileReply struct {
	Data []byte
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

func (n *RPCNode) getOrCreateFile(filename string) (*os.File, error) {
	n.fileMu.Lock()
	defer n.fileMu.Unlock()

	if f, ok := n.fileCache[filename]; ok {
		return f, nil
	}

	f, err := os.OpenFile(filename, os.O_CREATE|os.O_WRONLY, 0644)
	if err != nil {
		return nil, err
	}

	if n.fileCache == nil {
		n.fileCache = make(map[string]*os.File)
	}
	n.fileCache[filename] = f
	return f, nil
}

func (n *RPCNode) closeFile(filename string) {
	n.fileMu.Lock()
	defer n.fileMu.Unlock()

	if f, ok := n.fileCache[filename]; ok {
		f.Sync()
		f.Close()
		delete(n.fileCache, filename)
	}
}

// ouvre le fichier déposé, va jusqu'à l'offset et y écrit le chunk envoyé
// parce que la tête de fonction suit le format d'une fonction RPC, la fonction est automatiquement reconnue
func (n *RPCNode) ReceiveFileChunk(args *FileChunk, reply *FileChunkReply) error {
	f, err := n.getOrCreateFile(args.Filename)
	if err != nil {
		return fmt.Errorf("cannot open file: %v", err)
	}

	if _, err := f.WriteAt(args.Data, args.Offset); err != nil {
		return fmt.Errorf("write error: %v", err)
	}

	if args.Final {
		n.closeFile(args.Filename)
		log.Printf("File %s fully received\n", args.Filename)
	}
	return nil
}

func computeChunkSize(fileSize int64) int {
	const (
		minChunk     = 64 * 1024        // 64 Ko
		maxChunk     = 16 * 1024 * 1024 // 4 Mo
		targetChunks = 1024             // nombre de chunks souhaité
	)

	// taille de chunk idéale = taille fichier / targetChunks
	chunkSize := int(fileSize / targetChunks)

	if chunkSize < minChunk {
		return minChunk
	} else if chunkSize > maxChunk {
		return maxChunk
	}
	return chunkSize
}

// répartit le fichier fourni
// appele la fonction RPC de recevoir chaque chunk pour reconstruire le fichier à l'autre côté
func sendFile(client *rpc.Client, filepath, remoteFilename string) error {
	f, err := os.Open(filepath)
	if err != nil {
		return fmt.Errorf("cannot open file: %v", err)
	}
	defer f.Close()

	// const chunkSize = 1 * 1024 * 1024 * 1024 // 2 Go
	stat, _ := os.Stat(filepath)
	chunkSize := computeChunkSize(stat.Size())

	const pipelineDepth = 4
	pending := make([]*rpc.Call, 0, pipelineDepth)

	buf := make([]byte, chunkSize) // crée une slice de la taille de chunkSize
	offset := int64(0)

	for {
		n, err := f.Read(buf) // n: nombre d'octets lus
		if err != nil && err != io.EOF {
			return fmt.Errorf("read error: %v", err)
		}

		final := (err == io.EOF) // final true si fin du fichier trouvé dans le buffer
		data := make([]byte, n)
		copy(data, buf[:n])

		chunk := &FileChunk{
			Filename: remoteFilename,
			Offset:   offset,
			Data:     data,
			Final:    final,
		}

		var reply FileChunkReply

		call := client.Go("RPCNode.ReceiveFileChunk", chunk, &reply, nil)
		pending = append(pending, call)

		if len(pending) >= pipelineDepth || final {
			for _, c := range pending {
				<-c.Done
				if c.Error != nil {
					return fmt.Errorf("RPC error: %v", c.Error)
				}
			}
			pending = pending[:0]
		}

		offset += int64(n)

		if final {
			break
		}
	}

	return nil
}

// établit une connection à la cible et y envoie le fichier donné
func sendFileToNode(targetAddr, localPath, remoteName string) error {
	// etablir une connection avec un delai maximal pour l'essai de connexion
	conn, err := net.DialTimeout("tcp", targetAddr, 5*time.Second)
	if err != nil {
		return fmt.Errorf("dial failed: %v", err)
	}
	defer conn.Close()

	client := rpc.NewClient(conn) // établit une connexion RPC à la cible
	defer client.Close()

	return sendFile(client, localPath, remoteName)
}

// lit le nom du fichier et retourne le contenu correspondant
func (n *RPCNode) ReadFile(args *ReadFileArgs, reply *ReadFileReply) error {
	data, err := os.ReadFile(args.Name)
	if err != nil {
		return fmt.Errorf("cannot read file: %v", err)
	}
	reply.Data = data
	log.Printf("File '%s' accessed\n", args.Name)
	return nil
}

// lit les données du fichier sur le serveur
func readFileFromNode(targetAddr, remoteName string) ([]byte, error) {
	conn, err := net.DialTimeout("tcp", targetAddr, 5*time.Second)
	if err != nil {
		return nil, fmt.Errorf("connection failed: %v", err)
	}
	defer conn.Close()

	client := rpc.NewClient(conn)
	defer client.Close()

	args := &ReadFileArgs{Name: remoteName}
	var reply ReadFileReply

	if err := client.Call("RPCNode.ReadFile", args, &reply); err != nil {
		return nil, err
	}
	return reply.Data, nil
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

func getFileSize(path string) (int64, error) {
	info, err := os.Stat(path)
	if err != nil {
		return 0, err
	}
	return info.Size(), nil
}

func main() {
	listen := flag.String("listen", "0.0.0.0:9000", "listen address")
	target := flag.String("target", "", "target address")
	advertise := flag.String("advertise", "", "callback address")
	size := flag.Int("size", 1, "message size")
	iters := flag.Int("iters", 10, "iterations")
	warmup := flag.Int("warmup", 2, "warmup iterations")
	rttSize1 := flag.Duration("rtt", 0, "RTT for size=1")
	fileToSend := flag.String("sendfile", "", "local file to send")
	remoteName := flag.String("remotename", "", "name of the specific file name")
	readFile := flag.String("readfile", "", "name of remote file to read")
	flag.Parse()

	node := &RPCNode{
		pongChan:  make(chan time.Time, 100),
		fileCache: make(map[string]*os.File),
	}

	if err := startRPCServer(*listen, node); err != nil {
		fmt.Fprintf(os.Stderr, "Cannot start RPC server: %v\n", err)
		os.Exit(1)
	}
	log.Printf("RPC server listening on %s\n", *listen)

	// Déterminer l'adresse de callback
	myAddr := *advertise
	if myAddr == "" {
		_, port, _ := net.SplitHostPort(*listen)
		hostname, _ := os.Hostname()
		myAddr = net.JoinHostPort(hostname, port)
	}
	// log.Printf("Using callback address: %s\n", myAddr)

	// Mode serveur seul
	if *target == "" {
		log.Println("Server mode: waiting...")
		select {}
	}

	if *target == *listen {
		fmt.Fprintln(os.Stderr, "Error: target must differ from listen")
		os.Exit(1)
	}

	time.Sleep(100 * time.Millisecond)

	// Nouveau : transfert de fichier si demandé
	if *fileToSend != "" {
		if *remoteName == "" {
			*remoteName = filepath.Base(*fileToSend)
		}
		start := time.Now()
		if err := sendFileToNode(*target, *fileToSend, *remoteName); err != nil {
			log.Fatalf("File transfer failed: %v", err)
		}
		elapsed := time.Since(start)
		log.Println("File transfer complete")
		sizeBytes, err := getFileSize(*fileToSend)
		sizeMegabytes := sizeBytes / 1_000_000
		if err != nil {
			log.Fatalf("Cannot get file size: %v", err)
		}
		throughput := float64(sizeBytes) / elapsed.Seconds() // octets/sec
		mbps := throughput * 8 / 1_000_000
		fmt.Printf("Transferred %d bytes (%d Megabytes) in %v → %.2f Mbps\n", sizeBytes, sizeMegabytes, elapsed, mbps)
		// return
	}

	if *readFile != "" {
		if *target == "" {
			log.Fatal("Must specify -target to read a file")
		}

		start := time.Now()
		data, err := readFileFromNode(*target, *readFile)
		elapsed := time.Since(start)

		if err != nil {
			log.Fatalf("Failed to read remote file: %v", err)
		} else {
			log.Println("File transfer complete")
		}
		sizeBytes := len(data)
		sizeMegabytes := sizeBytes / 1_000_000

		throughput := float64(sizeBytes) / elapsed.Seconds()
		mbps := throughput * 8 / 1_000_000
		fmt.Printf("Downloaded %d bytes (%d Megabytes) in %v → %.2f Mbps\n", sizeBytes, sizeMegabytes, elapsed, mbps)

		localName := *readFile
		if *remoteName != "" {
			localName = *remoteName
			if err := os.WriteFile(localName, data, 0644); err != nil {
				log.Fatalf("Failed to save file: %v", err)
			} else {
				log.Printf("Remote file '%s' saved locally as '%s' (%d bytes)", *readFile, localName, len(data))
			}
		} else {
			fmt.Printf("Contents of remote file '%s' (%d bytes):\n%s", *readFile, len(data), string(data))
		}
		// return
	}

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
