# Grid5000 — Guide d'exécution du programme PingPong (Go)

Ce guide décrit étape par étape comment générer une clé SSH, accéder à Grid5000, réserver des nœuds, compiler et exécuter le programme PingPong écrit en Go. Cette version garantit que le Pong est envoyé uniquement après réception complète du message.

---

## 1. Générer une clé SSH

```bash
ssh-keygen -t ed25519 -C "ton_email@example.com"
```

Note : retenez le chemin où sont générées votre clé **privée** et **publique**. Et cette clé publique doit être la même que celle que vous avez fournie sur Grid5000. (Ouvrez l’e-mail que nous avons reçu de Mr.Mounier pour la configuration de Grid5000 : il contient une URL où vous devez définir votre mot de passe ainsi que votre clé SSH publique.)

---

## 2. Connexion au front-end Grid5000

```bash
ssh -i <chemin-vers-votre-cle-privee> <votre-login>@access.grid5000.fr
```

---

## 3. Se connecter à un site (ex : Nancy)

```bash
ssh nancy
```

---

## 4. Réserver 2 nœuds pendant 1 heure (ou autre durée)

```bash
oarsub -l /nodes=2,walltime=01:00:00 -I
```

Après exécution, vous serez automatiquement connecté à l'un des nœuds.

Pour afficher le nom des nœuds réservés :

```bash
cat $OAR_FILE_NODES
```

Pour vous connecter à l'autre nœud :

```bash
ssh <nom-du-node>
```

---

## 5. Créer le fichier `pingpong.go`

Sur l'un des nœuds :

```bash
nano pingpong.go
```

Collez le contenu du fichier disponible dans votre dépôt GitLab.

---

## 6. Installer Go sur le nœud

```bash
module load go/1.18
go version
```

---

## 7. Compiler le programme

```bash
go build -o pingpong pingpong.go
chmod +x pingpong
```

Un fichier exécutable `pingpong` sera généré.

---

## 8. Copier le binaire vers l'autre nœud

```bash
scp pingpong <nom-de-l-autre-node>:/home/<votre-login>/
```

---

## 9. Exécuter PingPong

### Sur le premier nœud :

```bash
./pingpong -listen 0.0.0.0:9000
```

Le serveur écoute les Pings entrants sur le port 9000 et affiche l’adresse à annoncer pour les callbacks.

### Sur le second nœud :

Reconnectez-vous si nécessaire :

```bash
ssh -i <chemin-vers-votre-cle-privee> <votre-login>@access.grid5000.fr
ssh nancy
ssh <nom-de-l-autre-node>
```

Puis lancez le client PingPong :

```bash
./pingpong -listen 0.0.0.0:9001 -target <adresse-premier-node>:9000 -size 1024 -iters 20 -warmup 3
```

* `-listen` : port sur lequel ce nœud écoute les Pongs
* `-target` : adresse du nœud cible (premier nœud)
* `-size` : taille du message Ping en octets
* `-iters` : nombre d’itérations de mesure
* `-warmup` : nombre d’itérations de chauffe (non comptées dans la moyenne)

Vous pouvez modifier la taille du message avec :

```bash
-size <taille-en-octets>
```

---

## 10. Mesure de la latence et débit

### 1️ RTT et Latence (size=1)

```bash
./pingpong -listen 0.0.0.0:9001 -target <premier-node>:9000 -size 1 -iters 50 -warmup 5
```
Par exemple:
RTT moyen (size=1) : 1.204074 ms
Latence A → B (RTT/2) : 602.037 µs

Cela correspond au temps aller-retour minimal d’un petit message RPC sur Grid5000.

### 2️ Débit réel pour size=1024 bytes

Après avoir mesuré le RTT, relancez avec `-size 1024` et l’option `-rtt` :

```bash
./pingpong -listen 0.0.0.0:9001 -target <premier-node>:9000 -size 1024 -iters 20 -warmup 3 -rtt 1.204074ms
```

Exemple de calcul automatique par le programme :

* RTT (size=1) = 1.204074 ms
* Temps total (t2-t1) = ~1.237717 ms
* Temps de transfert = (t2-t1) - RTT = ~0.033643 ms
* Débit = 1024 bytes / 0.033643 ms ≈ 30.42 MB/s ≈ 243.36 Mbps

Les valeurs réelles dépendent du site et des nœuds Grid5000.

## 11. Envoyer des fichiers
Ce programme Go permet de gérer l’envoi et la réception de fichiers en mode client–serveur via des paramètres en ligne de commande :

### Modes de fonctionnement
- Mode serveur (-mode=server)

Lance un serveur écoutant sur le port défini (-port, par défaut : `9002`).
Les fichiers sont stockés dans le répertoire indiqué par -data (créé automatiquement s’il n’existe pas).

Options disponibles du programme pingpong_file

Le programme accepte plusieurs options permettant de définir son comportement en mode client ou serveur. Ces paramètres configurent notamment le rôle du programme, le port réseau utilisé, l’adresse du serveur distant, ainsi que les chemins des fichiers et du répertoire de données.

- `-mode` : définit le rôle, soit server, soit client
- `-port` : précise le port d’écoute du serveur (par défaut : 9002)
- `-server` : adresse et port du serveur à contacter en mode client
- `-data` : répertoire local pour stocker ou lire les fichiers (par défaut : ./data)
- `-file` : nom du fichier à transférer en mode client
- `-size` : taille du fichier à envoyer (option définie mais dépend de l’implémentation réelle)

Principes généraux
1. Le serveur attend des connexions entrantes et gère les fichiers dans le répertoire partagé.
2. Le client contacte le serveur et lui transmet le fichier à envoyer (ou en télécharge un, selon l’implémentation précise des fonctions client() et server()).
3. Les permissions du répertoire sont configurées en 0755 pour assurer l’accessibilité.

## 12. Résultats des tests

La commande `./run_pingpong_file.sh <site> <node1> <node2>` lance les benchmark automatiques avec des différentes tailles. 
- `<site>` : identifiant du site de test
- `<node1>` : nœud jouant le rôle de client
- `<node2>` : nœud jouant le rôle de serveur

Le Démarrage du serveur est fait sur `<node2>` via :
`./pingpong_file -mode server -port 9002 -data ./data`

Le Benchmark teste des tailles entre 1 Octet et 100 Mégaoctets avec multiples rondes par taille. Pour chaque fichier présent dans le répertoire des fichiers préparés, le script lance plusières fois du test vers la cible spécifiée en paramètre. 

À chaque exécution, il extrait automatiquement la latence avec qui les autres valeurs seront calculées automatiquement plus tard. Les valeurs sont ensuite moyennées afin de lisser les variations de mesure.

![Le Débit avec tailles entre 1 Octet et 100 Mégaoctets avec multiples rondes par taille](res/benchmark_throughput.png)
![La latence avec tailles entre 1 Octet et 100 Mégaoctets avec multiples rondes par taille](res/benchmark_latency.png )
![Le RTT avec tailles entre 1 Octet et 100 Mégaoctets avec multiples rondes par taille](res/benchmark_rtt.png)