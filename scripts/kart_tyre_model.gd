extends RefCounted

# FrasnelliKart's own load-sensitive tyre response. This is an original
# implementation using general brush-tyre principles; no rustyAC source code
# is copied into this file.

const MIN_CAPACITY_N: float = 0.001
const LOAD_SENSITIVITY: float = 0.10
const PEAK_SLIP_MIN_RAD: float = 0.065
const PEAK_SLIP_MAX_RAD: float = 0.17
const POST_PEAK_FALLOFF: float = 3.2
const POST_PEAK_FLOOR: float = 0.78


static func lateral_force(
    slip_angle_rad: float,
    cornering_stiffness_n_rad: float,
    normal_load_n: float,
    friction_mu: float,
    longitudinal_force_n: float,
    reference_load_n: float
) -> float:
    if normal_load_n <= 0.0 or friction_mu <= 0.0 or cornering_stiffness_n_rad <= 0.0:
        return 0.0

    var peak_capacity_n: float = friction_mu * normal_load_n
    var longitudinal_ratio: float = clampf(absf(longitudinal_force_n) / peak_capacity_n, 0.0, 1.0)
    var lateral_capacity_n: float = peak_capacity_n * sqrt(maxf(1.0 - longitudinal_ratio * longitudinal_ratio, 0.0))
    if lateral_capacity_n <= MIN_CAPACITY_N:
        return 0.0

    # The peak slip angle changes gently with vertical load instead of using
    # one fixed cornering stiffness at every axle load.
    var load_ratio: float = clampf(normal_load_n / maxf(reference_load_n, 1.0), 0.35, 2.2)
    var linear_peak_slip_rad: float = peak_capacity_n / cornering_stiffness_n_rad
    var peak_slip_rad: float = clampf(
        linear_peak_slip_rad * pow(load_ratio, LOAD_SENSITIVITY),
        PEAK_SLIP_MIN_RAD,
        PEAK_SLIP_MAX_RAD
    )

    var slip_ratio: float = absf(slip_angle_rad) / peak_slip_rad
    var force_fraction: float
    if slip_ratio <= 1.0:
        force_fraction = slip_ratio * (2.0 - slip_ratio)
    else:
        var excess_slip: float = slip_ratio - 1.0
        force_fraction = POST_PEAK_FLOOR + (1.0 - POST_PEAK_FLOOR) / (1.0 + POST_PEAK_FALLOFF * excess_slip)

    var force_magnitude_n: float = minf(force_fraction, 1.0) * lateral_capacity_n
    return signf(slip_angle_rad) * force_magnitude_n
