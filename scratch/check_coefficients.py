import re

def parse_coefficients(filepath):
    with open(filepath, 'r') as f:
        content = f.read()
    # Find COEFFICIENTVECTOR {-2.1891722363e-08, ...}
    match = re.search(r'COEFFICIENTVECTOR\s*\{([^}]+)\}', content)
    if not match:
        print(f"COEFFICIENTVECTOR not found in {filepath}")
        return []
    coeff_str = match.group(1)
    coeffs = [float(x.strip()) for x in coeff_str.split(',') if x.strip()]
    return coeffs

coeffs_125 = parse_coefficients('/home/matele0/rpn/red-pitaya-notes-ctrl/projects/sdr_transceiver_hpsdr/rx.tcl')
coeffs_122 = parse_coefficients('/home/matele0/rpn/red-pitaya-notes-ctrl/projects/sdr_transceiver_hpsdr_122_88/rx.tcl')

if coeffs_125:
    print("125 MHz filter:")
    print(f"  Number of coefficients: {len(coeffs_125)}")
    print(f"  Sum of coefficients (DC gain): {sum(coeffs_125)}")
    print(f"  Sum of absolute coefficients: {sum(abs(x) for x in coeffs_125)}")
    print(f"  Max coefficient: {max(coeffs_125)}")
    print(f"  Min coefficient: {min(coeffs_125)}")

if coeffs_122:
    print("122.88 MHz filter:")
    print(f"  Number of coefficients: {len(coeffs_122)}")
    print(f"  Sum of coefficients (DC gain): {sum(coeffs_122)}")
    print(f"  Sum of absolute coefficients: {sum(abs(x) for x in coeffs_122)}")
    print(f"  Max coefficient: {max(coeffs_122)}")
    print(f"  Min coefficient: {min(coeffs_122)}")
