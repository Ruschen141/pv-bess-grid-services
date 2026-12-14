# PV Plant with Battery Storage: Energy, Frequency Support and Economics (MATLAB/Simulink)

Course project (Electric Energy Generation, Sakarya University EEE).
A utility-scale PV plant at Konya-Karapınar with a battery energy storage system (BESS), studied on ten weather years (2014–2023) and real Turkish market data.

*Depolamalı GES: yıllık enerji ve ekonomi simülasyonu, primer/sekonder frekans kontrolü (PFK/SFK) gelirleri ve Simulink yük–frekans modeli. Kod yorumları Türkçedir.*

## What the model does

- **PV model** (`pv_model.m`) driven by PVGIS 5.3 hourly irradiance, temperature and wind; validated against PVGIS output for ten years (`pv_dogrulama.m`).
- **Battery dispatch as a linear program** (`bess_lp_yil.m`, `bess_lp_tam.m`) and a rule-based alternative (`bess_kural_yil.m`): energy arbitrage on EPİAŞ hourly market clearing prices (PTF), with energy balance and constraint checks (`lp_dogrulama.m`).
- **Ancillary services**: primary/secondary frequency reserve (PFK/SFK) capacity revenue from EPİAŞ data, for a co-located and a standalone battery (`bess_mustakil_yil.m`).
- **Economics**: NPV / cash flow, size sweeps and sensitivities (`ekonomi_hesap.m`, `ekonomi_mustakil.m`, `calistir_A/B/C.m`).
- **Load–frequency model in Simulink** (`frekans_ges_bess.slx`, built by script in `frekans_model_olustur.m`): swing equation with coal, combined-cycle gas and hydro units (governor + turbine models) and a BESS frequency controller, simulated after a step generation loss.

## Run

```matlab
cd model
hepsini_calistir     % full run, ~30 min on 4 cores
```

Inputs are in `data/` (PVGIS and EPİAŞ Transparency Platform exports). All parameters are in `parametreler.m` and `frekans_parametreleri.m`. Figures are in `figures/`.

## Author

Semih Ruşen Ünüvar — [linkedin.com/in/ruschen](https://linkedin.com/in/ruschen)
