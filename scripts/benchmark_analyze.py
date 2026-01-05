#!/usr/bin/env python3
"""
Script de visualisation des résultats de benchmark réseau
Métriques: Débit (MB/s), RTT (µs), Latence (ms)
Un fichier par métrique, ratio 16:9
"""

import glob
import os

import matplotlib.pyplot as plt
import matplotlib.ticker as ticker
import pandas as pd
from matplotlib.ticker import FuncFormatter

# Configuration du style
plt.style.use("seaborn-v0_8-whitegrid")
plt.rcParams["figure.facecolor"] = "white"
plt.rcParams["axes.facecolor"] = "white"
plt.rcParams["font.family"] = "DejaVu Sans"
plt.rcParams["font.size"] = 12

# Ratio 16:9
FIGURE_WIDTH = 16
FIGURE_HEIGHT = 9

# Points de mesure pour l'axe X
TICK_POSITIONS = [
    1,
    10,
    100,
    1024,
    10 * 1024,
    50 * 1024,
    100 * 1024,
    275 * 1024,
    500 * 1024,
    1024 * 1024,
    5 * 1024 * 1024,
    10 * 1024 * 1024,
    50 * 1024 * 1024,
    100 * 1024 * 1024,
    200 * 1024 * 1024,
    400 * 1024 * 1024,
    1024 * 1024 * 1024,
    2 * 1024 * 1024 * 1024,
]


def format_bytes(x, pos=None):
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
            print(f"[OK] Charge: {os.path.basename(file)} ({len(df)} lignes)")
        except Exception as e:
            print(f"[ERREUR] {file}: {e}")

    return pd.concat(all_data, ignore_index=True)


def calculate_metrics(data):
    """Calcule les métriques: débit, RTT, latence"""

    # Latence en millisecondes
    data["latency_ms"] = data["time_ns"] / 1e6

    # RTT en microsecondes
    data["rtt_us"] = data["time_ns"] / 1e3

    # Débit en MB/s
    data["throughput_mbps"] = (data["size_bytes"] / data["time_ns"]) * 1e3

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


def get_style_config():
    """Retourne la configuration de style (couleurs et marqueurs)"""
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

    return colors, markers


def create_single_chart(grouped_data, metric, ylabel, title, output_file):
    """Crée un graphique unique pour une métrique donnée"""

    colors, markers = get_style_config()
    clusters = grouped_data["label"].unique()

    # Figure 16:9
    _, ax = plt.subplots(figsize=(FIGURE_WIDTH, FIGURE_HEIGHT))

    mean_col = f"{metric}_mean"
    std_col = f"{metric}_std"

    for i, cluster in enumerate(clusters):
        cluster_data = grouped_data[grouped_data["label"] == cluster].sort_values(
            "size_bytes"
        )

        color = colors[i % len(colors)]
        marker = markers[i % len(markers)]

        # Ligne principale
        ax.plot(
            cluster_data["size_bytes"],
            cluster_data[mean_col],
            marker=marker,
            markersize=10,
            linewidth=2.5,
            label=cluster,
            color=color,
            alpha=0.9,
            markeredgecolor="white",
            markeredgewidth=1.5,
        )

        # Bande d'erreur (écart-type)
        lower = cluster_data[mean_col] - cluster_data[std_col]
        upper = cluster_data[mean_col] + cluster_data[std_col]

        # Éviter les valeurs négatives pour l'échelle log
        lower = lower.clip(lower=1e-10)

        ax.fill_between(
            cluster_data["size_bytes"],
            lower,
            upper,
            alpha=0.2,
            color=color,
            linewidth=0,
        )

    # Configuration des axes
    ax.set_xscale("log")
    ax.set_yscale("log")
    ax.set_xlabel("Taille du message", fontsize=14, fontweight="bold", labelpad=10)
    ax.set_ylabel(ylabel, fontsize=14, fontweight="bold", labelpad=10)
    ax.set_title(title, fontsize=18, fontweight="bold", pad=20)

    # Formateur pour l'axe X
    ax.xaxis.set_major_formatter(FuncFormatter(format_bytes))

    # Formateur pour l'axe X
    ax.set_xticks(TICK_POSITIONS)
    ax.xaxis.set_major_formatter(FuncFormatter(format_bytes))
    ax.xaxis.set_minor_locator(ticker.NullLocator())
    plt.setp(ax.get_xticklabels(), rotation=45, ha="right", fontsize=9)

    # Légende - positionnée à droite, sans cadre problématique
    _ = ax.legend(
        loc="center left",
        bbox_to_anchor=(1.02, 0.5),
        fontsize=11,
        frameon=True,
        fancybox=False,
        edgecolor="#cccccc",
        facecolor="white",
        framealpha=1.0,
        borderpad=1,
        labelspacing=1.2,
    )

    # Grille
    ax.grid(True, alpha=0.4, linestyle="-", linewidth=0.5)
    ax.grid(True, which="minor", alpha=0.2, linestyle="-", linewidth=0.3)

    # Limites
    ax.set_xlim(left=0.5)

    # Ticks plus visibles
    ax.tick_params(axis="both", which="major", labelsize=11, length=6)
    ax.tick_params(axis="both", which="minor", length=3)

    # Ajustement de la mise en page
    plt.tight_layout()

    # Sauvegarder PNG
    plt.savefig(
        output_file,
        dpi=300,
        bbox_inches="tight",
        facecolor="white",
        edgecolor="none",
        pad_inches=0.3,
    )
    print(f"[OK] Sauvegarde: {output_file}")

    # Sauvegarder PDF
    pdf_file = output_file.replace(".png", ".pdf")
    plt.savefig(pdf_file, bbox_inches="tight", facecolor="white", pad_inches=0.3)
    print(f"[OK] Sauvegarde: {pdf_file}")

    plt.close()


def create_all_charts(grouped_data):
    """Crée les 3 graphiques séparés"""

    print("\n" + "=" * 60)
    print("Generation des graphiques (ratio 16:9)")
    print("=" * 60 + "\n")

    # 1. Débit
    create_single_chart(
        grouped_data,
        metric="throughput_mbps",
        ylabel="Debit (MB/s)",
        title="Benchmark Reseau Grid5000 - Debit vs Taille de Message",
        output_file="benchmark_throughput.png",
    )

    # 2. RTT
    create_single_chart(
        grouped_data,
        metric="rtt_us",
        ylabel="RTT (us)",
        title="Benchmark Reseau Grid5000 - RTT vs Taille de Message",
        output_file="benchmark_rtt.png",
    )

    # 3. Latence
    create_single_chart(
        grouped_data,
        metric="latency_ms",
        ylabel="Latence (ms)",
        title="Benchmark Reseau Grid5000 - Latence vs Taille de Message",
        output_file="benchmark_latency.png",
    )


def print_summary_statistics(grouped_data):
    """Affiche un résumé des statistiques"""

    print("\n" + "=" * 60)
    print("RESUME DES STATISTIQUES PAR CLUSTER")
    print("=" * 60)

    for label in sorted(grouped_data["label"].unique()):
        cluster_data = grouped_data[grouped_data["label"] == label]

        print(f"\n>>> {label}")
        print("-" * 50)

        # Débit max
        max_throughput = cluster_data["throughput_mbps_mean"].max()
        max_size = cluster_data.loc[
            cluster_data["throughput_mbps_mean"].idxmax(), "size_bytes"
        ]
        print(
            f"    Debit max:     {max_throughput:,.2f} MB/s @ {format_bytes(max_size)}"
        )

        # Latence min (pour les petits messages)
        small_msg = cluster_data[cluster_data["size_bytes"] <= 1024]
        if not small_msg.empty:
            min_latency = small_msg["latency_ms_mean"].min()
            print(
                f"    Latence min:   {min_latency:.4f} ms ({min_latency*1000:.2f} us)"
            )

        # RTT moyen pour 1 byte
        one_byte = cluster_data[cluster_data["size_bytes"] == 1]
        if not one_byte.empty:
            rtt = one_byte["rtt_us_mean"].values[0]
            print(f"    RTT (1 byte):  {rtt:.2f} us")


def main():
    """Fonction principale"""

    print("=" * 60)
    print("ANALYSE DES BENCHMARKS RESEAU GRID5000")
    print("=" * 60)

    # 1. Charger les données
    print("\n[1/5] Chargement des donnees...")
    data = load_all_data("res")
    print(f"\n      Total: {len(data)} mesures chargees")

    # 2. Calculer les métriques
    print("\n[2/5] Calcul des metriques...")
    data = calculate_metrics(data)
    print("      - Debit (MB/s)")
    print("      - RTT (us)")
    print("      - Latence (ms)")

    # 3. Agréger par cluster et taille
    print("\n[3/5] Agregation des donnees...")
    grouped = aggregate_by_cluster_and_size(data)
    print(f"      {len(grouped)} points de donnees agregees")

    # 4. Afficher les statistiques
    print("\n[4/5] Statistiques...")
    print_summary_statistics(grouped)

    # 5. Créer les graphiques
    print("\n[5/5] Generation des graphiques...")
    create_all_charts(grouped)

    # 6. Sauvegarder les données agrégées
    grouped.to_csv("benchmark_aggregated.csv", index=False)
    print(f"\n[OK] Donnees agregees: benchmark_aggregated.csv")

    print("\n" + "=" * 60)
    print("ANALYSE TERMINEE AVEC SUCCES!")
    print("=" * 60)
    print("\nFichiers generes:")
    print("  - benchmark_throughput.png / .pdf")
    print("  - benchmark_rtt.png / .pdf")
    print("  - benchmark_latency.png / .pdf")
    print("  - benchmark_aggregated.csv")
    print()


if __name__ == "__main__":
    main()
