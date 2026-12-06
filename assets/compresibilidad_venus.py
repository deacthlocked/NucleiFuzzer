import math
from dataclasses import dataclass

@dataclass
class PropiedadesCriticasGas:
    nombre: str
    t_critica_k: float      # Temperatura crítica (K)
    p_critica_pa: float     # Presión crítica (Pa)
    factor_acentrico: float # Factor acéntrico (omega)
    masa_molar_kg_mol: float # Masa molar (kg/mol)

# Parámetros del Dióxido de Carbono (CO2)
CO2_PROPERTIES = PropiedadesCriticasGas(
    nombre="CO2",
    t_critica_k=304.128,
    p_critica_pa=7377300.0,
    factor_acentrico=0.22394,
    masa_molar_kg_mol=0.04401,
)

def resolver_z_peng_robinson(p_pa: float, t_k: float, gas: PropiedadesCriticasGas) -> float:
    """
    Resuelve la raíz gaseosa mayor de la ecuación cúbica de Peng-Robinson:
      Z³ - (1 - B)Z² + (A - 2B - 3B²)Z - (AB - B² - B³) = 0
    """
    if p_pa <= 1.0 or t_k <= 1.0:
        return 1.0

    r_universal = 8.314462618

    # Temperaturas y presiones reducidas
    t_r = t_k / gas.t_critica_k
    p_r = p_pa / gas.p_critica_pa

    # Parámetro kappa de Peng-Robinson
    w = gas.factor_acentrico
    if w <= 0.49:
        kappa = 0.37464 + 1.54226 * w - 0.26992 * (w**2)
    else:
        kappa = 0.379642 + 1.48503 * w - 0.164423 * (w**2) + 0.016666 * (w**3)

    alpha = (1.0 + kappa * (1.0 - math.sqrt(t_r))) ** 2

    # Parámetros A y B adimensionales
    a_eq = 0.45724 * (r_universal * gas.t_critica_k) ** 2 / gas.p_critica_pa
    b_eq = 0.07780 * (r_universal * gas.t_critica_k) / gas.p_critica_pa

    a_term = a_eq * alpha
    b_term = b_eq

    a_dim = (a_term * p_pa) / ((r_universal * t_k) ** 2)
    b_dim = (b_term * p_pa) / (r_universal * t_k)

    # Coeficientes del polinomio cúbico: Z³ + c2*Z² + c1*Z + c0 = 0
    c2 = -(1.0 - b_dim)
    c1 = a_dim - 2.0 * b_dim - 3.0 * (b_dim**2)
    c0 = -(a_dim * b_dim - (b_dim**2) - (b_dim**3))

    # Método de Cardano para resolver la cúbica Z³ + a Z² + b Z + c = 0
    a_coef, b_coef, c_coef = c2, c1, c0

    q = (3.0 * b_coef - (a_coef**2)) / 9.0
    r = (9.0 * a_coef * b_coef - 27.0 * c_coef - 2.0 * (a_coef**3)) / 54.0
    discriminante = (q**3) + (r**2)

    raices: list[float] = []

    if discriminante > 0:
        # Una raíz real
        s_val = r + math.sqrt(discriminante)
        t_val = r - math.sqrt(discriminante)

        u = math.pow(s_val, 1.0 / 3.0) if s_val >= 0 else -math.pow(abs(s_val), 1.0 / 3.0)
        v = math.pow(t_val, 1.0 / 3.0) if t_val >= 0 else -math.pow(abs(t_val), 1.0 / 3.0)

        z1 = u + v - (a_coef / 3.0)
        raices.append(z1)
    else:
        # Tres raíces reales (caso trigonométrico)
        theta = math.acos(max(-1.0, min(1.0, r / math.sqrt(-(q**3)))))
        z1 = 2.0 * math.sqrt(-q) * math.cos(theta / 3.0) - (a_coef / 3.0)
        z2 = 2.0 * math.sqrt(-q) * math.cos((theta + 2.0 * math.pi) / 3.0) - (a_coef / 3.0)
        z3 = 2.0 * math.sqrt(-q) * math.cos((theta + 4.0 * math.pi) / 3.0) - (a_coef / 3.0)
        raices.extend([z1, z2, z3])

    # En fase gaseosa/supercrítica se toma la mayor raíz físicamente válida
    raices_validas = [z for z in raices if z > b_dim]
    return max(raices_validas) if raices_validas else 1.0


def calcular_densidad_gas_real(
    p_pa: float,
    t_k: float,
    gas: PropiedadesCriticasGas = CO2_PROPERTIES,
) -> tuple[float, float]:
    """
    Retorna la densidad ajustada (kg/m³) y el factor de compresibilidad Z.
    """
    r_universal = 8.314462618
    r_especifica = r_universal / gas.masa_molar_kg_mol

    z = resolver_z_peng_robinson(p_pa, t_k, gas)
    rho_real = p_pa / (z * r_especifica * t_k)
    return rho_real, z


if __name__ == "__main__":
    # Prueba en condiciones de la superficie de Venus
    p_surf_venus = 9.2e6  # 92 bar = 9.2 MPa
    t_surf_venus = 737.0  # K (~464 °C)

    r_esp_co2 = 8.314462618 / CO2_PROPERTIES.masa_molar_kg_mol
    rho_ideal = p_surf_venus / (r_esp_co2 * t_surf_venus)
    rho_real, z_val = calcular_densidad_gas_real(p_surf_venus, t_surf_venus, CO2_PROPERTIES)

    diff_pct = ((rho_real - rho_ideal) / rho_ideal) * 100.0

    print("=== Comparativa de Densidad en la Superficie de Venus ===")
    print(f"  • Presión: {p_surf_venus / 1e5:.1f} bar ({p_surf_venus:.2e} Pa)")
    print(f"  • Temperatura: {t_surf_venus:.1f} K")
    print(f"  • Factor de compresibilidad Z(P, T): {z_val:.4f}")
    print(f"  • Densidad (Gas Ideal): {rho_ideal:.2f} kg/m³")
    print(f"  • Densidad (Peng-Robinson): {rho_real:.2f} kg/m³")
    print(f"  • Corrección por compresión real: {diff_pct:+.2f}%")
