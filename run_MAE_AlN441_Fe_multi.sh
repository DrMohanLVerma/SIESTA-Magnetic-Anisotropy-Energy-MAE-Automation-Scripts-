#!/usr/bin/env bash
set -euo pipefail

# ================= USER SETTINGS =================
WORKDIR="/home/siesta-india/AlN441_Fe_project/spin_polarized/optim_AlN_Fe_NN/MAE"
TEMPLATE="$WORKDIR/AlN_Fe_NN.fdf"
MPI_CMD="mpirun --oversubscribe -np 14 siesta"

MAGN=2.5
SPIN_MODE="AFM"   # FM or AFM

# =================================================

RUNID=$(date +%Y%m%d_%H%M%S)
RUNDIR="$WORKDIR/run_$RUNID"
mkdir -p "$RUNDIR"

echo "Run directory: $RUNDIR"

# =================================================
# 🔵 FUNCTION: Check convergence
# =================================================
check_convergence () {
    grep -q "SCF cycle converged" "$1" && echo "OK" || echo "FAIL"
}

# =================================================
# 🔵 FUNCTION: Extract total energy
# =================================================
get_energy () {
    grep "Total =" "$1" | tail -1 | awk '{print $NF}'
}

# =================================================
# 🔵 STEP 1: PRE-CONVERGENCE (NO SOC)
# =================================================
echo "===== STEP 1: COLLINEAR SCF ====="

COL="$RUNDIR/collinear.fdf"
cp "$TEMPLATE" "$COL"

cat >> "$COL" <<EOF

Spin              polarized
NonCollinearSpin  false

DM.MixingWeight   0.05
DM.NumberPulay    8
DM.Tolerance      1.d-4

MaxSCFIterations  200
ElectronicTemperature 300 K

SaveDM            true
EOF

$MPI_CMD "$COL" > "$RUNDIR/col.out" 2>&1

if [[ $(check_convergence "$RUNDIR/col.out") != "OK" ]]; then
    echo "❌ Collinear SCF failed"
    exit 1
fi

echo "✅ Collinear converged"

# =================================================
# 🔵 STEP 2: DETECT Fe INDICES
# =================================================
echo "===== Detecting Fe atoms ====="

FE_SPEC=$(awk '
/ChemicalSpeciesLabel/{f=1;next}
/%endblock/{f=0}
f && $3=="Fe"{print $1}
' "$COL")

FE_INDICES=($(awk -v fe="$FE_SPEC" '
/AtomicCoordinatesAndAtomicSpecies/{f=1;next}
/%endblock/{f=0}
f {i++; if($NF==fe) print i}
' "$COL"))

echo "Fe indices: ${FE_INDICES[*]}"

# =================================================
# 🔵 FUNCTION: CREATE SOC FILE
# =================================================
make_soc () {
    OR=$1
    TH=$2
    PH=$3

    FILE="$RUNDIR/SOC_${OR}.fdf"
    cp "$COL" "$FILE"

    cat >> "$FILE" <<EOF

Spin              spin-orbit
NonCollinearSpin  true
UseSymmetry       false

DM.AllowReuse     true
DM.UseSaveDM      true

DM.MixingWeight   0.02
DM.NumberPulay    8
DM.Tolerance      1.d-4

ElectronicTemperature 300 K
MaxSCFIterations  300

%block DM.InitSpin
EOF

    i=0
    for idx in "${FE_INDICES[@]}"; do
        if [[ "$SPIN_MODE" == "AFM" && $((i%2)) -eq 1 ]]; then
            SIGN="-"
        else
            SIGN=""
        fi
        echo "  $idx  ${SIGN}${MAGN}  $TH  $PH" >> "$FILE"
        i=$((i+1))
    done

    echo "%endblock DM.InitSpin" >> "$FILE"
}

# =================================================
# 🔵 STEP 3: GENERATE SOC FILES
# =================================================
echo "===== Generating SOC inputs ====="

make_soc X 90 0
make_soc Y 90 90
make_soc Z 0 0

# =================================================
# 🔵 STEP 4: RUN SOC (SEQUENTIAL)
# =================================================
echo "===== Running SOC ====="

for OR in X Y Z; do
    echo "Running SOC-$OR..."
    $MPI_CMD "$RUNDIR/SOC_${OR}.fdf" > "$RUNDIR/${OR}.out" 2>&1

    if [[ $(check_convergence "$RUNDIR/${OR}.out") != "OK" ]]; then
        echo "❌ SOC-$OR failed"
        exit 1
    fi
done

echo "✅ All SOC runs converged"

# =================================================
# 🔵 STEP 5: EXTRACT ENERGIES
# =================================================
EX=$(get_energy "$RUNDIR/X.out")
EY=$(get_energy "$RUNDIR/Y.out")
EZ=$(get_energy "$RUNDIR/Z.out")

# Safety check
if [[ -z "$EX" || -z "$EY" || -z "$EZ" ]]; then
    echo "❌ ERROR: Failed to extract energies"
    exit 1
fi

# Force numeric formatting safely
EX=$(awk -v v="$EX" 'BEGIN{printf "%.10f", v}')
EY=$(awk -v v="$EY" 'BEGIN{printf "%.10f", v}')
EZ=$(awk -v v="$EZ" 'BEGIN{printf "%.10f", v}')

echo "E_X = $EX"
echo "E_Y = $EY"
echo "E_Z = $EZ"
# =================================================
# 🔵 STEP 6: COMPUTE MAE
# =================================================
EIN=$(awk -v ex="$EX" -v ey="$EY" 'BEGIN{printf "%.10f", (ex+ey)/2.0}')
MAE=$(awk -v ein="$EIN" -v ez="$EZ" 'BEGIN{printf "%.6f", (ein-ez)*1000.0}')

echo "================================="
echo "🎯 MAE (meV) = $MAE"
echo "================================="

# Save results
echo "E_X,E_Y,E_Z,MAE(meV)" > "$RUNDIR/results.csv"
echo "$EX,$EY,$EZ,$MAE" >> "$RUNDIR/results.csv"

echo "Results saved in $RUNDIR"
