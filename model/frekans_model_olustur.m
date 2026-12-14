function frekans_model_olustur()
%FREKANS_MODEL_OLUSTUR Yük-frekans modelini Simulink'te oluşturur ve kaydeder.
%   Model: frekans_ges_bess.slx. Parametreler 'c' yapısından okunur
%   (bkz. frekans_parametreleri.m).
%
%   DİKKAT: Mevcut .slx dosyasını silip baştan kurar, modele elle yapılan
%   değişiklikler kaybolur. Parametre değiştirmek için bu fonksiyonu çalıştırmak
%   gerekmez; yalnız blok yapısı kod üzerinden değiştirildiğinde çağrılır.
mdl = 'frekans_ges_bess';
kok = fileparts(mfilename('fullpath'));
if bdIsLoaded(mdl), close_system(mdl, 0); end
% Aynı adlı dosya diskte dururken new_system "shadowing" uyarısı verir
for uzanti = {'.slx', '.slxc'}
    dosya = fullfile(kok, [mdl uzanti{1}]);
    if isfile(dosya), delete(dosya); end
end
new_system(mdl);
c = frekans_parametreleri(0, 25, 5, 100); %#ok<NASGU> % blok ifadeleri için örnek

%% Üst seviye
blok(mdl, 'simulink/Sources/Step', 'Güç açığı', [40 40 80 80], ...
    'Time', 'c.t_olay', 'Before', '0', 'After', 'c.dP');
blok(mdl, 'simulink/Math Operations/Sum', 'Güç dengesi', [330 220 360 310], ...
    'Inputs', '++++-', 'IconShape', 'rectangular');
blok(mdl, 'simulink/Continuous/Transfer Fcn', 'Salınım denklemi', [420 240 560 290], ...
    'Numerator', '[1]', 'Denominator', '[2*c.Heq c.D]');
blok(mdl, 'simulink/Math Operations/Gain', 'pu to Hz', [620 245 680 285], 'Gain', 'c.f0');
blok(mdl, 'simulink/Sinks/To Workspace', 'df_hz', [760 245 840 285], ...
    'VariableName', 'df_hz', 'SaveFormat', 'Array');
blok(mdl, 'simulink/Math Operations/Gain', 'Geri besleme', [620 420 680 460], ...
    'Gain', '-1', 'Orientation', 'left');

alt_komur(mdl, 'Kömür santrali', [140 130 280 180]);
alt_gaz(mdl, 'Doğalgaz KÇ santrali', [140 220 280 270]);
alt_hes(mdl, 'HES', [140 310 280 360]);
alt_bess(mdl, 'Batarya (BESS) kontrolü', [140 400 280 450]);

% Çıkış kayıtları
kayit = {'dPm_k', 'dPm_g', 'dPm_h', 'dP_b'};
konum = [100 130; 160 190; 220 250; 280 310];
for i = 1:4
    blok(mdl, 'simulink/Sinks/To Workspace', kayit{i}, ...
        [340 konum(i,1)+480 420 konum(i,2)+480], 'VariableName', kayit{i}, 'SaveFormat', 'Array');
end

%% Bağlantılar
add_line(mdl, 'Kömür santrali/1', 'Güç dengesi/1', 'autorouting', 'smart');
add_line(mdl, 'Doğalgaz KÇ santrali/1', 'Güç dengesi/2', 'autorouting', 'smart');
add_line(mdl, 'HES/1', 'Güç dengesi/3', 'autorouting', 'smart');
add_line(mdl, 'Batarya (BESS) kontrolü/1', 'Güç dengesi/4', 'autorouting', 'smart');
add_line(mdl, 'Güç açığı/1', 'Güç dengesi/5', 'autorouting', 'smart');
add_line(mdl, 'Güç dengesi/1', 'Salınım denklemi/1');
add_line(mdl, 'Salınım denklemi/1', 'pu to Hz/1');
add_line(mdl, 'pu to Hz/1', 'df_hz/1');
add_line(mdl, 'Salınım denklemi/1', 'Geri besleme/1', 'autorouting', 'smart');
for b = {'Kömür santrali', 'Doğalgaz KÇ santrali', 'HES', 'Batarya (BESS) kontrolü'}
    add_line(mdl, 'Geri besleme/1', [b{1} '/1'], 'autorouting', 'smart');
end
add_line(mdl, 'Kömür santrali/1', 'dPm_k/1', 'autorouting', 'smart');
add_line(mdl, 'Doğalgaz KÇ santrali/1', 'dPm_g/1', 'autorouting', 'smart');
add_line(mdl, 'HES/1', 'dPm_h/1', 'autorouting', 'smart');
add_line(mdl, 'Batarya (BESS) kontrolü/1', 'dP_b/1', 'autorouting', 'smart');

Simulink.BlockDiagram.arrangeSystem(mdl);

%% Çözücü
set_param(mdl, 'StopTime', '60', 'Solver', 'ode23t', 'MaxStep', '0.01', ...
    'RelTol', '1e-4', 'ReturnWorkspaceOutputs', 'on', 'ReturnWorkspaceOutputsName', 'out', ...
    'SaveTime', 'on', 'TimeSaveName', 'tout');
save_system(mdl, fullfile(kok, [mdl '.slx']));
fprintf('Model kaydedildi: %s.slx\n', mdl);
end

%% Yardımcılar
function b = blok(sys, kaynak, ad, poz, varargin)
b = [sys '/' ad];
add_block(kaynak, b, 'Position', poz, varargin{:});
end

function a = alt_kabuk(mdl, ad, poz, gir_ad, cik_ad)
a = [mdl '/' ad];
add_block('simulink/Ports & Subsystems/Subsystem', a, 'Position', poz);
Simulink.SubSystem.deleteContents(a);
add_block('simulink/Sources/In1', [a '/' gir_ad], 'Position', [20 60 50 75]);
add_block('simulink/Sinks/Out1', [a '/' cik_ad], 'Position', [900 60 930 75]);
end

function zincir(a, gir, cik, bloklar)
% Blokları soldan sağa tek eksende dizer ve bağlar. Konumlar burada hesaplandığı
% için otomatik yerleşime gerek kalmaz. Geniş bloklar transfer fonksiyonunun
% ifadesini "num/den" yerine açık olarak gösterir.
kaynak = struct('Gain', 'simulink/Math Operations/Gain', ...
    'TF', 'simulink/Continuous/Transfer Fcn', ...
    'Sat', 'simulink/Discontinuities/Saturation');
gen = struct('Gain', 90, 'TF', 190, 'Sat', 60);
yuk = struct('Gain', 40, 'TF', 60, 'Sat', 50);
y0 = 70; x = 90; bosluk = 40;
set_param([a '/' gir], 'Position', [20 y0-7 50 y0+7]);
onceki = gir;
for i = 1:size(bloklar, 1)
    [tur, ad, ayar] = bloklar{i, :};
    add_block(kaynak.(tur), [a '/' ad], ...
        'Position', [x y0-yuk.(tur)/2 x+gen.(tur) y0+yuk.(tur)/2], ayar{:});
    add_line(a, [onceki '/1'], [ad '/1']);
    onceki = ad;
    x = x + gen.(tur) + bosluk;
end
set_param([a '/' cik], 'Position', [x y0-7 x+30 y0+7]);
add_line(a, [onceki '/1'], [cik '/1']);
end

function alt_komur(mdl, ad, poz)
a = alt_kabuk(mdl, ad, poz, '-Δf', 'ΔPm');
zincir(a, '-Δf', 'ΔPm', { ...
    'Gain', 'Hız düşümü kazancı', {'Gain', '1/c.R'}; ...
    'TF',   'Regülatör',          {'Numerator', '[1]', 'Denominator', '[c.k.Tg 1]'}; ...
    'Sat',  'Rezerv sınırı',      {'UpperLimit', 'c.r_max', 'LowerLimit', '-c.r_max'}; ...
    'TF',   'Buhar kazanı',       {'Numerator', '[1]', 'Denominator', '[c.k.Tch 1]'}; ...
    'TF',   'Ara ısıtma',         {'Numerator', '[c.k.Fhp*c.k.Trh 1]', 'Denominator', '[c.k.Trh 1]'}; ...
    'Gain', 'Sistem tabanına',    {'Gain', 'c.a'}});
end

function alt_gaz(mdl, ad, poz)
a = alt_kabuk(mdl, ad, poz, '-Δf', 'ΔPm');
zincir(a, '-Δf', 'ΔPm', { ...
    'Gain', 'Hız düşümü kazancı',  {'Gain', '1/c.R'}; ...
    'TF',   'Regülatör',           {'Numerator', '[1]', 'Denominator', '[c.g.Tg 1]'}; ...
    'Sat',  'Rezerv sınırı',       {'UpperLimit', 'c.r_max', 'LowerLimit', '-c.r_max'}; ...
    'TF',   'Yakıt ve yanma',      {'Numerator', '[1]', 'Denominator', '[c.g.Tf 1]'}; ...
    'TF',   'Gaz + buhar türbini', {'Numerator', '[c.g.Fgt*c.g.Ts 1]', 'Denominator', '[c.g.Ts 1]'}; ...
    'Gain', 'Sistem tabanına',     {'Gain', 'c.a'}});
end

function alt_hes(mdl, ad, poz)
a = alt_kabuk(mdl, ad, poz, '-Δf', 'ΔPm');
zincir(a, '-Δf', 'ΔPm', { ...
    'Gain', 'Hız düşümü kazancı', {'Gain', '1/c.R'}; ...
    'TF',   'Geçici hız düşümü',  {'Numerator', '[c.h.Tr 1]', 'Denominator', '[(c.h.Rt/c.R)*c.h.Tr 1]'}; ...
    'TF',   'Servomotor',         {'Numerator', '[1]', 'Denominator', '[c.h.Tg 1]'}; ...
    'Sat',  'Rezerv sınırı',      {'UpperLimit', 'c.r_max', 'LowerLimit', '-c.r_max'}; ...
    'TF',   'Su sütunu',          {'Numerator', '[-c.h.Tw 1]', 'Denominator', '[0.5*c.h.Tw 1]'}; ...
    'Gain', 'Sistem tabanına',    {'Gain', 'c.a'}});
end

function alt_bess(mdl, ad, poz)
a = alt_kabuk(mdl, ad, poz, '-Δf', 'ΔPb');
blok(a, 'simulink/Continuous/Transfer Fcn', 'Frekans ölçümü', [90 45 250 95], 'Numerator', '[1]', 'Denominator', '[c.Tm 1]');
blok(a, 'simulink/Discontinuities/Dead Zone', 'Ölü bant', [290 45 340 95], 'LowerValue', '-c.db', 'UpperValue', 'c.db');
blok(a, 'simulink/Math Operations/Gain', 'Droop Kf', [380 50 460 90], 'Gain', 'c.Kf');
blok(a, 'simulink/Continuous/Transfer Fcn', 'Filtreli türev', [90 130 250 180], 'Numerator', '[1 0]', 'Denominator', '[c.Tm 1]');
blok(a, 'simulink/Math Operations/Gain', 'Sanal atalet Kh', [380 135 460 175], 'Gain', 'c.Kh');
blok(a, 'simulink/Math Operations/Sum', 'Toplam', [500 55 530 170], 'Inputs', '++', 'IconShape', 'rectangular');
blok(a, 'simulink/Discontinuities/Saturation', 'Güç sınırı ±Pb', [570 85 630 135], 'UpperLimit', 'c.Pb_pu', 'LowerLimit', '-c.Pb_pu');
blok(a, 'simulink/Continuous/Transfer Fcn', 'PCS gecikmesi', [670 85 830 135], 'Numerator', '[1]', 'Denominator', '[c.Tp 1]');
add_line(a, '-Δf/1', 'Frekans ölçümü/1', 'autorouting', 'smart');
add_line(a, 'Frekans ölçümü/1', 'Ölü bant/1', 'autorouting', 'smart');
add_line(a, 'Ölü bant/1', 'Droop Kf/1', 'autorouting', 'smart');
add_line(a, 'Droop Kf/1', 'Toplam/1', 'autorouting', 'smart');
add_line(a, '-Δf/1', 'Filtreli türev/1', 'autorouting', 'smart');
add_line(a, 'Filtreli türev/1', 'Sanal atalet Kh/1', 'autorouting', 'smart');
add_line(a, 'Sanal atalet Kh/1', 'Toplam/2', 'autorouting', 'smart');
add_line(a, 'Toplam/1', 'Güç sınırı ±Pb/1', 'autorouting', 'smart');
add_line(a, 'Güç sınırı ±Pb/1', 'PCS gecikmesi/1', 'autorouting', 'smart');
add_line(a, 'PCS gecikmesi/1', 'ΔPb/1', 'autorouting', 'smart');
end
