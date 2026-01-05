#!/usr/bin/env python3
"""
Script de visualisation des résultats de benchmark réseau
Métriques: Débit (MB/s), RTT (ms), Latence (ms)
"""

import glob
import os

import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from matplotlib.ticker import FuncFormatter

# Configuration du style
plt.style.use("seaborn-v0_8-whitegrid")
plt.rcParams["figure.facecolor"] = "white"
plt.rcParams["axes.facecolor"] = "white"
plt.rcParams["font.family"] = "sans-serif"
plt.rcParams["font.size"] = 11


def format_bytes(x, pos):
    """Formateur pour afficher les tailles en format lisible"""
    if x >= 1e9:
        return f"{x/1e9:.0f} GB"
    elif x >= 1e6:
        return f"{x/1e6:.0f} MB"
    elif x >= 1e3:
        return f"{x/1e3:.0f} KB"
    else:
        return f"{x:.0f} B"


def load_all_data(res_dir="res"):
    """Charge tous les fichiers CSV du répertoire res/"""
    csv_files = glob.glob(os.path.join(res_dir, "*.csv"))

    if not csv_files:
        raise FileNotFoundError(f"Aucun fichier CSV trouvé dans {res_dir}/")

    all_data = []
    for file in csv_files:
        try:
            df = pd.read_csv(file)
            all_data.append(df)
            print(f"✓ Chargé: {os.path.basename(file)} ({len(df)} lignes)")
        except Exception as e:
            print(f"✗ Erreur avec {file}: {e}")

    return pd.concat(all_data, ignore_index=True)


def calculate_metrics(data):
    """Calcule les métriques: débit, RTT, latence"""

    # Latence en millisecondes (temps total de transfert)
    data["latency_ms"] = data["time_ns"] / 1e6

    # RTT en microsecondes (pour les petits messages)
    data["rtt_us"] = data["time_ns"] / 1e3

    # Débit en MB/s (Megabytes par seconde)
    # débit = taille / temps = bytes / ns * 1e9 / 1e6 = bytes / ns * 1e3
    data["throughput_mbps"] = (data["size_bytes"] / data["time_ns"]) * 1e3

    # Débit en Gbps (Gigabits par seconde)
    data["throughput_gbps"] = data["size_bytes"] * 8 / data["time_ns"]

    return data


def aggregate_by_cluster_and_size(data):
    """Agrège les données par cluster et taille (moyenne + std)"""

    grouped = (
        data.groupby(["site", "cluster", "size_bytes"])
        .agg(
            {
                "latency_ms": ["mean", "std"],
                "rtt_us": ["mean", "std"],
                "throughput_mbps": ["mean", "std"],
                "throughput_gbps": ["mean", "std"],
                "time_ns": ["mean", "std", "count"],
            }
        )
        .reset_index()
    )

    # Aplatir les colonnes multi-index
    grouped.columns = [
        "_".join(col).strip("_") if isinstance(col, tuple) else col
        for col in grouped.columns
    ]

    # Créer un label combiné site_cluster
    grouped["label"] = grouped["site"] + " - " + grouped["cluster"]

    return grouped


def create_beautiful_charts(grouped_data, output_file="benchmark_results.png"):
    """Crée les graphiques de visualisation"""

    # Palette de couleurs distinctives
    colors = [
        "#E74C3C",  # Rouge
        "#3498DB",  # Bleu
        "#2ECC71",  # Vert
        "#9B59B6",  # Violet
        "#F39C12",  # Orange
        "#1ABC9C",  # Turquoise
        "#E91E63",  # Rose
        "#00BCD4",  # Cyan
    ]

    markers = ["o", "s", "^", "D", "v", "p", "h", "*"]

    clusters = grouped_data["label"].unique()

    # Créer la figure avec 3 sous-graphiques
    fig, axes = plt.subplots(1, 3, figsize=(20, 7))
    fig.suptitle(
        "Benchmark Réseau - Comparaison des Clusters Grid5000",
        fontsize=16,
        fontweight="bold",
        y=1.02,
    )

    # ═══════════════════════════════════════════════════════════════
    # Graphique 1: DÉBIT (Throughput) en MB/s
    # ═══════════════════════════════════════════════════════════════
    ax1 = axes[0]

    for i, cluster in enumerate(clusters):
        cluster_data = grouped_data[grouped_data["label"] == cluster].sort_values(
            "size_bytes"
        )

        ax1.plot(
            cluster_data["size_bytes"],
            cluster_data["throughput_mbps_mean"],
            marker=markers[i % len(markers)],
            markersize=8,
            linewidth=2.5,
            label=cluster,
            color=colors[i % len(colors)],
            alpha=0.9,
        )

        # Bande d'erreur (écart-type)
        ax1.fill_between(
            cluster_data["size_bytes"],
            cluster_data["throughput_mbps_mean"] - cluster_data["throughput_mbps_std"],
            cluster_data["throughput_mbps_mean"] + cluster_data["throughput_mbps_std"],
            alpha=0.15,
            color=colors[i % len(colors)],
        )

    ax1.set_xscale("log")
    ax1.set_yscale("log")
    ax1.set_xlabel("Taille du message", fontsize=12, fontweight="bold")
    ax1.set_ylabel("Débit (MB/s)", fontsize=12, fontweight="bold")
    ax1.set_title("📊 Débit vs Taille", fontsize=14, fontweight="bold", pad=10)
    ax1.xaxis.set_major_formatter(FuncFormatter(format_bytes))
    ax1.legend(loc="upper left", fontsize=9, framealpha=0.9)
    ax1.grid(True, alpha=0.3, linestyle="--")
    ax1.set_xlim(left=0.5)

    # ═══════════════════════════════════════════════════════════════
    # Graphique 2: RTT (Round-Trip Time) en µs
    # ═══════════════════════════════════════════════════════════════
    ax2 = axes[1]

    for i, cluster in enumerate(clusters):
        cluster_data = grouped_data[grouped_data["label"] == cluster].sort_values(
            "size_bytes"
        )

        ax2.plot(
            cluster_data["size_bytes"],
            cluster_data["rtt_us_mean"],
            marker=markers[i % len(markers)],
            markersize=8,
            linewidth=2.5,
            label=cluster,
            color=colors[i % len(colors)],
            alpha=0.9,
        )

        ax2.fill_between(
            cluster_data["size_bytes"],
            cluster_data["rtt_us_mean"] - cluster_data["rtt_us_std"],
            cluster_data["rtt_us_mean"] + cluster_data["rtt_us_std"],
            alpha=0.15,
            color=colors[i % len(colors)],
        )

    ax2.set_xscale("log")
    ax2.set_yscale("log")
    ax2.set_xlabel("Taille du message", fontsize=12, fontweight="bold")
    ax2.set_ylabel("RTT (µs)", fontsize=12, fontweight="bold")
    ax2.set_title("⏱️ RTT vs Taille", fontsize=14, fontweight="bold", pad=10)
    ax2.xaxis.set_major_formatter(FuncFormatter(format_bytes))
    ax2.legend(loc="upper left", fontsize=9, framealpha=0.9)
    ax2.grid(True, alpha=0.3, linestyle="--")
    ax2.set_xlim(left=0.5)

    # ═══════════════════════════════════════════════════════════════
    # Graphique 3: LATENCE en ms
    # ═══════════════════════════════════════════════════════════════
    ax3 = axes[2]

    for i, cluster in enumerate(clusters):
        cluster_data = grouped_data[grouped_data["label"] == cluster].sort_values(
            "size_bytes"
        )

        ax3.plot(
            cluster_data["size_bytes"],
            cluster_data["latency_ms_mean"],
            marker=markers[i % len(markers)],
            markersize=8,
            linewidth=2.5,
            label=cluster,
            color=colors[i % len(colors)],
            alpha=0.9,
        )

        ax3.fill_between(
            cluster_data["size_bytes"],
            cluster_data["latency_ms_mean"] - cluster_data["latency_ms_std"],
            cluster_data["latency_ms_mean"] + cluster_data["latency_ms_std"],
            alpha=0.15,
            color=colors[i % len(colors)],
        )

    ax3.set_xscale("log")
    ax3.set_yscale("log")
    ax3.set_xlabel("Taille du message", fontsize=12, fontweight="bold")
    ax3.set_ylabel("Latence (ms)", fontsize=12, fontweight="bold")
    ax3.set_title("🕐 Latence vs Taille", fontsize=14, fontweight="bold", pad=10)
    ax3.xaxis.set_major_formatter(FuncFormatter(format_bytes))
    ax3.legend(loc="upper left", fontsize=9, framealpha=0.9)
    ax3.grid(True, alpha=0.3, linestyle="--")
    ax3.set_xlim(left=0.5)

    # Ajustements finaux
    plt.tight_layout()

    # Sauvegarder
    plt.savefig(
        output_file, dpi=300, bbox_inches="tight", facecolor="white", edgecolor="none"
    )
    print(f"\n✅ Graphique sauvegardé: {output_file}")

    # Sauvegarder aussi en PDF pour qualité vectorielle
    pdf_file = output_file.replace(".png", ".pdf")
    plt.savefig(pdf_file, bbox_inches="tight", facecolor="white")
    print(f"✅ Graphique PDF sauvegardé: {pdf_file}")

    plt.show()


def print_summary_statistics(grouped_data):
    """Affiche un résumé des statistiques"""

    print("\n" + "=" * 70)
    print("📈 RÉSUMÉ DES STATISTIQUES PAR CLUSTER")
    print("=" * 70)

    for label in grouped_data["label"].unique():
        cluster_data = grouped_data[grouped_data["label"] == label]

        print(f"\n🔹 {label}")
        print("-" * 50)

        # Débit max
        max_throughput = cluster_data["throughput_mbps_mean"].max()
        max_size = cluster_data.loc[
            cluster_data["throughput_mbps_mean"].idxmax(), "size_bytes"
        ]
        print(
            f"   Débit max:     {max_throughput:,.2f} MB/s @ {format_bytes(max_size, None)}"
        )

        # Latence min (pour les petits messages)
        small_msg = cluster_data[cluster_data["size_bytes"] <= 1024]
        if not small_msg.empty:
            min_latency = small_msg["latency_ms_mean"].min()
            print(f"   Latence min:   {min_latency:.4f} ms ({min_latency*1000:.2f} µs)")

        # RTT moyen pour 1 byte
        one_byte = cluster_data[cluster_data["size_bytes"] == 1]
        if not one_byte.empty:
            rtt = one_byte["rtt_us_mean"].values[0]
            print(f"   RTT (1 byte):  {rtt:.2f} µs")


def main():
    """Fonction principale"""

    print("=" * 70)
    print("🚀 ANALYSE DES BENCHMARKS RÉSEAU GRID5000")
    print("=" * 70)

    # 1. Charger les données
    print("\n📂 Chargement des données...")
    data = load_all_data("res")
    print(f"\n📊 Total: {len(data)} mesures chargées")

    # 2. Calculer les métriques
    print("\n🔢 Calcul des métriques...")
    data = calculate_metrics(data)

    # 3. Agréger par cluster et taille
    print("📈 Agrégation des données...")
    grouped = aggregate_by_cluster_and_size(data)

    # 4. Afficher les statistiques
    print_summary_statistics(grouped)

    # 5. Créer les graphiques
    print("\n🎨 Génération des graphiques...")
    create_beautiful_charts(grouped, "benchmark_results.png")

    # 6. Sauvegarder les données agrégées en CSV
    grouped.to_csv("benchmark_aggregated.csv", index=False)
    print(f"✅ Données agrégées sauvegardées: benchmark_aggregated.csv")

    print("\n" + "=" * 70)
    print("✨ ANALYSE TERMINÉE AVEC SUCCÈS!")
    print("=" * 70)


if __name__ == "__main__":
    main()
