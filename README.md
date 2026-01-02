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
Il existe désormais deux nouvelles options qui permettent d'envoyer des fichiers.

Avec `-sendfile`, on peut envoyer le fichier avec le chemin donné. La durée d'envoi du fichier sera automatiquement mesurée.

En plus, avec `-remotename`, on peut spécifier le nom correspondant sur le serveur lorsque le fichier est reçu.

Sur le serveur:
```bash
./pingpong listen 0.0.0.0:9000
```
Sur le client:
```bash
./pingpong -listen 0.0.0.0:9001 -target <premier-node> -sendfile ./file_to_send.txt -remotename remote_name.txt
```
#### Exemple
```bash
./pingpong -listen 0.0.0.0:9001 -target gros-76.nancy.grid5000.fr:9000 -sendfile pingpong.go -remotename sent.go
```
<br>

Exemple de sortie donnée par le programme:
```
2025/11/16 13:12:28 RPC server listening on 0.0.0.0:9001
2025/11/16 13:12:28 Using callback address: gros-84.nancy.grid5000.fr:9001
2025/11/16 13:12:28 File transfer complete
2025/11/16 13:12:28 Transferred 8282 bytes in 8.453526ms → 7.84 Mbps
```
## 12. Recevoir des fichiers
Il est aussi possible de recevoir les contenus des fichiers du serveur.

Avec `-readfile` et le chemin du fichier demandé on peut récupérer un fichier. Par défaut, le contenu sera affiché dans le `stdout`.

Si on veut enregistrer le contenu du fichier dans un fichier locale, c'est possible avec l'option `-remotename`. Ici cette option sert à spécifier le nom du fichier local. Le fichier sera sauvegardé dans le répertoire actuel du client.

#### Exemple
```bash
./pingpong -target gros-76.nancy.grid5000.fr:9000 -readfile file_to_read.txt
```
La sortie du client:
```
2025/11/16 14:33:32 RPC server listening on 0.0.0.0:9000
2025/11/16 14:33:32 Using callback address: gros-84.nancy.grid5000.fr:9000
Contents of remote file 'file_to_read.txt' (25 bytes):
this is the file to read
```
Avec `-remotename`:
```bash
./pingpong -target gros-76.nancy.grid5000.fr:9000 -readfile file_to_read.txt -remotename file_to_save.txt
```
<br>

La sortie du client:
```
2025/11/16 14:33:41 RPC server listening on 0.0.0.0:9000
2025/11/16 14:33:41 Using callback address: gros-84.nancy.grid5000.fr:9000
2025/11/16 14:33:41 Remote file 'file_to_read.txt' saved locally as 'file_to_save.txt' (25 bytes)
```

## 13. Résultats des tests
![Benchmark avec tailles entre 1 Mégaoctet et 10 Gigaoctets avec 3 rondes par taille](benchmark_results_2025-12-19_printed.png)

Pour chaque fichier présent dans le répertoire `big_files`, le script lance trois itérations du test vers la cible spécifiée en paramètre. 
À chaque exécution, il extrait automatiquement le débit moyen (Mbps), la latence et le RTT (exprimés en microsecondes, avec conversion depuis les milisecondes le cas échéant).
Les valeurs issues des trois itérations sont ensuite moyennées afin de lisser les variations de mesure.


Pour chaque mode, le script génère un fichier de sortie dans le répertoire results (`sendfile.dat` et `readfile.dat`). Chaque ligne de ces fichiers contient :
1. la taille du fichier testé (octets),
2. le débit moyen (Mbps),
3. la latence moyenne (µs),
4. le RTT moyen (µs).