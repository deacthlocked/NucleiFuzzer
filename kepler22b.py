import csv
import json
from dataclasses import dataclass
from pathlib import Path
import matplotlib.pyplot as plt

@dataclass
class CapaAtmosferica:
    nombre: str
    z_base_m: float       # Altitud base de la capa (m)
    z_top_m: float        # Altitud superior de la capa (m)
    gradiente_k_m: float  # dT/dz en K/m

@dataclass
class ParametrosPlaneta:
    nombre: str
    p0_pa: float
    t0_k: float
    masa_molar_kg_mol: float
    g_m_s2: float
    capas: list[CapaAtmosferica]


PLANETAS: dict[str, ParametrosPlaneta] = {
    "marte": ParametrosPlaneta(
        nombre="Marte",
        p0_pa=610.0,
        t0_k=210.0,
        masa_molar_kg_mol=0.04334,
        g_m_s2=3.72076,
        capas=[
            CapaAtmosferica("Troposfera baja", 0.0, 30000.0, -0.0022),
            CapaAtmosferica("Media atmósfera", 30000.0, 60000.0, -0.0010),
            CapaAtmosferica("Alta atmósfera", 60000.0, 90000.0, 0.0005),
        ],
    ),
    "venus": ParametrosPlaneta(
        nombre="Venus",
        p0_pa=9200000.0,
        t0_k=737.0,
        masa_molar_kg_mol=0.04345,
        g_m_s2=8.87,
        capas=[
            CapaAtmosferica("Troposfera inferior", 0.0, 35000.0, -0.0078),
            CapaAtmosferica("Nubes/Troposfera", 35000.0, 65000.0, -0.0065),
            CapaAtmosferica("Mesosfera", 65000.0, 95000.0, -0.0025),
        ],
    ),
}


def simular_atmosfera_planeta(
    planeta: ParametrosPlaneta,
    dz_m: float = 250.0,
) -> list[dict[str, float | str]]:
    """
    Integra el perfil vertical de temperatura, presión y densidad
    usando dp/dz = -rho * g y rho = p / (R_s * T).
    """
    r_universal = 8.314462618
    r_especifica = r_universal / planeta.masa_molar_kg_mol

    p = planeta.p0_pa
    t = planeta.t0_k
    rho = p / (r_especifica * t)

    filas: list[dict[str, float | str]] = [
        {
            "planeta": planeta.nombre,
            "capa": planeta.capas[0].nombre if planeta.capas else "Superficie",
            "z_m": 0.0,
            "z_km": 0.0,
            "t_k": t,
            "p_pa": p,
            "rho_kg_m3": rho,
        }
    ]

    z_actual = 0.0
    for capa in planeta.capas:
        if z_actual < capa.z_base_m:
            z_actual = capa.z_base_m

        while z_actual < capa.z_top_m - 1e-9:
            paso = min(dz_m, capa.z_top_m - z_actual)
            t_siguiente = max(1.0, t + capa.gradiente_k_m * paso)
            t_medio = 0.5 * (t + t_siguiente)

            rho_actual = p / (r_especifica * t_medio)
            dp = -rho_actual * planeta.g_m_s2 * paso
            p_siguiente = max(0.0, p + dp)

            z_siguiente = z_actual + paso
            rho_siguiente = p_siguiente / (r_especifica * t_siguiente) if p_siguiente > 0 else 0.0

            filas.append(
                {
                    "planeta": planeta.nombre,
                    "capa": capa.nombre,
                    "z_m": z_siguiente,
                    "z_km": z_siguiente / 1000.0,
                    "t_k": t_siguiente,
                    "p_pa": p_siguiente,
                    "rho_kg_m3": rho_siguiente,
                }
            )

            z_actual = z_siguiente
            t = t_siguiente
            p = p_siguiente

    return filas


def exportar_csv(perfil: list[dict[str, float | str]], ruta_csv: Path) -> None:
    if not perfil:
        return
    ruta_csv.parent.mkdir(parents=True, exist_ok=True)
    with ruta_csv.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=list(perfil[0].keys()))
        writer.writeheader()
        writer.writerows(perfil)


def exportar_json(perfil: list[dict[str, float | str]], ruta_json: Path) -> None:
    ruta_json.parent.mkdir(parents=True, exist_ok=True)
    with ruta_json.open("w", encoding="utf-8") as f:
        json.dump(perfil, f, indent=2, ensure_ascii=False)


def graficar_perfiles(perfil: list[dict[str, float | str]], planeta_nombre: str, ruta_png: Path) -> None:
    alturas_km = [float(r["z_km"]) for r in perfil]
    temps_k = [float(r["t_k"]) for r in perfil]
    presiones_pa = [float(r["p_pa"]) for r in perfil]
    densidades = [float(r["rho_kg_m3"]) for r in perfil]

    fig, ejes = plt.subplots(1, 3, figsize=(15, 5), sharey=True)
    fig.suptitle(f"Perfil Atmosférico Vertical — {planeta_nombre}", fontsize=13)

    ejes[0].plot(temps_k, alturas_km)
    ejes[0].set_xlabel("Temperatura (K)")
    ejes[0].set_ylabel("Altitud (km)")
    ejes[0].grid(True, linestyle="--", alpha=0.5)

    ejes[1].plot(presiones_pa, alturas_km)
    ejes[1].set_xscale("log")
    ejes[1].set_xlabel("Presión (Pa, escala log)")
    ejes[1].grid(True, linestyle="--", alpha=0.5)

    ejes[2].plot(densidades, alturas_km)
    ejes[2].set_xscale("log")
    ejes[2].set_xlabel("Densidad (kg/m³, escala log)")
    ejes[2].grid(True, linestyle="--", alpha=0.5)

    plt.tight_layout()
    ruta_png.parent.mkdir(parents=True, exist_ok=True)
    plt.savefig(ruta_png, dpi=150)
    plt.close(fig)


if __name__ == "__main__":
    clave_planeta = "marte"  # Cambia a "venus" para simular Venus
    planeta_sel = PLANETAS[clave_planeta]
    perfil_datos = simular_atmosfera_planeta(planeta_sel, dz_m=250.0)

    salida_dir = Path("salida_atmosfera")
    exportar_csv(perfil_datos, salida_dir / f"{clave_planeta}_perfil.csv")
    exportar_json(perfil_datos, salida_dir / f"{clave_planeta}_perfil.json")
    graficar_perfiles(perfil_datos, planeta_sel.nombre, salida_dir / f"{clave_planeta}_perfil.png")

    print(f"Simulación completada para {planeta_sel.nombre}: {len(perfil_datos)} puntos generados.")
