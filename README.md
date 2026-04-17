# 🧲 AlN–Fe Magnetic Anisotropy Energy (MAE) Automation Toolkit

![Platform](https://img.shields.io/badge/Platform-Linux-blue)
![Shell](https://img.shields.io/badge/Shell-Bash-green)
![DFT](https://img.shields.io/badge/DFT-SIESTA-orange)
![MPI](https://img.shields.io/badge/MPI-Enabled-red)
![Status](https://img.shields.io/badge/Status-Production-success)
![License](https://img.shields.io/badge/License-MIT-lightgrey)

Automated **Magnetic Anisotropy Energy (MAE)** workflows for **Fe-decorated AlN monolayers** using :contentReference[oaicite:0]{index=0}.

This toolkit provides:

✅ Three-direction SOC MAE calculation (`X`, `Y`, `Z`)  
✅ Full angular MAE scan (`θ`, `φ`)  
✅ Automatic Fe atom detection  
✅ SOC restart using converged density matrix  
✅ CSV outputs ready for plotting  

---

# 📌 Overview

Magnetic anisotropy energy (MAE) determines the preferred spin orientation of magnetic materials.

This repository automates:

- **Fast MAE estimation** using three Cartesian directions
- **Full anisotropy surface mapping** over spherical angles
- **SOC convergence acceleration**
- **Easy-axis identification**

---

# 📂 Repository Structure

```bash
.
├── run_MAE_AlN441_Fe_multi.sh
├── scan_MAE_angles.sh
├── AlN_Fe_NN.fdf
├── Fe.psml
├── Al.psml
├── N.psml
└── README.md
