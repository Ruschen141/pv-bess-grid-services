%CALISTIR_A Katman A: depolamalı GES'in yıllık enerji ve ekonomi simülasyonu.
%   Her hesap 2014-2023 arasındaki on hava yılının her biri için ayrı yapılır,
%   yıllık sonuçların ortalaması nakit akışına girer. Örnek gün şekilleri ışınımı
%   ortalamaya en yakın yılı kullanır.
%   Sonuçlar ..\sonuclar\A_sonuclar.mat ve tarama_*.csv dosyalarına yazılır.
kok = fileparts(mfilename('fullpath'));
cikti = fullfile(kok, '..', 'sonuclar');
p = parametreler();
v = veri_hazirla(p);
hv = v.hava; ny = numel(hv);
Pac_y = uretim_yillari(hv, p.pv);
s = pv_model(v.G, v.Ta, v.WS, p.pv);
sen = ["F2025","FSon12"];
sen_ad = ["2025","Son 12 ay"];
A = struct();
A.p = p; A.temsili_yil = v.temsili_yil; A.H = v.H; A.yillar = v.yillar;
A.Pac_y = Pac_y;
A.Pac = s.P_ac; A.T_h = s.T_h; A.G = v.G; A.Ta = v.Ta; A.P_pvgis = v.P_pvgis; A.takvim = v.gun;
Pb0 = p.temel.P; Eb0 = p.temel.P*p.temel.h;

% PFK aylık fiyatlarını oku ve her döneme eşle
Pk = readtable(fullfile(kok, '..', 'veri', 'epias_pfk_aylik.csv'), 'TextType', 'string');
Pk.tarih = datetime(Pk.ay, 'InputFormat', 'yyyy-MM');
Pk.usd = Pk.pfk_tl_mw_saat ./ Pk.usd_kur;
A.pfk_aylik = Pk;
pfk_don.F2025  = Pk(Pk.tarih >= datetime(2025,1,1)  & Pk.tarih < datetime(2026,1,1), :);
pfk_don.FSon12 = Pk(Pk.tarih >= datetime(2025,11,1) & Pk.tarih < datetime(2026,11,1), :);

for k = 1:numel(sen)
    ad = sen(k);
    lam = v.fiyat.(ad).ptf_usd;
    A.lam.(ad) = lam;
    A.tl.(ad) = v.fiyat.(ad).ptf_tl;
    y0 = ges_ozeti(Pac_y, lam, p, p.pv.P_dc);
    r0 = ekonomi_hesap(y0, p);
    R0 = y0.R0; E0 = y0.E0;
    A.y0.(ad) = y0; A.r0.(ad) = r0;
    fprintf('\n=== %s: GES yalniz (10 yil ort.): E %.1f GWh, gelir %.2f M$, yakalanan %.1f $/MWh, baz %.1f, oran %%%.1f, NPV %.2f M$, IRR %%%.2f, LCOE %.1f, geri odeme %.1f y\n', ...
        sen_ad(k), E0/1e3, R0/1e6, R0/E0, mean(lam), 100*(R0/E0)/mean(lam), r0.NPV_pv/1e6, 100*r0.IRR_pv, r0.LCOE_pv, r0.geri_odeme);

    %% 0) Hava yılı başına GES sonucu
    t_h = zeros(ny, 5);
    for i = 1:ny
        yi = ges_ozeti(Pac_y(:,i), lam, p, p.pv.P_dc);
        ri = ekonomi_hesap(yi, p);
        t_h(i,:) = [hv(i).H, yi.E0/1e3, (sum(Pac_y(:,i)) - yi.E0)/1e3, yi.R0/yi.E0, ri.NPV_pv/1e6];
    end
    A.hava.(ad) = array2table([v.yillar' t_h], 'VariableNames', {'yil','H_kWh_m2','E_GWh','kirpma_GWh','yakalanan','NPV_MS'});
    disp(A.hava.(ad));

    %% 1) Boyut taraması (yalnız arbitraj)
    PP = p.tarama.P; HH = p.tarama.h;
    satir = cell(numel(PP)*numel(HH), 1); m = 0;
    for i = 1:numel(PP)
        for j = 1:numel(HH)
            m = m + 1;
            y = yil_kosusu(Pac_y, lam, PP(i), PP(i)*HH(j), p.pv.P_bag, p, y0);
            r = ekonomi_hesap(y, p);
            satir{m} = {PP(i), HH(j), PP(i)*HH(j), (y.R1-R0)/1e6, y.D1/1e3, r.efc_1, r.C_b/1e6, r.dNPV/1e6, ...
                r.NPV_toplam/1e6, 100*r.IRR_b, r.LCOS, r.c_basabas, r.n_yenileme};
        end
    end
    Tb = cell2table(vertcat(satir{:}), 'VariableNames', {'P_MW','sure_h','E_MWh','ek_gelir_MS','desarj_GWh', ...
        'EFC','yatirim_MS','dNPV_MS','NPV_toplam_MS','IRR_b_yuzde','LCOS','c_basabas','n_yenileme'});
    A.tarama.(ad) = Tb;
    writetable(Tb, fullfile(cikti, sprintf('tarama_%s.csv', ad)));
    fprintf('Tarama tamam: dNPV aralik [%.2f %.2f] M$, c_basabas aralik [%.0f %.0f] $/kWh\n', ...
        min(Tb.dNPV_MS), max(Tb.dNPV_MS), min(Tb.c_basabas), max(Tb.c_basabas));

    %% 2) Temel batarya: ayrıntı ve işletme stratejisi karşılaştırması
    b = p.bess; bag = p.pv.P_bag;
    M = zeros(ny, 9);
    parfor i = 1:ny
        Li = bess_lp_yil(Pac_y(:,i), lam, Pb0, Eb0, 1, bag, b);
        Ki = bess_kural_yil(Pac_y(:,i), lam, Pb0, Eb0, 1, bag, b);
        Ui = bess_lp_tam(Pac_y(:,i), lam, Pb0, Eb0, 1, bag, b);
        M(i,:) = [sum(lam.*Ki.g) sum(lam.*Li.g) sum(lam.*Ui.g) sum(Li.c) sum(Li.d) ...
                  sum(lam.*Li.c) sum(lam.*Li.d) sum(Li.k) sum(Li.g)];
    end
    o = mean(M, 1);
    A.temel.(ad).L = bess_lp_yil(s.P_ac, lam, Pb0, Eb0, 1, bag, b);   % örnek gün şekli için
    y = yil_kosusu(Pac_y, lam, Pb0, Eb0, bag, p, y0);
    A.temel.(ad).y = y; A.temel.(ad).r = ekonomi_hesap(y, p);
    A.temel.(ad).ek_kural = (o(1) - R0)/1e6;
    A.temel.(ad).ek_lp    = (o(2) - R0)/1e6;
    A.temel.(ad).ek_tam   = (o(3) - R0)/1e6;
    A.temel.(ad).ort = struct('c', o(4), 'd', o(5), 'f_c', o(6)/o(4), 'f_d', o(7)/o(5), 'k', o(8), 'g', o(9));
    fprintf('Strateji ek gelir [M$/yil]: kural %.3f, gunluk LP %.3f, tam yil LP %.3f\n', ...
        A.temel.(ad).ek_kural, A.temel.(ad).ek_lp, A.temel.(ad).ek_tam);
    fprintf('Temel: kirpma(yalniz GES) %.2f GWh, sarj %.1f GWh, desarj %.1f GWh, kayip %.2f GWh, EFC %.0f, satis fiyati desarj %.1f, sarj saatleri fiyati %.1f\n', ...
        mean(sum(max(Pac_y - bag, 0), 1))/1e3, o(4)/1e3, o(5)/1e3, (o(4)-o(5))/1e3, o(5)/b.eta_d/Eb0, o(7)/o(5), o(6)/o(4));

    %% 3) Batarya maliyeti duyarlılığı (c_deg de değiştiği için LP yeniden çözülür)
    cE = [60 80 100 130 160];
    dn = zeros(size(cE));
    for i = 1:numel(cE)
        p2 = p; p2.eko.c_bess_E = cE(i);
        p2.bess.c_deg = p2.eko.yenileme*cE(i)*1e3/(p2.bess.N_omur*(p2.bess.soc_max-p2.bess.soc_min));
        y2 = yil_kosusu(Pac_y, lam, Pb0, Eb0, bag, p2, y0);
        r2 = ekonomi_hesap(y2, p2);
        dn(i) = r2.dNPV/1e6;
    end
    A.duy_maliyet.(ad) = table(cE', dn', 'VariableNames', {'c_E','dNPV_MS'});

    %% 4) İskonto oranı duyarlılığı
    rr = [0.06 0.08 0.10 0.12];
    t_r = zeros(numel(rr), 2);
    for i = 1:numel(rr)
        p2 = p; p2.eko.r = rr(i);
        r2 = ekonomi_hesap(y, p2);
        t_r(i,:) = [r2.NPV_pv r2.dNPV]/1e6;
    end
    A.duy_iskonto.(ad) = table(rr', t_r(:,1), t_r(:,2), 'VariableNames', {'r','NPV_pv_MS','dNPV_MS'});

    %% 5) DC/AC oranı
    oran = [1.2 1.3 1.4 1.5 1.6];
    t_o = zeros(numel(oran), 6);
    for i = 1:numel(oran)
        pv2 = p.pv; pv2.P_dc = oran(i)*bag; pv2.P_inv = pv2.P_dc/1.083;
        Pac2 = uretim_yillari(hv, pv2);
        y00 = ges_ozeti(Pac2, lam, p, pv2.P_dc);
        r00 = ekonomi_hesap(y00, p);
        y2 = yil_kosusu(Pac2, lam, Pb0, Eb0, bag, p, y00);
        y2.P_dc = pv2.P_dc;
        r2 = ekonomi_hesap(y2, p);
        Eac = mean(sum(Pac2, 1));
        t_o(i,:) = [pv2.P_dc, 100*(Eac - y00.E0)/Eac, y2.K1/1e3, r00.NPV_pv/1e6, r2.NPV_toplam/1e6, r2.dNPV/1e6];
    end
    A.duy_dcac.(ad) = array2table([oran' t_o], 'VariableNames', {'oran','P_dc','kirpilan_yuzde','kalan_kirpma_GWh','NPV_pv_MS','NPV_toplam_MS','dNPV_MS'});
    disp(A.duy_dcac.(ad));

    %% 6) PFK + arbitraj
    PKd = pfk_don.(ad);
    hsap = sum(PKd.saat .* PKd.usd);            % $/MW-yıl (kullanılabilirlik öncesi)
    lam_pfk = hsap / sum(PKd.saat);             % ortalama $/MW-saat
    A.pfk.(ad).ortalama = lam_pfk;
    A.pfk.(ad).pazar = mean(PKd.pfk_miktar_mw);
    N = p.eko.omur; t = (1:N)';
    prof.sabit      = ones(N,1);
    prof.doygun     = max(1 - 0.75*(t-1)/5, 0.25);  % 5 yılda %25'e iner
    prof.sert       = 0.10*ones(N,1);
    orn = p.pfk.oranlar;
    T_p = zeros(numel(orn), 8);
    for i = 1:numel(orn)
        P_r = orn(i)*Pb0;
        y3 = pfk_kosusu(Pac_y, lam, Pb0, Eb0, P_r, p, y0, hsap);
        y3.f_pfk = prof.sabit; r3 = ekonomi_hesap(y3, p);
        y3b = y3; y3b.f_pfk = prof.doygun; r3b = ekonomi_hesap(y3b, p);
        y3c = y3; y3c.f_pfk = prof.sert;   r3c = ekonomi_hesap(y3c, p);
        % PFK geliri sıfırken (ama rezerv ayrılmışken) dNPV: başabaş fiyat için
        y0p = y3; y0p.R_pfk = 0; r0p = ekonomi_hesap(y0p, p);
        if P_r > 0
            lam_ba = -r0p.dNPV / (r0p.sum_df * P_r * 8760 * p.pfk.emre_amade);
        else
            lam_ba = NaN;
        end
        T_p(i,:) = [orn(i), P_r, y3.R_pfk/1e6, (y3.R1-R0)/1e6, r3.dNPV/1e6, r3b.dNPV/1e6, r3c.dNPV/1e6, lam_ba];
        if orn(i) == 1
            A.pfk.(ad).tam = r3; A.pfk.(ad).tam_doygun = r3b; A.pfk.(ad).tam_sert = r3c;
        end
        if abs(orn(i) - 0.4) < 1e-9
            A.pfk.(ad).kismi = r3; A.pfk.(ad).kismi_doygun = r3b; A.pfk.(ad).kismi_sert = r3c;
            A.pfk.(ad).y_kismi = y3;
        end
    end
    A.pfk.(ad).tablo = array2table(T_p, 'VariableNames', {'oran','P_pfk_MW','R_pfk_MS','ek_arbitraj_MS','dNPV_sabit_MS','dNPV_doygun_MS','dNPV_sert_MS','basabas_usd_MW_saat'});
    fprintf('PFK ortalama %.1f $/MW-saat, %.0f $/MW-yil, pazar %.0f MW\n', lam_pfk, hsap, A.pfk.(ad).pazar);
    disp(A.pfk.(ad).tablo);
end

%% Ders notlarındaki maliyet formülü: f = a*p/h + b
e = p.eko;
A.ders.p_top = e.pf + e.pa + e.pt + e.pi;
A.ders.a_kw  = e.c_pv * p.pv.P_dc / p.pv.P_bag;     % $/kW (AC bağlantı gücü başına)
A.ders.h     = A.y0.F2025.E0 / p.pv.P_bag;          % yıllık işletme süresi [saat]
A.ders.m     = A.ders.h / 8760;                     % yükleme katsayısı
A.ders.f_pv  = A.ders.a_kw * A.ders.p_top / A.ders.h * 1000;  % $/MWh
fprintf('\nDers formulu: a=%.0f $/kW, p=%%%.1f, h=%.0f saat, m=%.3f, f=%.1f $/MWh\n', ...
    A.ders.a_kw, 100*A.ders.p_top, A.ders.h, A.ders.m, A.ders.f_pv);

save(fullfile(cikti, 'A_sonuclar.mat'), 'A');

function Pac = uretim_yillari(hv, pv)
% Her hava yılı için GES üretimi (8760 x yıl sayısı)
Pac = zeros(8760, numel(hv));
for i = 1:numel(hv)
    si = pv_model(hv(i).G, hv(i).Ta, hv(i).WS, pv);
    Pac(:,i) = si.P_ac;
end
end

function y0 = ges_ozeti(Pac, lam, p, P_dc)
% Yalnız GES: hava yıllarının ortalama satışı ve geliri
g = min(Pac, p.pv.P_bag);
R0 = mean(sum(lam.*g, 1)); E0 = mean(sum(g, 1));
y0 = struct('P_dc',P_dc,'P_b',0,'E_b',0,'R0',R0,'E0',E0,'R1',R0,'E1',E0,'D1',0,'R2',R0,'E2',E0,'D2',0);
end

function y = yil_kosusu(Pac, lam, Pb, Eb, P_bag, p, y0)
% Aynı batarya için SOH = 1 ve SOH = SOH_son koşuları, hava yılları ortalaması
b = p.bess; ny = size(Pac, 2);
M = zeros(ny, 7);
parfor i = 1:ny
    L1 = bess_lp_yil(Pac(:,i), lam, Pb, Eb, 1, P_bag, b);
    L2 = bess_lp_yil(Pac(:,i), lam, Pb, Eb, b.SOH_son, P_bag, b);
    M(i,:) = [sum(lam.*L1.g) sum(L1.g) sum(L1.d) sum(lam.*L2.g) sum(L2.g) sum(L2.d) sum(L1.k)];
end
o = mean(M, 1);
y = y0; y.P_b = Pb; y.E_b = Eb;
y.R1 = o(1); y.E1 = o(2); y.D1 = o(3);
y.R2 = o(4); y.E2 = o(5); y.D2 = o(6); y.K1 = o(7);
end

function y = pfk_kosusu(Pac, lam, Pb, Eb, P_r, p, y0, h_sap)
% Batarya gücünün P_r kadarı PFK'ya ayrılır. Kalan güçle arbitraj yapılır.
% Bağlantı noktasında da P_r kadar yukarı yönlü pay bırakılır.
b = p.bess;
b.E_alt = P_r * p.pfk.tau / b.eta_d;
b.E_ust = P_r * p.pfk.tau * b.eta_c;
if P_r > 0 && Eb*p.bess.SOH_son/P_r < p.pfk.ER_min
    error('Enerji/rezerv orani %g altinda: E=%g, P_r=%g', p.pfk.ER_min, Eb*p.bess.SOH_son, P_r);
end
P_bag = p.pv.P_bag - P_r;
ny = size(Pac, 2); Pk = Pb - P_r; SOHs = b.SOH_son;
M = zeros(ny, 6);
parfor i = 1:ny
    L1 = bess_lp_yil(Pac(:,i), lam, Pk, Eb, 1, P_bag, b);
    L2 = bess_lp_yil(Pac(:,i), lam, Pk, Eb, SOHs, P_bag, b);
    M(i,:) = [sum(lam.*L1.g) sum(L1.g) sum(L1.d) sum(lam.*L2.g) sum(L2.g) sum(L2.d)];
end
o = mean(M, 1);
y = y0; y.P_b = Pb; y.E_b = Eb;
y.R1 = o(1); y.E1 = o(2); y.D1 = o(3);
y.R2 = o(4); y.E2 = o(5); y.D2 = o(6);
y.R_pfk = P_r * h_sap * p.pfk.emre_amade;
% Frekans dalgalanmasından kaynaklanan çevrim: yarısı deşarj, yarısı şarj
y.D_pfk = P_r * 8760 * p.pfk.kullanim / 2;
y.K_pfk = y.D_pfk * ((1/b.eta_rt - 1) * mean(lam) + p.tarife.g_enerji);
end
