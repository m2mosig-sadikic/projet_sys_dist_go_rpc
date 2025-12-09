import pandas as pd
import matplotlib.pyplot as plt
import sys

# Permettre de passer le nom du fichier CSV et du nœud en argument
if len(sys.argv) != 3:
    print("Usage: python plot_launcher.py <csv_file> <node_name>")
    exit(1)

csv_file = sys.argv[1]
node = sys.argv[2]

df = pd.read_csv(csv_file)

plt.figure(figsize=(8,5))
plt.plot(df["run_id"], df["duration_us"], marker='o')
plt.xlabel("Run ID")
plt.ylabel("Durée (µs)")
plt.title(f"Coût du lancement de processus — G5K ({node})")
plt.grid(True)

output = f"launcher_plot_{node}.png"
plt.savefig(f"plots/{output}")

print(f"Courbe enregistrée : plots/{output}")

