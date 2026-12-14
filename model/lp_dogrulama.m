%LP_DOGRULAMA Temel bataryada LP'nin enerji dengesi ve kısıt kontrolleri.
p = parametreler();
v = veri_hazirla(p);
s = pv_model(v.G, v.Ta, v.WS, p.pv);
for ad = ["F2025","FSon12"]
    F = v.fiyat.(ad);
    lam = F.ptf_usd;
    P_b = 25; E_b = 100;
    tic; L = bess_lp_yil(s.P_ac, lam, P_b, E_b, 1, p.pv.P_bag, p.bess); t = toc;
    K = bess_kural_yil(s.P_ac, lam, P_b, E_b, 1, p.pv.P_bag, p.bess);
    g0 = min(s.P_ac, p.pv.P_bag);
    R0 = sum(lam.*g0); RL = sum(lam.*L.g); RK = sum(lam.*K.g);
    fprintf('\n[%s] LP suresi %.1f s\n', ad, t);
    fprintf('Yalniz GES: E %.1f GWh, gelir %.2f M$, yakalanan fiyat %.1f $/MWh, baz fiyat %.1f, yakalama %%%.1f\n', ...
        sum(g0)/1e3, R0/1e6, R0/sum(g0), mean(lam), 100*(R0/sum(g0))/mean(lam));
    fprintf('LP: E %.1f GWh, gelir %.2f M$, +%.2f M$/yil, desarj %.1f GWh, EFC %.0f, kirpma %.2f GWh\n', ...
        sum(L.g)/1e3, RL/1e6, (RL-R0)/1e6, sum(L.d)/1e3, sum(L.d)/p.bess.eta_d/E_b, sum(L.k)/1e3);
    fprintf('Kural: gelir %.2f M$, +%.2f M$/yil, desarj %.1f GWh, EFC %.0f (LP farkinin %%%.0f)\n', ...
        RK/1e6, (RK-R0)/1e6, sum(K.d)/1e3, sum(K.d)/p.bess.eta_d/E_b, 100*(RK-R0)/(RL-R0));
    % Kontroller
    fprintf('Maks g %.3f, min g %.4f, E aralik [%.2f %.2f], es zamanli sarj+desarj MWh %.3f\n', ...
        max(L.g), min(L.g), min(L.e), max(L.e), sum(min(L.c, L.d)));
    % Enerji denge kapanışı: ΔE = eta_c*sum(c) - sum(d)/eta_d - öz deşarj
    Emn = p.bess.soc_min*E_b;
    oz = p.bess.sigma*sum([0; L.e(1:end-1) - Emn]);
    hata = L.e(end) - p.bess.soc_min*E_b - (p.bess.eta_c*sum(L.c) - sum(L.d)/p.bess.eta_d - oz);
    fprintf('Enerji denge hatasi %.2e MWh; GES-kirp-sarj+desarj-g toplam hata %.2e\n', hata, sum(s.P_ac - L.k - L.c + L.d - L.g));
end
