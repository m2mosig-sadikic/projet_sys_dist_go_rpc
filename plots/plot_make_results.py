import pandas as pd
import matplotlib.pyplot as plt
import os

# ============================================
# CONFIGURATION
# ============================================

RESULTS_DIR = "../results"
OUTPUT_DIR = "."

# Graph style
plt.style.use("seaborn-v0_8")

# ============================================
# 1) Charger toutes les données
# ============================================

def load_all_results():
    all_data = []

    for site in ["nancy", "rennes", "lyon"]:
        csv_path = os.path.join(RESULTS_DIR, site, f"results_{site}.csv")
        if os.path.exists(csv_path):
            df = pd.read_csv(csv_path)
            df["site"] = site
            all_data.append(df)
        else:
            print(f"WARNING: File not found: {csv_path}")

    return pd.concat(all_data, ignore_index=True)

df = load_all_results()

print("Dataset chargé :")
print(df.head())


# ============================================
# 2) Graphique : temps moyen par workers + taille (par site)
# ============================================

def plot_site_curves(site):
    site_df = df[df["site"] == site]

    plt.figure(figsize=(8,5))
    for size in ["small", "medium", "large"]:
        subset = site_df[site_df["size"] == size]
        grouped = subset.groupby("workers")["time_ms"].mean()

        plt.plot(grouped.index, grouped.values, marker="o", label=size.capitalize())

    plt.title(f"Temps moyen Make Distribué — {site.capitalize()}")
    plt.xlabel("Nombre de workers")
    plt.ylabel("Temps (ms)")
    plt.grid(True)
    plt.legend()
    plt.savefig(f"{OUTPUT_DIR}/plot_{site}.png")
    plt.close()


for site in ["nancy", "rennes", "lyon"]:
    plot_site_curves(site)
    print(f"→ Graphe site généré : plot_{site}.png")


# ============================================
# 3) Graphique comparatif inter-sites (small / medium / large)
# ============================================

def plot_compare_size(size):
    plt.figure(figsize=(8,5))

    for site in ["nancy", "rennes", "lyon"]:
        subset = df[(df["site"] == site) & (df["size"] == size)]
        grouped = subset.groupby("workers")["time_ms"].mean()

        plt.plot(grouped.index, grouped.values, marker="o", label=site.capitalize())

    plt.title(f"Comparaison inter-sites — {size.capitalize()}")
    plt.xlabel("Nombre de workers")
    plt.ylabel("Temps (ms)")
    plt.grid(True)
    plt.legend()
    plt.savefig(f"{OUTPUT_DIR}/compare_{size}.png")
    plt.close()

for size in ["small", "medium", "large"]:
    plot_compare_size(size)
    print(f"→ Comparaison générée : compare_{size}.png")


# ============================================
# 4) Boxplot global
# ============================================

plt.figure(figsize=(8,6))
df.boxplot(by=["site", "size"], column="time_ms", rot=45)
plt.title("Distribution des temps — tous sites / tailles")
plt.suptitle("")
plt.ylabel("Temps (ms)")
plt.savefig(f"{OUTPUT_DIR}/boxplot_all.png")
plt.close()

print("→ Boxplot global généré : boxplot_all.png")


# ============================================
# 5) Heatmap time(workers × site)
# ============================================

import seaborn as sns
import numpy as np

heatmap_data = df.groupby(["site", "workers"])["time_ms"].mean().unstack()

plt.figure(figsize=(7,5))
sns.heatmap(heatmap_data, annot=True, fmt=".0f", cmap="viridis")
plt.title("Heatmap : temps moyen (ms)")
plt.savefig(f"{OUTPUT_DIR}/heatmap_workers_sites.png")
plt.close()

print("→ Heatmap générée : heatmap_workers_sites.png")


print("\n Tous les graphes ont été générés dans plots/")
