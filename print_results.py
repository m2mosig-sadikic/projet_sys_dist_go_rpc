import matplotlib.pyplot as plt
from datetime import datetime
import pandas as pd

# Datenstruktur
files = {
    "Download": "new_results/readfile.dat",
    "Upload": "new_results/sendfile.dat"
}

# Spalten: size throughput latency rtt
cols = ["size", "throughput", "latency", "rtt"]

plt.style.use('ggplot')
fig, axes = plt.subplots(2, 3, figsize=(18, 10))

for row, (mode, filepath) in enumerate(files.items()):
    df = pd.read_csv(filepath, sep=r'\s+', header=None, names=cols)
    df = df.dropna()
    df = df.sort_values("size")
    
    # Throughput (Mbps)
    ax = axes[row, 0]
    ax.plot(df['size'] / 1e6, df['throughput'], 'o-', color='tab:blue', linewidth=2)
    avg = df['throughput'].mean()
    ax.axhline(avg, color='tab:green', linestyle='--', label=f'Avg: {avg:.2f} Mbps')
    ax.set_title(f'{mode} - Throughput', fontsize=14)
    ax.set_xlabel('Taille fichier (MB)', fontsize=12)
    ax.set_ylabel('Mbps', fontsize=12)
    ax.legend()
    ax.grid(True, alpha=0.3)
    
    # Latency (µs -> ms)
    ax = axes[row, 1]
    latency_ms = df['latency'] / 1000
    ax.plot(df['size'] / 1e6, latency_ms, 'o-', color='tab:orange', linewidth=2)
    avg = latency_ms.mean()
    ax.axhline(avg, color='tab:green', linestyle='--', label=f'Avg: {avg:.2f} ms')
    ax.set_title(f'{mode} - Latency', fontsize=14)
    ax.set_xlabel('Taille fichier (MB)', fontsize=12)
    ax.set_ylabel('ms', fontsize=12)
    ax.legend()
    ax.grid(True, alpha=0.3)
    
    # RTT (µs -> ms)
    ax = axes[row, 2]
    rtt_ms = df['rtt'] / 1000
    ax.plot(df['size'] / 1e6, rtt_ms, 'o-', color='tab:red', linewidth=2)
    avg = rtt_ms.mean()
    ax.axhline(avg, color='tab:green', linestyle='--', label=f'Avg: {avg:.2f} ms')
    ax.set_title(f'{mode} - RTT', fontsize=14)
    ax.set_xlabel('Taille fichier (MB)', fontsize=12)
    ax.set_ylabel('ms', fontsize=12)
    ax.legend()
    ax.grid(True, alpha=0.3)

plt.tight_layout()
plt.show()
plt.savefig(f"benchmark_results_{datetime.now().strftime('%Y-%m-%d')}.pdf", dpi=1000)
