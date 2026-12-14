%CALISTIR_C Katman C: güneş payı yüksek bölgesel sistemde bataryanın frekans desteği.
%   frekans_ges_bess.slx modelini çalıştırır, analitik sağlama yapar, senaryoları
%   ..\sonuclar\C_sonuclar.mat dosyasına yazar.
kok = fileparts(mfilename('fullpath'));
cikti = fullfile(kok, '..', 'sonuclar');
mdl = 'frekans_ges_bess';
if ~exist(fullfile(kok, [mdl '.slx']), 'file'), frekans_model_olustur(); end
load_system(fullfile(kok, [mdl '.slx']));
C = struct();

%% 1) Analitik sağlama (doyma yok, batarya yok)
c = frekans_parametreleri(0, 0, 0, 20);
z = kos(mdl, c, '400');
beta = c.D + 3*c.a/c.R;
df_ss = -c.dP/beta*c.f0;
rocof0 = -c.dP*c.f0/(2*c.Heq);
% Kararlı hal için uzun benzetim. Başlangıç eğimi ilk 20-40 ms'den.
i = z.t >= c.t_olay + 0.02 & z.t <= c.t_olay + 0.04;
ek = polyfit(z.t(i), z.f(i), 1);
C.saglama = struct('df_ss_an', df_ss, 'df_ss_sim', z.f(end)-50, 'rocof_an', rocof0, 'rocof_sim', ek(1), ...
    'H0', c.H0, 'beta', beta);
% Doyma durumu: rezerv tükenince açığı yalnız yük sönümü karşılar
c2 = frekans_parametreleri(0.5, 0, 0, 100);
z2 = kos(mdl, c2, '400');
ac = c2.dP - 3*c2.a*c2.r_max;
C.saglama.doyma_an = 50 - ac/c2.D*c2.f0;
C.saglama.doyma_sim = z2.f(end);
fprintf('Saglama doyma: analitik %.4f Hz, simulasyon %.4f Hz\n', C.saglama.doyma_an, C.saglama.doyma_sim);
fprintf('Saglama: dF_kararli analitik %.4f Hz, simulasyon %.4f Hz (t=400 s)\n', df_ss, z.f(end)-50);
fprintf('Saglama: RoCoF analitik %.4f Hz/s, simulasyon %.4f Hz/s\n', rocof0, ek(1));
fprintf('H0 = %.3f s, beta = %.1f pu/pu\n', c.H0, beta);

%% 2) Ana senaryolar: 100 MW açık
sp = [0 0.3 0.5];
bess = {'Batarya yok', 0, 0; 'Droop, 30 MW', 30, 0; 'Droop + sanal atalet, 30 MW', 30, 5; 'Droop + sanal atalet, 50 MW', 50, 5};
Tt = {};
for i = 1:numel(sp)
    for j = 1:size(bess,1)
        c = frekans_parametreleri(sp(i), bess{j,2}, bess{j,3}, 100);
        z = kos(mdl, c);
        m = metrik(z, c);
        C.iz{i,j} = z;
        Tt(end+1,:) = {sp(i), bess{j,1}, bess{j,2}, bess{j,3}, c.Heq, m.nadir, m.t_nadir, m.rocof, m.son, m.t_alt49, m.Pb_tepe, m.E_MWh}; %#ok<SAGROW>
    end
end
C.tablo = cell2table(Tt, 'VariableNames', {'s_pv','senaryo','P_b','H_b','Heq','nadir_Hz','t_nadir_s','rocof_Hz_s','f60_Hz','t_alt49_s','Pb_tepe_MW','E_MWh'});
disp(C.tablo);

%% 3) Batarya gücü taraması: 49 Hz sınırı için gereken güç
Pb_tara = [0 10 20 30 40 50 75 100 125 150];
nad = zeros(numel(sp), numel(Pb_tara)); roc = nad;
for i = 1:numel(sp)
    for j = 1:numel(Pb_tara)
        c = frekans_parametreleri(sp(i), Pb_tara(j), 5*(Pb_tara(j)>0), 100);
        m = metrik(kos(mdl, c), c);
        nad(i,j) = m.nadir; roc(i,j) = m.rocof;
    end
end
C.Pb_tara = Pb_tara; C.sp = sp; C.nad = nad; C.roc = roc; C.bess = bess;
fprintf('Nadir [Hz] (satir: GES payi, sutun: P_b)\n'); disp(array2table(nad, 'VariableNames', compose('P%d', Pb_tara), 'RowNames', compose('s%.1f', sp)));

%% 4) Olay büyüklüğü taraması (GES payı %50, 30 MW batarya var/yok)
dPt = [25 50 75 100 125];
nad2 = zeros(2, numel(dPt));
for j = 1:numel(dPt)
    m0 = metrik(kos(mdl, frekans_parametreleri(0.5, 0, 0, dPt(j))), frekans_parametreleri(0.5, 0, 0, dPt(j)));
    c1 = frekans_parametreleri(0.5, 30, 5, dPt(j));
    m1 = metrik(kos(mdl, c1), c1);
    nad2(:,j) = [m0.nadir; m1.nadir];
end
C.dPt = dPt; C.nad2 = nad2;
disp(array2table(nad2, 'VariableNames', compose('dP%d', dPt), 'RowNames', {'yok','bess30'}));

save(fullfile(cikti, 'C_sonuclar.mat'), 'C');

%% Model görselleri
gor = fullfile(cikti, 'sekiller');
if ~exist(gor, 'dir'), mkdir(gor); end
try
    print(['-s' mdl], '-dpng', '-r200', fullfile(gor, 'simulink_ust.png'));
    alts = {'Kömür santrali','k'; 'Doğalgaz KÇ santrali','g'; 'HES','h'; 'Batarya (BESS) kontrolü','b'};
    for i = 1:size(alts,1)
        print(['-s' mdl '/' alts{i,1}], '-dpng', '-r200', fullfile(gor, ['simulink_' alts{i,2} '.png']));
    end
    fprintf('Model gorselleri yazildi.\n');
catch hata
    fprintf('Model gorseli yazilamadi: %s\n', hata.message);
end
close_system(mdl, 0);

function z = kos(mdl, c, sure)
in = Simulink.SimulationInput(mdl);
in = in.setVariable('c', c);
if nargin > 2
    in = in.setModelParameter('StopTime', sure);
end
o = sim(in);
z.t = o.tout;
z.f = 50 + o.df_hz;
z.dPb = o.dP_b * c.S_b;
z.dPm = [o.dPm_k o.dPm_g o.dPm_h] * c.S_b;
end

function m = metrik(z, c)
[m.nadir, i] = min(z.f);
m.t_nadir = z.t(i) - c.t_olay;
% RoCoF: olaydan sonraki 500 ms ortalaması
f05 = interp1(z.t, z.f, c.t_olay + 0.5);
m.rocof = (f05 - 50) / 0.5;
m.son = z.f(end);
dt = [diff(z.t); 0];
m.t_alt49 = sum(dt(z.f < 49));
m.Pb_tepe = max(z.dPb);
m.E_MWh = trapz(z.t, max(z.dPb,0)) / 3600;
end
