import pandas as pd
import matplotlib.pyplot as plt

df = pd.read_csv("launcher_results.csv")

plt.figure()
plt.plot(df["run_id"], df["duration_us"], marker="o")
plt.xlabel("Run")
plt.ylabel("Temps de lancement (µs)")
plt.title("Coût du lancement de processus sur G5K (Go exec.Command)")
plt.grid(True)
plt.savefig("launcher_plot.png")
print("Courbe générée : launcher_plot.png")

