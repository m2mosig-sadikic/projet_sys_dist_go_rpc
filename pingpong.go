package main

import (
	"flag"
	"fmt"
	"net"
	"net/rpc"
	"os"
	"time"
)

type Service struct{ DataDir string }
type PingReq struct{ Filename string; Data []byte }
type PongResp struct{ OK bool }

func (s *Service) Ping(req PingReq, resp *PongResp) error {
	os.WriteFile(s.DataDir+"/recv_"+req.Filename, req.Data, 0644)
	resp.OK = true
	return nil
}

func server(port int, dataDir string) {
	rpc.Register(&Service{DataDir: dataDir})
	ln, err := net.Listen("tcp", fmt.Sprintf(":%d", port))
	if err != nil {
		fmt.Println("Erreur listen:", err)
		return
	}
	fmt.Printf("Serveur écoute sur :%d\n", port)
	for {
		conn, _ := ln.Accept()
		go rpc.ServeConn(conn)
	}
}

func client(serverAddr, dataDir, filename string) {
	data, err := os.ReadFile(dataDir + "/" + filename)
	if err != nil {
		fmt.Println("Erreur lecture:", err)
		return
	}
	
	c, err := rpc.Dial("tcp", serverAddr)
	if err != nil {
		fmt.Println("Erreur connexion:", err)
		return
	}
	defer c.Close()
	
	t1 := time.Now()
	var resp PongResp
	err = c.Call("Service.Ping", PingReq{Filename: filename, Data: data}, &resp)
	t2 := time.Now()
	
	if err != nil {
		fmt.Println("Erreur RPC:", err)
		return
	}
	
	fmt.Println(t2.Sub(t1).Nanoseconds())
}

func main() {
	mode := flag.String("mode", "", "server ou client")
	port := flag.Int("port", 9002, "Port")
	srv := flag.String("server", "", "Adresse serveur")
	data := flag.String("data", "./data", "Répertoire données")
	file := flag.String("file", "", "Fichier")
	flag.Int64("size", 0, "Taille")
	flag.Parse()
	
	os.MkdirAll(*data, 0755)
	
	if *mode == "server" {
		server(*port, *data)
	} else if *mode == "client" {
		client(*srv, *data, *file)
	}
}
