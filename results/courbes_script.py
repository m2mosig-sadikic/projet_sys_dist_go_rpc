import matplotlib.pyplot as plt
import pandas as pd
import glob
import os

# Ordnerstruktur
folders = {
    "Download": "download",
    "Upload": "upload",
    "RTT": "rtt",
    "Latency": "latency"
}

# Einheiten für die Metriken
units = {
    "Download": "Mbps",
    "Upload": "Mbps",
    "RTT": "ms",
    "Latency": "ms"
}

# matplotlib Style
plt.style.use('ggplot')
fig, axes = plt.subplots(2, 2, figsize=(16, 10))
axes = axes.flatten()

for idx, (metric, folder) in enumerate(folders.items()):
    ax = axes[idx]
    
    # Lade Rohdaten
    raw_file = os.path.join(folder, f"{metric.lower()}_throughput.log") if metric in ["Download", "Upload"] else os.path.join(folder, f"{metric.lower()}_ms.log")
    df = pd.read_csv(raw_file, header=None, names=["user_host", "timestamp", "value"])
    
    if metric in ["Download", "Upload"]:
        suffix = "_throughput.log"
    else:
        suffix = "_ms.log"

    avg_file = os.path.join(folder, f"avg_{metric.lower()}{suffix}")
    max_file = os.path.join(folder, f"max_{metric.lower()}{suffix}")
    min_file = os.path.join(folder, f"min_{metric.lower()}{suffix}")
    
    with open(avg_file) as f: avg_val = float(f.read().strip())
    with open(max_file) as f: max_val = float(f.read().strip())
    with open(min_file) as f: min_val = float(f.read().strip())
    
    # Plot der Rohwerte
    ax.plot(df['value'], label=f'valeurs de {metric}', color='tab:blue', linewidth=2)
    
    # Plot avg, min, max
    ax.axhline(avg_val, color='tab:green', linestyle='--', linewidth=2, label=f'Avg: {avg_val} {units[metric]}')
    ax.axhline(max_val, color='tab:red', linestyle='--', linewidth=2, label=f'Max: {max_val} {units[metric]}')
    ax.axhline(min_val, color='tab:orange', linestyle='--', linewidth=2, label=f'Min: {min_val} {units[metric]}')
    
    ax.set_title(f'{metric} au fil du temps', fontsize=16)
    ax.set_xlabel('point de mesure', fontsize=12)
    ax.set_ylabel(units[metric], fontsize=12)
    ax.legend(fontsize=10)
    ax.grid(True, alpha=0.3)

plt.tight_layout()
# plt.show()
plt.savefig("courbes.pdf", dpi=1000)
