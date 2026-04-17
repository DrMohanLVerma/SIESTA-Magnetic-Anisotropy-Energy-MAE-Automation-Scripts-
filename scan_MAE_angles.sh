#!/usr/bin/env bash
set -euo pipefail

WORKDIR="/home/siesta-india/AlN441_Fe_project/MAE_scan"
TEMPLATE="$WORKDIR/AlN_Fe_NN.fdf"
MPI_CMD="mpirun --oversubscribe -np $(nproc) siesta"

MAGN=2.5
SPIN_MODE="FM"

RUNID=$(date +%Y%m%d_%H%M%S)
RUNDIR="$WORKDIR/scan_$RUNID"
mkdir -p "$RUNDIR"

echo "theta,phi,Energy(eV)" > "$RUNDIR/mae_scan.csv"

# ===============================
# STEP 1: COLLINEAR BASE
# ===============================
COL="$RUNDIR/base.fdf"
cp "$TEMPLATE" "$COL"

cat >> "$COL" <<EOF
Spin              polarized
NonCollinearSpin  false

DM.MixingWeight   0.05
DM.NumberPulay    8
DM.Tolerance      1.d-4

ElectronicTemperature 300 K
SaveDM true
EOF

$MPI_CMD "$COL" > "$RUNDIR/base.out" 2>&1

# ===============================
# DETECT Fe atoms
# ===============================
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

echo "Fe atoms: ${FE_INDICES[*]}"

# ===============================
# FUNCTION: run one angle
# ===============================
run_angle () {
    TH=$1
    PH=$2

    FILE="$RUNDIR/T_${TH}_P_${PH}.fdf"
    OUT="$RUNDIR/T_${TH}_P_${PH}.out"

    cp "$COL" "$FILE"

    cat >> "$FILE" <<EOF
Spin              spin-orbit
NonCollinearSpin  true
UseSymmetry       false

DM.AllowReuse     true
DM.UseSaveDM      true

DM.MixingWeight   0.02
DM.NumberPulay    8

ElectronicTemperature 300 K

%block DM.InitSpin
EOF

    for idx in "${FE_INDICES[@]}"; do
        echo " $idx $MAGN $TH $PH" >> "$FILE"
    done

    echo "%endblock DM.InitSpin" >> "$FILE"

    $MPI_CMD "$FILE" > "$OUT" 2>&1

    E=$(grep "Total =" "$OUT" | tail -1 | awk '{print $NF}')

    if [[ -z "$E" ]]; then
        echo "FAIL at θ=$TH φ=$PH"
        exit 1
    fi

    echo "$TH,$PH,$E" >> "$RUNDIR/mae_scan.csv"
    echo "Done θ=$TH φ=$PH"
}

# ===============================
# SCAN GRID
# ===============================

for TH in 0 30 60 90 120 150 180; do
    for PH in 0 60 120 180 240 300; do
        run_angle $TH $PH
    done
done

echo "Scan complete: $RUNDIR/mae_scan.csv"
