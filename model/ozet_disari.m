function ozet_disari()
%OZET_DISARI Raporda geçen sayıları tek bir JSON dosyasına yazar.
%   Rapor üreteci sayıları buradan okur, böylece metin ve sonuçlar ayrışmaz.
kok = fileparts(mfilename('fullpath'));
son = fullfile(kok, '..', 'sonuclar');
load(fullfile(son, 'A_sonuclar.mat'), 'A');
load(fullfile(son, 'B_sonuclar.mat'), 'B');
load(fullfile(son, 'C_sonuclar.mat'), 'C');
p = A.p;
v = veri_hazirla(p);
o = struct();
o.p = struct('pv', p.pv, 'bess', p.bess, 'eko', p.eko, 'mus', p.mus, 'temel', p.temel, 'tarife', p.tarife);

%% GES: on hava yılı
hv = v.hava; ny = numel(hv);
pv1 = p.pv; pv1.P_dc = 1; pv1.P_inv = 1.5;
Ey = zeros(ny,5); fark = zeros(ny,1); oz = zeros(ny,2);
Pm = zeros(8760*ny,1); Pg = Pm;
for k = 1:ny
    s = pv_model(hv(k).G, hv(k).Ta, hv(k).WS, p.pv);
    g0 = min(s.P_ac, p.pv.P_bag);
    Ey(k,:) = [sum(s.P_ac) sum(g0) max(s.P_ac) max(s.T_h) mean(s.T_h(hv(k).G > 100))];
    % PVGIS karşılaştırması: 1 MWp, sınırsız evirici
    s1 = pv_model(hv(k).G, hv(k).Ta, hv(k).WS, pv1);
    oz(k,:) = [sum(s1.P_ac) sum(hv(k).P_pvgis)/1000];
    fark(k) = 100*(oz(k,1) - oz(k,2))/oz(k,2);
    j = (k-1)*8760 + (1:8760);
    Pm(j) = s1.P_ac; Pg(j) = hv(k).P_pvgis;
end
E_ac = mean(Ey(:,1)); E_g = mean(Ey(:,2));
kc = corrcoef(Pm, Pg);
o.pv = struct('E_ac_GWh', E_ac/1e3, 'E_sinir_GWh', E_g/1e3, ...
    'kirpma_GWh', (E_ac-E_g)/1e3, 'kirpma_yuzde', 100*(E_ac-E_g)/E_ac, ...
    'kf_yuzde', 100*E_g/(p.pv.P_bag*8760), 'P_maks', max(Ey(:,3)), ...
    'T_maks', max(Ey(:,4)), 'T_ort', mean(Ey(:,5)), 'temsili_yil', A.temsili_yil, ...
    'H_ort', mean(A.H), 'H_std', std(A.H), 'H_min', min(A.H), 'H_maks', max(A.H), ...
    'E_min', min(Ey(:,2))/1e3, 'E_maks', max(Ey(:,2))/1e3, 'E_std', std(Ey(:,2))/1e3, ...
    'E_std_yuzde', 100*std(Ey(:,2))/E_g, 'E_P90', (E_g - 1.282*std(Ey(:,2)))/1e3);
o.pv.fark_min = min(fark); o.pv.fark_maks = max(fark); o.pv.fark_ort = mean(fark);
o.pv.r = kc(1,2); o.pv.rmse = sqrt(mean((1000*Pm - Pg).^2));
o.pv.ozgul_model = mean(oz(:,1)); o.pv.ozgul_pvgis = mean(oz(:,2));
o.A.hava.F2025 = A.hava.F2025; o.A.hava.FSon12 = A.hava.FSon12;

%% Fiyat özeti
F = ptf_oku(fullfile(kok, '..', 'veri', 'epias_ptf_2024_2026.csv'));
don = {'Y2024', datetime(2024,1,1), datetime(2025,1,1); ...
       'F2025', datetime(2025,1,1), datetime(2026,1,1); ...
       'FSon12', datetime(2025,11,1), datetime(2026,11,1)};
for k = 1:size(don,1)
    D = F(F.zaman >= don{k,2} & F.zaman < don{k,3}, :);
    g = dateshift(D.zaman, 'start', 'day'); ug = unique(g);
    f4 = arrayfun(@(u) gun_fark(D.ptf_usd(g == u)), ug);
    h = hour(D.zaman);
    o.fiyat.(don{k,1}) = struct('ort', mean(D.ptf_usd), 'ort_tl', mean(D.ptf_tl), 'sifir', sum(D.ptf_tl < 0.01), ...
        'ogle', mean(D.ptf_usd(h >= 10 & h <= 15)), 'aksam', mean(D.ptf_usd(h >= 18 & h <= 22)), 'fark4', mean(f4));
end
Ni = F(F.zaman >= datetime(2026,4,1) & F.zaman < datetime(2026,6,1), :);
o.fiyat.nis_may26_ogle = mean(Ni.ptf_usd(hour(Ni.zaman) >= 10 & hour(Ni.zaman) <= 15));

%% Katman A
for ad = ["F2025","FSon12"]
    r0 = A.r0.(ad); y0 = A.y0.(ad); te = A.temel.(ad); L = te.ort; lam = A.lam.(ad);
    o.A.(ad) = struct('R0_MS', y0.R0/1e6, 'E0_GWh', y0.E0/1e3, 'yakalanan', y0.R0/y0.E0, 'baz', mean(lam), ...
        'oran', 100*(y0.R0/y0.E0)/mean(lam), 'NPV_pv', r0.NPV_pv/1e6, 'IRR_pv', 100*r0.IRR_pv, 'LCOE', r0.LCOE_pv, ...
        'geri', r0.geri_odeme, 'C_pv', r0.C_pv/1e6, ...
        'ek_kural', te.ek_kural, 'ek_lp', te.ek_lp, 'ek_tam', te.ek_tam, ...
        'dNPV', te.r.dNPV/1e6, 'LCOS', te.r.LCOS, 'c_basabas', te.r.c_basabas, 'C_b', te.r.C_b/1e6, 'IRR_b', 100*te.r.IRR_b, ...
        'sarj_GWh', L.c/1e3, 'desarj_GWh', L.d/1e3, 'efc', te.r.efc_1, ...
        'f_desarj', L.f_d, 'f_sarj', L.f_c, ...
        'T_sabit_MS', p.tarife.g_sabit*p.pv.P_bag/1e6, 'T_enerji_MS', p.tarife.g_enerji*y0.E0/1e6);
    o.A.tarama.(ad) = A.tarama.(ad);
    o.A.dcac.(ad) = A.duy_dcac.(ad);
    o.A.maliyet.(ad) = A.duy_maliyet.(ad);
    o.A.iskonto.(ad) = A.duy_iskonto.(ad);
    o.A.pfk.(ad) = A.pfk.(ad).tablo;
end

%% Ders formülleri: f = a*p/h + b, paralel santrallerde ağırlıklı ortalama
e = p.eko;
d = A.ders;
Pb = p.temel.P; Eb = Pb*p.temel.h;
L = A.temel.F2025.ort;
C_b = (e.c_bess_E*Eb + e.c_bess_P*Pb)*1e3;
a_b = C_b/(Pb*1e3);
p_b = e.pf + 1/15 + e.pt + e.pi;       % batarya için 15 yıl amortisman
h_b = L.d/Pb;
f_b_sabit = a_b*p_b/h_b*1000;
f_b = f_b_sabit + d.f_pv/p.bess.eta_rt;
A_d = L.g - L.d;
o.ders = struct('a', d.a_kw, 'p', 100*d.p_top, 'h', d.h, 'm', d.m, 'f', d.f_pv, ...
    'a_b', a_b, 'p_b', 100*p_b, 'h_b', h_b, 'f_b_sabit', f_b_sabit, 'f_b', f_b, ...
    'A_d_GWh', A_d/1e3, 'A_b_GWh', L.d/1e3, 'f0', (A_d*d.f_pv + L.d*f_b)/(A_d + L.d));

%% Katman B
o.B.modlar = B.modlar(:,1);
for ad = ["F2025","FSon12"]
    o.B.mod.(ad) = B.modtablo.(ad);
    o.B.sure.(ad) = B.sure.(ad);
    o.B.senaryo.(ad) = B.sure_senaryo.(ad);
    o.B.duy.(ad) = B.duy.(ad);
    o.B.fiyat.(ad) = B.fiyat.(ad);
    o.B.pazar.(ad) = B.pazar.(ad);
    o.B.m_basabas.(ad) = B.m_basabas.(ad);
    o.B.rasa.(ad) = B.rasa.(ad);
    S = B.temel.(ad);
    ri = B.r.(ad)(5);
    G = B.G.(ad){5};
    o.B.temel.(ad) = struct('ort_pfk', mean(S.rp), 'ort_sfk', mean(S.rs), 'efc_arb', S.D/p.bess.eta_d/Eb, ...
        'efc_yedek', S.D_yedek/p.bess.eta_d/Eb, 'e_min', min(S.e), 'e_maks', max(S.e), ...
        'gunluk', B.ust_sinir.(ad)(1)/1e6, 'tam', B.ust_sinir.(ad)(2)/1e6, ...
        'C_b', ri.doygun.C_b/1e6, 'IRR_sabit', 100*ri.sabit.IRR, 'IRR_doygun', 100*ri.doygun.IRR, 'IRR_sert', 100*ri.sert.IRR, ...
        'geri_sabit', ri.sabit.geri_odeme, 'geri_doygun', ri.doygun.geri_odeme, 'n_yen', ri.doygun.n_yen, ...
        'm', G.m, 'R_arb', G.R_arb(:,1)/1e6, 'R_p', G.R_p(:,1)/1e6, 'R_s', G.R_s(:,1)/1e6, ...
        'H_p', G.H_p(:,1)/8760, 'H_s', G.H_s(:,1)/8760);
end
o.B.ges_basabas = B.ges.basabas_fiyat;

%% Katman C
o.C.tablo = C.tablo;
o.C.saglama = C.saglama;
o.C.Pb_tara = C.Pb_tara; o.C.sp = C.sp; o.C.nad = C.nad;
o.C.dPt = C.dPt; o.C.nad2 = C.nad2;
% 49 Hz sınırı için gereken batarya gücü (doğrusal aradeğer)
g49 = zeros(size(C.sp));
for i = 1:numel(C.sp)
    g49(i) = interp1(C.nad(i,:), C.Pb_tara, 49);
end
o.C.P_49 = g49;
c0 = frekans_parametreleri(0, 30, 5, 100);
o.C.par = c0;

fid = fopen(fullfile(son, 'ozet.json'), 'w', 'n', 'UTF-8');
fprintf(fid, '%s', jsonencode(o, 'PrettyPrint', true));
fclose(fid);
fprintf('Ozet yazildi: ozet.json\n');
end

function x = gun_fark(pg)
s = sort(pg);
x = mean(s(end-3:end)) - mean(s(1:4));
end
