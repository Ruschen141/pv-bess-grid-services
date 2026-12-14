%CALISTIR_B Katman B: müstakil bataryanın arbitraj, PFK ve SFK ile ekonomisi.
%   GES ayrı bir yatırım olarak aynen kalır. Batarya kendi ölçümü ve bağlantısıyla
%   çalışır. Sonuçlar ..\sonuclar\B_sonuclar.mat dosyasına yazılır.
kok = fileparts(mfilename('fullpath'));
cikti = fullfile(kok, '..', 'sonuclar');
p = parametreler();
v = veri_hazirla(p);
load(fullfile(cikti, 'A_sonuclar.mat'), 'A');

sen = ["F2025","FSon12"]; sen_ad = ["2025","Son 12 ay"];
Pb0 = p.temel.P; Eb0 = p.temel.P*p.temel.h;
N = p.eko.omur; t = (1:N)';
izler.sabit  = ones(N,1);
izler.doygun = max(1 - 0.75*(t-1)/5, 0.25);
izler.sert   = 0.10*ones(N,1);

modlar = {'Yalnız arbitraj',  1,0,0;
          'Yalnız PFK',       0,1,0;
          'PFK + arbitraj',   1,1,0;
          'SFK + arbitraj',   1,0,1;
          'PFK + SFK + arbitraj', 1,1,1};
B = struct(); B.p = p; B.modlar = modlar; B.izler = izler;

for k = 1:numel(sen)
    ad = sen(k);
    D = v.fiyat.(ad);
    B.fiyat.(ad) = struct('pfk_ort', mean(D.pfk_usd), 'sfk_ort', mean(D.sfk_usd), ...
        'pfk_mw', mean(D.pfk_mw), 'sfk_mw', mean(D.sfk_mw), 'ptf_ort', mean(D.ptf_usd));
    fprintf('\n=== %s: PTF %.1f $/MWh | PFK %.1f $/MW-saat, %.0f MW | SFK %.1f $/MW-saat, %.0f MW\n', ...
        sen_ad(k), mean(D.ptf_usd), mean(D.pfk_usd), mean(D.pfk_mw), mean(D.sfk_usd), mean(D.sfk_mw));
    r0 = A.r0.(ad);

    %% 1) Gelir modları (temel batarya)
    T = cell(size(modlar,1), 1);
    for i = 1:size(modlar,1)
        mod = struct('arb', modlar{i,2}, 'pfk', modlar{i,3}, 'sfk', modlar{i,4});
        tic; G = izgara_kos(D, Pb0, Eb0, p, mod); sure = toc;
        rs = ekonomi_mustakil(G, izler.sabit, Pb0, Eb0, p);
        rd = ekonomi_mustakil(G, izler.doygun, Pb0, Eb0, p);
        rt = ekonomi_mustakil(G, izler.sert, Pb0, Eb0, p);
        B.G.(ad){i} = G; B.r.(ad)(i) = struct('sabit', rs, 'doygun', rd, 'sert', rt);
        T{i} = {modlar{i,1}, rs.R1(1)/1e6, rs.R1(2)/1e6, rs.R1(3)/1e6, rs.NPV/1e6, rd.NPV/1e6, rt.NPV/1e6, ...
            100*rd.IRR, rd.geri_odeme, (rd.NPV + r0.NPV_pv)/1e6, rd.n_yen, sure};
    end
    Tb = cell2table(vertcat(T{:}), 'VariableNames', {'mod','R_arb_MS','R_pfk_MS','R_sfk_MS','NPV_sabit_MS', ...
        'NPV_doygun_MS','NPV_sert_MS','IRR_doygun','geri_doygun','toplam_doygun_MS','n_yen','sure_s'});
    B.modtablo.(ad) = Tb;
    disp(Tb);

    %% 2) Üst sınır: tüm yıl biliniyor olsaydı
    tam = struct('arb',1,'pfk',1,'sfk',1);
    Sg = bess_mustakil_yil(D.ptf_usd, D.pfk_usd, D.sfk_usd, Pb0, Eb0, 1, p.bess, p.mus, 1, tam, 'gun');
    Sy = bess_mustakil_yil(D.ptf_usd, D.pfk_usd, D.sfk_usd, Pb0, Eb0, 1, p.bess, p.mus, 1, tam, 'yil');
    gelir = @(s) s.R_arb + s.R_p + s.R_s - s.K_yedek;
    B.ust_sinir.(ad) = [gelir(Sg) gelir(Sy)];
    B.temel.(ad) = Sg;
    fprintf('Gunluk LP / tam yil LP net gelir: %.3f / %.3f M$ (%%%.1f)\n', gelir(Sg)/1e6, gelir(Sy)/1e6, 100*gelir(Sg)/gelir(Sy));
    fprintf('Kisit kontrolu: maks d+r %.3f, maks c+r %.3f, e [%.2f %.2f], ort PFK %.1f MW, ort SFK %.1f MW, EFC(arb) %.0f, EFC(yedek) %.0f\n', ...
        max(Sg.d+Sg.rp+Sg.rs), max(Sg.c+Sg.rp+Sg.rs), min(Sg.e), max(Sg.e), mean(Sg.rp), mean(Sg.rs), ...
        Sg.D/p.bess.eta_d/Eb0, Sg.D_yedek/p.bess.eta_d/Eb0);

    %% 3) Süre taraması (fiyat alıcı varsayımında NBD güçle doğrusal ölçeklenir)
    hh = p.mus.h;
    T2 = zeros(numel(hh), 6);
    for i = 1:numel(hh)
        G = izgara_kos(D, Pb0, Pb0*hh(i), p, tam);
        rs = ekonomi_mustakil(G, izler.sabit, Pb0, Pb0*hh(i), p);
        rd = ekonomi_mustakil(G, izler.doygun, Pb0, Pb0*hh(i), p);
        rt = ekonomi_mustakil(G, izler.sert, Pb0, Pb0*hh(i), p);
        T2(i,:) = [hh(i), Pb0*hh(i), rs.C_b/1e6, rs.NPV/1e6, rd.NPV/1e6, rt.NPV/1e6];
    end
    B.sure.(ad) = array2table(T2, 'VariableNames', {'sure_h','E_MWh','yatirim_MS','NPV_sabit_MS','NPV_doygun_MS','NPV_sert_MS'});
    disp(B.sure.(ad));

    %% 3b) Gerçekçilik testleri (temel batarya, PFK + SFK + arbitraj)
    G0 = B.G.(ad){5};
    % NBD = 0 yapan sabit fiyat çarpanı (yeni girenin başa baş noktası)
    fn = @(m) getfield(ekonomi_mustakil(G0, m*ones(N,1), Pb0, Eb0, p), 'NPV'); %#ok<GFLD>
    if fn(0.1) > 0
        B.m_basabas.(ad) = NaN;   % ızgaranın altında kalıyor
    else
        B.m_basabas.(ad) = fzero(fn, [0.1 1]);
    end
    % Bugünkü fiyat T yıl sürer, sonra %10'a düşer
    TT = [0 1 2 3 5 10 25];
    npvT = zeros(size(TT));
    for i = 1:numel(TT)
        iz = 0.10*ones(N,1); iz(1:TT(i)) = 1;
        npvT(i) = fn_iz(G0, iz, Pb0, Eb0, p)/1e6;
    end
    B.sure_senaryo.(ad) = array2table([TT' npvT' npvT' + r0.NPV_pv/1e6], 'VariableNames', {'T_yil','NPV_b_MS','NPV_toplam_MS'});
    disp(B.sure_senaryo.(ad));
    if isnan(B.m_basabas.(ad)), fprintf('Basabas fiyat carpani: %%10 altinda\n'); else, fprintf('Basabas fiyat carpani: %.3f\n', B.m_basabas.(ad)); end
    % Sistem maliyeti sağlaması: PFK + SFK kapasite ödemesi
    B.pazar.(ad) = struct('pfk_MS', sum(D.pfk_usd.*D.pfk_mw)/1e6, 'sfk_MS', sum(D.sfk_usd.*D.sfk_mw)/1e6);
    fprintf('Yillik kapasite odemesi: PFK %.0f M$, SFK %.0f M$, toplam %.0f M$; %.0f MW pazarin %%%.1f''i\n', ...
        B.pazar.(ad).pfk_MS, B.pazar.(ad).sfk_MS, B.pazar.(ad).pfk_MS + B.pazar.(ad).sfk_MS, Pb0, 100*Pb0/(mean(D.pfk_mw)+mean(D.sfk_mw)));

    %% 3c) Gerçek bir tesisle karşılaştırma: Şanlıurfa RASA, 50 MW / 61,93 MWh, PFK + arbitraj
    % Piyasa beklentisi: yılda yaklaşık 5 milyon $ FAVÖK (QNB Araştırma). Karşılaştırma için
    % c_bag FAVÖK'e girmez, işletme gideri yatırımla orantılı olduğu için hesapta kalır.
    Gk = izgara_kos(D, 50, 61.93, p, struct('arb',1,'pfk',1,'sfk',0));
    favok = @(m) getfield(ekonomi_mustakil(Gk, m*ones(N,1), 50, 61.93, p), 'FAVOK1'); %#ok<GFLD>
    if favok(0.1) > 5e6 || favok(1) < 5e6
        m5 = NaN;
    else
        m5 = fzero(@(m) favok(m) - 5e6, [0.1 1]);
    end
    B.rasa.(ad) = struct('favok_m1_MS', favok(1)/1e6, 'favok_m025_MS', favok(0.25)/1e6, 'm_5MS', m5, ...
        'ort_pfk', Gk.H_p(end,1)/8760);
    fprintf('RASA benzeri: FAVOK m=1 %.1f M$, m=0.25 %.1f M$, 5 M$ icin m=%.2f, ort PFK %.1f MW\n', ...
        favok(1)/1e6, favok(0.25)/1e6, m5, Gk.H_p(end,1)/8760);

    % Tek değişkenli duyarlılık (LP yeniden çözülür)
    duy = {'k_tarife', 'mus', 'k_tarife', [0 0.5 1.5];
           'u_s',   'mus', 'u_s',   [0.05 0.30 0.50];
           'tau_p', 'mus', 'tau_p', [0.25 1.25];
           'A',     'mus', 'A',     [0.85];
           'c_bag', 'mus', 'c_bag', [50 300];
           'c_E',   'eko', 'c_bess_E', [100 180];
           'r',     'eko', 'r', [0.12 0.20]};
    T3 = {};
    for i = 1:size(duy,1)
        for x = duy{i,4}
            p2 = p; p2.(duy{i,2}).(duy{i,3}) = x;
            p2.bess.c_deg = p2.eko.yenileme*p2.eko.c_bess_E*1e3/(p2.bess.N_omur*(p2.bess.soc_max-p2.bess.soc_min));
            G2 = izgara_kos(D, Pb0, Eb0, p2, tam);
            r2d = ekonomi_mustakil(G2, izler.doygun, Pb0, Eb0, p2);
            r2t = ekonomi_mustakil(G2, izler.sert, Pb0, Eb0, p2);
            T3(end+1,:) = {duy{i,1}, x, r2d.NPV/1e6, r2t.NPV/1e6}; %#ok<SAGROW>
        end
    end
    B.duy.(ad) = cell2table(T3, 'VariableNames', {'parametre','deger','NPV_doygun_MS','NPV_sert_MS'});
    disp(B.duy.(ad));

    %% 4) GES tarafı: NBD = 0 yapan uzun vadeli satış fiyatı
    e = p.eko; y0 = A.y0.(ad);
    pvf = (1 - p.pv.yaslanma).^(t-1);
    df = (1 + e.r).^(-t);
    E_ind = sum(y0.E0 * pvf .* df);
    OM_ind = sum((e.om_pv * p.pv.P_dc * 1e3 + p.tarife.g_sabit * p.pv.P_bag) * df);
    B.ges.basabas_fiyat = (r0.C_pv + OM_ind)/E_ind + e.dengesizlik + p.tarife.g_enerji;
    fprintf('GES basabas sabit satis fiyati: %.1f $/MWh\n', B.ges.basabas_fiyat);
end
save(fullfile(cikti, 'B_sonuclar.mat'), 'B');

function v = fn_iz(G, iz, Pb, Eb, p)
r = ekonomi_mustakil(G, iz, Pb, Eb, p);
v = r.NPV;
end

function G = izgara_kos(D, Pb, Eb, p, gelir)
% Fiyat çarpanı ve SOH ızgarasında yıllık LP. Yan hizmet yoksa çarpan etkisizdir.
if gelir.pfk || gelir.sfk, m = p.mus.m; else, m = 1; end
soh = [1 p.bess.SOH_son];
[im, js] = ndgrid(1:numel(m), 1:2);
lam = D.ptf_usd; pp = D.pfk_usd; ps = D.sfk_usd; b = p.bess; mus = p.mus;
X = zeros(numel(im), 8);
parfor q = 1:numel(im)
    s = bess_mustakil_yil(lam, pp, ps, Pb, Eb, soh(js(q)), b, mus, m(im(q)), gelir);
    X(q,:) = [s.R_arb s.R_p s.R_s s.K_yedek s.D s.D_yedek s.H_p s.H_s];
end
alan = {'R_arb','R_p','R_s','K','D','D_yedek','H_p','H_s'};
for a = 1:numel(alan)
    G.(alan{a}) = reshape(X(:,a), size(im));
end
G.m = m;
end
