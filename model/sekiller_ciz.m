function sekiller_ciz()
%SEKILLER_CIZ Rapor şekillerini üretir. Önce calistir_A, calistir_B ve calistir_C çalıştırılmalıdır.
kok = fileparts(mfilename('fullpath'));
son = fullfile(kok, '..', 'sonuclar');
gor = fullfile(son, 'sekiller');
if ~exist(gor, 'dir'), mkdir(gor); end
load(fullfile(son, 'A_sonuclar.mat'), 'A');
load(fullfile(son, 'B_sonuclar.mat'), 'B');
load(fullfile(son, 'C_sonuclar.mat'), 'C');
p = A.p;

% Renk rolleri (dört kategorik slot + mürekkepler)
r.mavi = hex('#2a78d6'); r.tur = hex('#eb6834'); r.su = hex('#1baf7a'); r.sari = hex('#eda100');
r.mor = hex('#6250d6');
r.yazi = hex('#0b0b0b'); r.ikinci = hex('#52514e'); r.silik = hex('#898781');
r.izgara = hex('#e1e0d9'); r.eksen = hex('#c3c2b7');
set(groot, 'DefaultAxesFontName', 'Arial', 'DefaultTextFontName', 'Arial', ...
    'DefaultAxesFontSize', 9, 'DefaultTextFontSize', 9);

ptf_isi(A, r, gor);
gunluk_profil(A, r, gor);
pv_dogrulama_sekli(A, r, gor);
isletme_ornegi(A, r, gor);
tarama_isi(A, r, gor);
pfk_fiyat(A, r, gor);
pfk_npv(A, r, gor);
dcac(A, r, gor);
frekans_izleri(C, r, gor);
guc_paylasimi(C, r, gor);
nadir_guc(C, r, gor);
tek_hat(p, r, gor);
mod_npv(B, r, gor);
t_senaryo(B, r, gor);
gelir_bilesimi(B, r, gor);
rezerv_gunleri(A, B, r, gor);
fprintf('Sekiller yazildi: %s\n', gor);
end

%% Şekiller
function ptf_isi(A, r, gor)
f = sekil(16, 6.4);
t = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
adlar = {'F2025','2025'; 'FSon12','Kasım 2025 - Ekim 2026'};
ay = month(A.takvim); sa = hour(A.takvim);
Mx = zeros(12,24,2);
for k = 1:2
    lam = A.lam.(adlar{k,1});
    for m = 1:12, for h = 0:23
        Mx(m,h+1,k) = mean(lam(ay==m & sa==h));
    end, end
end
ust = max(Mx(:));
harita = ramp_mavi();
for k = 1:2
    a = nexttile(t);
    imagesc(a, 0:23, 1:12, Mx(:,:,k)); clim(a, [0 ust]); colormap(a, harita);
    title(a, adlar{k,2}, 'FontWeight', 'normal', 'Color', r.yazi);
    xlabel(a, 'Saat (TSİ)');
    if k == 1, ylabel(a, 'Ay'); end
    set(a, 'YTick', 1:12, 'YTickLabel', {'Oca','Şub','Mar','Nis','May','Haz','Tem','Ağu','Eyl','Eki','Kas','Ara'}, ...
        'XTick', 0:4:20, 'TickLength', [0 0], 'XColor', r.ikinci, 'YColor', r.ikinci, 'Box', 'off');
end
cb = colorbar(a); cb.Layout.Tile = 'east'; cb.Label.String = 'Ortalama PTF ($/MWh)';
cb.Color = r.ikinci; cb.Box = 'off';
kaydet(f, gor, 'ptf_isi');
end

function gunluk_profil(A, r, gor)
f = sekil(16, 8.6);
t = tiledlayout(f, 2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
sa = hour(A.takvim);
pr = zeros(24,3);
for h = 0:23
    pr(h+1,1) = mean(A.lam.F2025(sa==h));
    pr(h+1,2) = mean(A.lam.FSon12(sa==h));
    pr(h+1,3) = mean(A.Pac_y(sa==h, :), 'all');   % on hava yılı ortalaması
end
a = nexttile(t);
plot(a, 0:23, pr(:,1), 'Color', r.mavi, 'LineWidth', 1.6, 'DisplayName', '2025'); hold(a, 'on');
plot(a, 0:23, pr(:,2), 'Color', r.tur, 'LineWidth', 1.6, 'DisplayName', 'Kasım 2025 - Ekim 2026');
ylabel(a, 'Ortalama PTF ($/MWh)'); ylim(a, [0 100]); xlim(a, [-0.5 23.5]); set(a, 'XTick', 0:2:22);
legend(a, 'Location', 'southwest', 'Box', 'off');
sade(a, r); set(a, 'XTickLabel', []);
a = nexttile(t);
bar(a, 0:23, pr(:,3), 0.7, 'FaceColor', r.sari, 'EdgeColor', 'none');
ylabel(a, 'Ortalama GES üretimi (MW)'); xlabel(a, 'Saat (TSİ)'); xlim(a, [-0.5 23.5]); set(a, 'XTick', 0:2:22);
sade(a, r);
kaydet(f, gor, 'gunluk_profil');
end

function pv_dogrulama_sekli(A, r, gor)
f = sekil(16, 6);
a = axes(f);
ay = month(A.takvim);
pv = A.p.pv; pv.P_dc = 1; pv.P_inv = 1.5;
% 1 MWp sınırsız evirici ile aynı model. PVGIS değeri W/kWp, model MW/MWp.
y = zeros(12,2);
% Rüzgâr hızı A içinde saklanmadığı için hava verisi yeniden okunur. On yılın ortalaması.
v = veri_hazirla(A.p);
for k = 1:numel(v.hava)
    s = pv_model(v.hava(k).G, v.hava(k).Ta, v.hava(k).WS, pv);
    for m = 1:12
        y(m,1) = y(m,1) + sum(s.P_ac(ay==m))/numel(v.hava);
        y(m,2) = y(m,2) + sum(v.hava(k).P_pvgis(ay==m))/1000/numel(v.hava);
    end
end
b = bar(a, 1:12, y, 1, 'EdgeColor', 'none');
b(1).FaceColor = r.mavi; b(2).FaceColor = r.tur;
b(1).DisplayName = 'Bu çalışmadaki model'; b(2).DisplayName = 'PVGIS';
ylabel(a, 'Aylık özgül verim (kWh/kWp)');
set(a, 'XTick', 1:12, 'XTickLabel', {'Oca','Şub','Mar','Nis','May','Haz','Tem','Ağu','Eyl','Eki','Kas','Ara'});
legend(a, 'Location', 'northwest', 'Box', 'off', 'Orientation', 'horizontal');
sade(a, r);
kaydet(f, gor, 'pv_dogrulama');
end

function isletme_ornegi(A, r, gor)
% Nisan ayında beş gün: son 12 ay fiyatları
L = A.temel.FSon12.L; lam = A.lam.FSon12; Pac = A.Pac;
bas = find(A.takvim == datetime(2025,4,14)); idx = bas:(bas+5*24-1);
sa = (0:numel(idx)-1)/24;
f = sekil(16, 12);
t = tiledlayout(f, 3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
a = nexttile(t);
stairs(a, sa, lam(idx), 'Color', r.mavi, 'LineWidth', 1.3);
ylabel(a, 'PTF ($/MWh)'); ylim(a, [0 100]); xlim(a, [0 5]); set(a, 'XTick', 0:5); sade(a, r); set(a, 'XTickLabel', []);
a = nexttile(t);
stairs(a, sa, Pac(idx), 'Color', r.sari, 'LineWidth', 1.3, 'DisplayName', 'GES üretimi'); hold(a, 'on');
stairs(a, sa, L.g(idx), 'Color', r.tur, 'LineWidth', 1.3, 'DisplayName', 'Şebekeye satış');
stairs(a, sa, L.d(idx) - L.c(idx), 'Color', r.su, 'LineWidth', 1.3, 'DisplayName', 'Batarya (+deşarj, −şarj)');
yline(a, 0, 'Color', r.eksen, 'HandleVisibility', 'off');
ylabel(a, 'Güç (MW)'); xlim(a, [0 5]); set(a, 'XTick', 0:5);
lg = legend(a, 'Orientation', 'horizontal', 'Box', 'off'); lg.Layout.Tile = 'north';
sade(a, r); set(a, 'XTickLabel', []);
a = nexttile(t);
plot(a, sa, 100*L.e(idx)/(A.p.temel.P*A.p.temel.h), 'Color', r.su, 'LineWidth', 1.5);
ylabel(a, 'Şarj durumu (%)'); xlabel(a, 'Nisan ayının günleri (gün başlangıcı)'); ylim(a, [0 100]); xlim(a, [0 5]); set(a, 'XTick', 0:5);
sade(a, r); set(a, 'XTickLabel', {'14','15','16','17','18','19'});
kaydet(f, gor, 'isletme_ornegi');
end

function tarama_isi(A, r, gor)
f = sekil(16, 6.6);
t = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
PP = A.p.tarama.P; HH = A.p.tarama.h;
adlar = {'F2025','2025 fiyatları'; 'FSon12','Son 12 ay fiyatları'};
tum = [A.tarama.F2025.dNPV_MS; A.tarama.FSon12.dNPV_MS];
for k = 1:2
    T = A.tarama.(adlar{k,1});
    Z = reshape(T.dNPV_MS, numel(HH), numel(PP));
    a = nexttile(t);
    imagesc(a, 1:numel(PP), 1:numel(HH), Z); clim(a, [min(tum) 0]); colormap(a, ramp_kirmizi());
    set(a, 'XTick', 1:numel(PP), 'XTickLabel', string(PP), 'YTick', 1:numel(HH), 'YTickLabel', string(HH), ...
        'YDir', 'normal', 'TickLength', [0 0], 'XColor', r.ikinci, 'YColor', r.ikinci, 'Box', 'off');
    xlabel(a, 'Batarya gücü (MW)');
    if k == 1, ylabel(a, 'Süre (saat)'); end
    title(a, adlar{k,2}, 'FontWeight', 'normal', 'Color', r.yazi);
    for i = 1:numel(HH), for j = 1:numel(PP)
        v = Z(i,j);
        renk = r.yazi; if v < 0.55*min(tum), renk = [1 1 1]; end
        text(a, j, i, virgul(sprintf('%.1f', v)), 'HorizontalAlignment', 'center', 'Color', renk, 'FontSize', 8);
    end, end
end
cb = colorbar(a); cb.Layout.Tile = 'east'; cb.Label.String = 'Bataryanın ek NBD''si (milyon $)';
cb.Color = r.ikinci; cb.Box = 'off';
kaydet(f, gor, 'tarama_isi');
end

function pfk_fiyat(A, r, gor)
% PFK ve SFK kapasite fiyatı ile tedarik miktarı (aylık ortalama)
Pk = A.pfk_aylik;
kok = fileparts(mfilename('fullpath'));
opt = detectImportOptions(fullfile(kok, '..', 'veri', 'epias_yan_hizmet_saatlik.csv'), 'Delimiter', ',');
opt = setvartype(opt, 'zaman_tsi', 'char');
Y = readtable(fullfile(kok, '..', 'veri', 'epias_yan_hizmet_saatlik.csv'), opt);
Y.ay = dateshift(datetime(Y.zaman_tsi, 'InputFormat', 'yyyy-MM-dd HH:mm'), 'start', 'month');
mw = zeros(height(Pk), 2);
for i = 1:height(Pk)
    b = Y.ay == Pk.tarih(i);
    mw(i,:) = [mean(Y.pfk_miktar_mw(b)) mean(Y.sfk_miktar_mw(b))];
end
f = sekil(16, 8.6);
t = tiledlayout(f, 2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
a = nexttile(t); hold(a, 'on');
plot(a, Pk.tarih, Pk.pfk_tl_mw_saat./Pk.usd_kur, '-o', 'Color', r.mor, 'MarkerFaceColor', r.mor, 'MarkerSize', 3.5, 'LineWidth', 1.6, 'DisplayName', 'PFK');
plot(a, Pk.tarih, Pk.sfk_tl_mw_saat./Pk.usd_kur, '-s', 'Color', r.sari, 'MarkerFaceColor', r.sari, 'MarkerSize', 3.5, 'LineWidth', 1.6, 'DisplayName', 'SFK');
ylabel(a, 'Fiyat ($/MW-saat)'); sade(a, r);
lg = legend(a, 'Orientation', 'horizontal', 'Box', 'off'); lg.Layout.Tile = 'north';
a.XAxis.TickValues = Pk.tarih(1:3:end); set(a, 'XTickLabel', []);
a = nexttile(t); hold(a, 'on');
plot(a, Pk.tarih, mw(:,1), '-o', 'Color', r.mor, 'MarkerFaceColor', r.mor, 'MarkerSize', 3.5, 'LineWidth', 1.6, 'HandleVisibility', 'off');
plot(a, Pk.tarih, mw(:,2), '-s', 'Color', r.sari, 'MarkerFaceColor', r.sari, 'MarkerSize', 3.5, 'LineWidth', 1.6, 'HandleVisibility', 'off');
ylabel(a, 'Rezerv (MW)'); ylim(a, [0 1200]); sade(a, r);
xtickformat(a, 'MM.yy'); a.XAxis.TickValues = Pk.tarih(1:3:end);
kaydet(f, gor, 'pfk_fiyat');
end

function mod_npv(B, r, gor)
% Gelir kaynaklarına göre bataryanın NBD'si (doygunluk senaryosu)
ad = B.modlar(:,1);
x = [B.modtablo.F2025.NPV_doygun_MS B.modtablo.FSon12.NPV_doygun_MS];
f = sekil(16, 7.2);
a = axes(f); hold(a, 'on');
b = barh(a, 1:numel(ad), x, 0.78, 'EdgeColor', 'none');
b(1).FaceColor = r.mavi; b(2).FaceColor = r.tur;
b(1).DisplayName = '2025 fiyatları'; b(2).DisplayName = 'Son 12 ay fiyatları';
set(a, 'YDir', 'reverse', 'YTick', 1:numel(ad), 'YTickLabel', ad);
xline(a, 0, 'Color', r.ikinci, 'LineWidth', 0.8, 'HandleVisibility', 'off');
for k = 1:2
    y = b(k).XEndPoints; v = x(:,k);
    for i = 1:numel(v)
        if v(i) >= 0, ha = 'left'; dx = 0.7; else, ha = 'right'; dx = -0.7; end
        text(a, v(i)+dx, y(i), virgul(sprintf('%+.1f', v(i))), 'HorizontalAlignment', ha, 'VerticalAlignment', 'middle', 'FontSize', 8, 'Color', r.yazi);
    end
end
% Negatif değer etiketleri çubuğun solunda kalır, eksen onlara yer bırakır
xlabel(a, 'Bataryanın NBD''si (milyon $)'); xlim(a, [floor(min(x(:))/5)*5 - 5, ceil(max(x(:))/10)*10 + 10]);
set(a, 'Box', 'off', 'TickDir', 'out', 'XColor', r.ikinci, 'YColor', r.ikinci, 'GridColor', r.izgara, 'GridAlpha', 1, 'XGrid', 'on', 'YGrid', 'off', 'LineWidth', 0.6);
legend(a, 'Location', 'northoutside', 'Orientation', 'horizontal', 'Box', 'off');
kaydet(f, gor, 'mod_npv');
end

function t_senaryo(B, r, gor)
% Bugünkü fiyatın kaç yıl sürdüğüne göre NBD
f = sekil(16, 6.8);
t = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
adlar = {'F2025','2025 fiyatları'; 'FSon12','Son 12 ay fiyatları'};
for k = 1:2
    T = B.sure_senaryo.(adlar{k,1});
    T = T(T.T_yil <= 10, :);
    a = nexttile(t); hold(a, 'on');
    plot(a, T.T_yil, T.NPV_b_MS, '-o', 'Color', r.su, 'MarkerFaceColor', r.su, 'MarkerSize', 4, 'LineWidth', 1.6, 'DisplayName', 'Batarya');
    plot(a, T.T_yil, T.NPV_toplam_MS, '-s', 'Color', r.mor, 'MarkerFaceColor', r.mor, 'MarkerSize', 4, 'LineWidth', 1.6, 'DisplayName', 'GES + batarya');
    yline(a, 0, 'Color', r.ikinci, 'LineWidth', 0.8, 'HandleVisibility', 'off');
    xlabel(a, 'Bugünkü fiyatın sürdüğü yıl sayısı');
    if k == 1, ylabel(a, 'NBD (milyon $)'); end
    title(a, adlar{k,2}, 'FontWeight', 'normal', 'Color', r.yazi);
    xlim(a, [0 10]); set(a, 'XTick', [0 1 2 3 5 10]); sade(a, r);
    if k == 1, lg = legend(a, 'Orientation', 'horizontal', 'Box', 'off'); lg.Layout.Tile = 'south'; end
end
kaydet(f, gor, 't_senaryo');
end

function gelir_bilesimi(B, r, gor)
% Yan hizmet fiyatı düştükçe yıllık gelirin bileşimi (yeni batarya)
f = sekil(16, 6.8);
t = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
adlar = {'F2025','2025 fiyatları'; 'FSon12','Son 12 ay fiyatları'};
for k = 1:2
    G = B.G.(adlar{k,1}){5};
    y = [G.R_arb(:,1) G.R_p(:,1) G.R_s(:,1)]/1e6;
    a = nexttile(t); hold(a, 'on');
    b = bar(a, 1:numel(G.m), y, 0.62, 'stacked', 'EdgeColor', 'none');
    b(1).FaceColor = r.su; b(2).FaceColor = r.mor; b(3).FaceColor = r.sari;
    b(1).DisplayName = 'Arbitraj'; b(2).DisplayName = 'PFK'; b(3).DisplayName = 'SFK';
    set(a, 'XTick', 1:numel(G.m), 'XTickLabel', compose('%%%d', round(100*G.m)));
    xlabel(a, 'Yan hizmet fiyatı (bugünkünün yüzdesi)');
    if k == 1, ylabel(a, 'Yıllık gelir (milyon $)'); end
    title(a, adlar{k,2}, 'FontWeight', 'normal', 'Color', r.yazi);
    set(a, 'Box', 'off', 'TickDir', 'out', 'XColor', r.ikinci, 'YColor', r.ikinci, 'GridColor', r.izgara, 'GridAlpha', 1, 'YGrid', 'on', 'XGrid', 'off', 'LineWidth', 0.6);
    if k == 1, lg = legend(a, 'Orientation', 'horizontal', 'Box', 'off'); lg.Layout.Tile = 'south'; end
end
kaydet(f, gor, 'gelir_bilesimi');
end

function rezerv_gunleri(A, B, r, gor)
% Son 12 ay fiyatlarıyla beş günde rezerv dağılımı
v = veri_hazirla(A.p);
D = v.fiyat.FSon12; S = B.temel.FSon12;
bas = find(A.takvim == datetime(2025,4,14)); idx = bas:(bas+5*24-1);
x = (0:numel(idx)-1)/24;
f = sekil(16, 11);
t = tiledlayout(f, 3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
a = nexttile(t); hold(a, 'on');
stairs(a, x, D.pfk_usd(idx), 'Color', r.mor, 'LineWidth', 1.4, 'DisplayName', 'PFK');
stairs(a, x, D.sfk_usd(idx), 'Color', r.sari, 'LineWidth', 1.4, 'DisplayName', 'SFK');
ylabel(a, 'Fiyat ($/MW-saat)'); xlim(a, [0 5]); set(a, 'XTick', 0:5); sade(a, r); set(a, 'XTickLabel', []);
lg = legend(a, 'Orientation', 'horizontal', 'Box', 'off'); lg.Layout.Tile = 'north';
a = nexttile(t); hold(a, 'on');
b = bar(a, x + 0.5/24, [S.rp(idx) S.rs(idx)], 1, 'stacked', 'EdgeColor', 'none');
b(1).FaceColor = r.mor; b(2).FaceColor = r.sari;
b(1).HandleVisibility = 'off'; b(2).HandleVisibility = 'off';
ylabel(a, 'Ayrılan rezerv (MW)'); xlim(a, [0 5]); ylim(a, [0 A.p.temel.P]); set(a, 'XTick', 0:5); sade(a, r); set(a, 'XTickLabel', []);
a = nexttile(t);
plot(a, x, 100*S.e(idx)/(A.p.temel.P*A.p.temel.h), 'Color', r.su, 'LineWidth', 1.5);
ylabel(a, 'Şarj durumu (%)'); xlabel(a, 'Nisan ayının günleri (gün başlangıcı)'); ylim(a, [0 100]); xlim(a, [0 5]); set(a, 'XTick', 0:5);
sade(a, r); set(a, 'XTickLabel', {'14','15','16','17','18','19'});
kaydet(f, gor, 'rezerv_gunleri');
end

function pfk_npv(A, r, gor)
f = sekil(16, 7);
t = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
adlar = {'F2025','2025 fiyatları'; 'FSon12','Son 12 ay fiyatları'};
for k = 1:2
    T = A.pfk.(adlar{k,1}).tablo;
    a = nexttile(t);
    x = T.P_pfk_MW;
    plot(a, x, T.dNPV_sabit_MS, '-o', 'Color', r.mavi, 'LineWidth', 1.6, 'MarkerFaceColor', r.mavi, 'MarkerSize', 4, 'DisplayName', 'Fiyat sürer'); hold(a, 'on');
    plot(a, x, T.dNPV_doygun_MS, '-s', 'Color', r.tur, 'LineWidth', 1.6, 'MarkerFaceColor', r.tur, 'MarkerSize', 4, 'DisplayName', '5 yılda %25''e iner');
    plot(a, x, T.dNPV_sert_MS, '-^', 'Color', r.su, 'LineWidth', 1.6, 'MarkerFaceColor', r.su, 'MarkerSize', 4, 'DisplayName', 'Baştan %10');
    yline(a, 0, 'Color', r.ikinci, 'LineWidth', 0.8, 'HandleVisibility', 'off');
    xlabel(a, 'PFK''ya ayrılan güç (MW)');
    if k == 1, ylabel(a, 'Bataryanın ek NBD''si (milyon $)'); end
    title(a, adlar{k,2}, 'FontWeight', 'normal', 'Color', r.yazi);
    xlim(a, [0 A.p.temel.P]); sade(a, r);
    if k == 1, lg = legend(a, 'Orientation', 'horizontal', 'Box', 'off'); lg.Layout.Tile = 'south'; end
end
kaydet(f, gor, 'pfk_npv');
end

function dcac(A, r, gor)
f = sekil(16, 6.4);
t = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
adlar = {'F2025','2025 fiyatları'; 'FSon12','Son 12 ay fiyatları'};
for k = 1:2
    T = A.duy_dcac.(adlar{k,1});
    a = nexttile(t);
    plot(a, T.oran, T.NPV_pv_MS, '-o', 'Color', r.mavi, 'LineWidth', 1.6, 'MarkerFaceColor', r.mavi, 'MarkerSize', 4, 'DisplayName', 'Yalnız GES'); hold(a, 'on');
    plot(a, T.oran, T.NPV_toplam_MS, '-s', 'Color', r.tur, 'LineWidth', 1.6, 'MarkerFaceColor', r.tur, 'MarkerSize', 4, 'DisplayName', sprintf('GES + %d MW / %d MWh', A.p.temel.P, A.p.temel.P*A.p.temel.h));
    xlabel(a, 'DC/AC oranı');
    if k == 1, ylabel(a, 'Toplam NBD (milyon $)'); end
    title(a, adlar{k,2}, 'FontWeight', 'normal', 'Color', r.yazi);
    set(a, 'XTick', T.oran); sade(a, r);
    if k == 1, lg = legend(a, 'Orientation', 'horizontal', 'Box', 'off'); lg.Layout.Tile = 'south'; end
end
kaydet(f, gor, 'dcac');
end

function frekans_izleri(C, r, gor)
f = sekil(16, 7.4);
t = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
renk = {r.silik, r.mavi, r.tur};
sira = [1 2 4];
ad = {'Batarya yok','30 MW','50 MW'};
for k = 1:2
    i = k + 1;  % GES payı %30 ve %50
    a = nexttile(t); hold(a, 'on');
    for j = 1:3
        z = C.iz{i, sira(j)};
        plot(a, z.t - 1, z.f, 'Color', renk{j}, 'LineWidth', 1.6, 'DisplayName', ad{j});
    end
    yline(a, 49, '--', 'Color', r.ikinci, 'LineWidth', 0.8, 'HandleVisibility', 'off');
    text(a, 59, 49.05, '49,0 Hz', 'HorizontalAlignment', 'right', 'VerticalAlignment', 'bottom', 'Color', r.ikinci, 'FontSize', 8);
    xlabel(a, 'Olaydan sonra süre (s)');
    if k == 1, ylabel(a, 'Frekans (Hz)'); end
    title(a, sprintf('GES payı %%%d', round(100*C.sp(i))), 'FontWeight', 'normal', 'Color', r.yazi);
    xlim(a, [0 60]); ylim(a, [47.2 50.1]); sade(a, r);
    if k == 1, lg = legend(a, 'Orientation', 'horizontal', 'Box', 'off'); lg.Layout.Tile = 'south'; end
end
kaydet(f, gor, 'frekans_izleri');
end

function guc_paylasimi(C, r, gor)
% GES payı %30, 50 MW batarya: gücün kaynaklara paylaşımı
z = C.iz{2,4};
f = sekil(16, 6.4);
a = axes(f); hold(a, 'on');
x = z.t - 1;
plot(a, x, z.dPb, 'Color', r.su, 'LineWidth', 1.7, 'DisplayName', 'Batarya');
plot(a, x, z.dPm(:,1), 'Color', r.mavi, 'LineWidth', 1.5, 'DisplayName', 'Kömür');
plot(a, x, z.dPm(:,2), 'Color', r.tur, 'LineWidth', 1.5, 'DisplayName', 'Doğalgaz KÇ');
plot(a, x, z.dPm(:,3), 'Color', r.sari, 'LineWidth', 1.5, 'DisplayName', 'HES');
yline(a, 0, 'Color', r.eksen, 'HandleVisibility', 'off');
xlabel(a, 'Olaydan sonra süre (s)'); ylabel(a, 'Güç artışı (MW)');
xlim(a, [-1 40]); sade(a, r);
legend(a, 'Location', 'northoutside', 'Orientation', 'horizontal', 'Box', 'off');
kaydet(f, gor, 'guc_paylasimi');
end

function nadir_guc(C, r, gor)
f = sekil(16, 6.6);
a = axes(f); hold(a, 'on');
renk = {r.mavi, r.tur, r.su};
isar = {'o','s','^'};
for i = 1:3
    plot(a, C.Pb_tara, C.nad(i,:), ['-' isar{i}], 'Color', renk{i}, 'MarkerFaceColor', renk{i}, 'MarkerSize', 4, ...
        'LineWidth', 1.6, 'DisplayName', sprintf('GES payı %%%d', round(100*C.sp(i))));
end
yline(a, 49, '--', 'Color', r.ikinci, 'LineWidth', 0.8, 'HandleVisibility', 'off');
text(a, 150, 48.96, '49,0 Hz: ilk yük atma kademesi', 'HorizontalAlignment', 'right', 'VerticalAlignment', 'top', 'Color', r.ikinci, 'FontSize', 8);
xlabel(a, 'Batarya gücü (MW)'); ylabel(a, 'En düşük frekans (Hz)');
xlim(a, [0 150]); sade(a, r);
legend(a, 'Location', 'southeast', 'Box', 'off');
kaydet(f, gor, 'nadir_guc');
end

function tek_hat(p, r, gor)
% (a) Bataryanın GES ile aynı baraya bağlı olduğu yapı, (b) müstakil batarya
f = sekil(16, 12.4);
a = axes(f, 'Position', [0 0 1 1], 'XLim', [0 160], 'YLim', [0 128]); axis(a, 'off'); hold(a, 'on');
E = p.temel.P*p.temel.h;

% (a)
y = 64;
text(a, 2, y+61, '(a) Batarya GES ile aynı 33 kV barada', 'Color', r.yazi, 'FontWeight', 'bold');
kutu(a, [4 y+32 28 15], 'GES dizileri', sprintf('%d MWp, 30° eğim', p.pv.P_dc), r, r.sari);
kutu(a, [42 y+32 24 15], 'Eviriciler', sprintf('%d MW AC', p.pv.P_inv), r, r.silik);
kutu(a, [4 y+4 28 15], 'LFP batarya', sprintf('%d MW / %d MWh', p.temel.P, E), r, r.su);
kutu(a, [42 y+4 24 15], 'PCS', 'çift yönlü', r, r.silik);
plot(a, [80 80], [y+6 y+46], 'Color', r.yazi, 'LineWidth', 3);
text(a, 80, y+50, '33 kV bara', 'HorizontalAlignment', 'center', 'Color', r.yazi);
hat(a, [32 42], [y+39.5 y+39.5], r); hat(a, [66 80], [y+39.5 y+39.5], r);
hat(a, [32 42], [y+11.5 y+11.5], r); hat(a, [66 80], [y+11.5 y+11.5], r);
hat(a, [80 92], [y+26 y+26], r);
kutu(a, [92 y+18 22 16], '33/154 kV', 'trafo', r, r.silik);
hat(a, [114 128], [y+26 y+26], r);
plot(a, [128 128], [y+10 y+42], 'Color', r.yazi, 'LineWidth', 3);
text(a, 128, y+46, '154 kV', 'HorizontalAlignment', 'center', 'Color', r.yazi);
text(a, 128, y+5, sprintf('Sınır: %d MW', p.pv.P_bag), 'HorizontalAlignment', 'center', 'Color', r.ikinci);
hat(a, [128 148], [y+26 y+26], r);
text(a, 149, y+26, 'TEİAŞ', 'VerticalAlignment', 'middle', 'Color', r.yazi, 'FontSize', 8);

% (b)
y = 0;
text(a, 2, y+59, '(b) Müstakil batarya: ayrı ölçüm ve bağlantı', 'Color', r.yazi, 'FontWeight', 'bold');
kutu(a, [4 y+33 28 15], 'GES dizileri', sprintf('%d MWp, 30° eğim', p.pv.P_dc), r, r.sari);
kutu(a, [42 y+33 24 15], 'Eviriciler', sprintf('%d MW AC', p.pv.P_inv), r, r.silik);
kutu(a, [90 y+33 24 15], '33/154 kV', 'GES sayacı', r, r.silik);
kutu(a, [4 y+5 28 15], 'LFP batarya', sprintf('%d MW / %d MWh', p.temel.P, E), r, r.su);
kutu(a, [42 y+5 24 15], 'PCS', 'çift yönlü', r, r.silik);
kutu(a, [90 y+5 24 15], '33/154 kV', 'batarya sayacı', r, r.silik);
hat(a, [32 42], [y+40.5 y+40.5], r); hat(a, [66 90], [y+40.5 y+40.5], r);
hat(a, [32 42], [y+12.5 y+12.5], r); hat(a, [66 90], [y+12.5 y+12.5], r);
hat(a, [114 128], [y+40.5 y+40.5], r); hat(a, [114 128], [y+12.5 y+12.5], r);
text(a, 121, y+43, sprintf('%d MW', p.pv.P_bag), 'HorizontalAlignment', 'center', 'Color', r.ikinci, 'FontSize', 8);
text(a, 121, y+15, sprintf('%d MW', p.temel.P), 'HorizontalAlignment', 'center', 'Color', r.ikinci, 'FontSize', 8);
plot(a, [128 128], [y+6 y+47], 'Color', r.yazi, 'LineWidth', 3);
text(a, 128, y+51, '154 kV', 'HorizontalAlignment', 'center', 'Color', r.yazi);
hat(a, [128 148], [y+26.5 y+26.5], r);
text(a, 149, y+26.5, 'TEİAŞ', 'VerticalAlignment', 'middle', 'Color', r.yazi, 'FontSize', 8);
kaydet(f, gor, 'tek_hat');
end

%% Yardımcılar
function f = sekil(g, y)
f = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [1 1 g y]);
f.Theme = 'light';   % R2026b koyu temada eksen arka planı siyah oluyor
f.Color = 'w';
end

function sade(a, r)
set(a, 'Box', 'off', 'TickDir', 'out', 'XColor', r.ikinci, 'YColor', r.ikinci, ...
    'GridColor', r.izgara, 'GridAlpha', 1, 'YGrid', 'on', 'XGrid', 'off', 'LineWidth', 0.6, 'Layer', 'bottom');
virgul_eksen(a);
end

function virgul_eksen(a)
% Türkçe ondalık ayıracı
% Etiket yazmadan önce tick konumları dondurulur. Aksi halde MATLAB yerleşim
% sırasında konumları değiştirir ve sabit etiketler yanlış değerleri gösterir.
for ek = {'XAxis','YAxis'}
    ax = a.(ek{1});
    if isa(ax, 'matlab.graphics.axis.decorator.NumericRuler')
        tv = ax.TickValues;
        ax.TickValues = tv;
        if any(abs(tv - round(tv)) > 1e-9)
            ax.TickLabels = cellstr(strrep(string(tv), '.', ','));
        end
    end
end
end

function s = virgul(s)
s = strrep(s, '.', ',');
end

function kaydet(f, gor, ad)
exportgraphics(f, fullfile(gor, [ad '.png']), 'Resolution', 260, 'BackgroundColor', 'white');
close(f);
end

function kutu(a, poz, ust, alt, r, renk)
rectangle(a, 'Position', poz, 'Curvature', 0.08, 'FaceColor', 'w', 'EdgeColor', renk, 'LineWidth', 1.4);
text(a, poz(1)+poz(3)/2, poz(2)+poz(4)*0.64, ust, 'HorizontalAlignment', 'center', 'Color', r.yazi, 'FontWeight', 'bold', 'FontSize', 9);
text(a, poz(1)+poz(3)/2, poz(2)+poz(4)*0.30, alt, 'HorizontalAlignment', 'center', 'Color', r.ikinci, 'FontSize', 8);
end

function hat(a, x, y, r)
plot(a, x, y, 'Color', r.yazi, 'LineWidth', 1.1);
end

function c = hex(s)
c = sscanf(s(2:end), '%2x%2x%2x', [1 3]) / 255;
end

function m = ramp_mavi()
d = {'#f4f8fe','#cde2fb','#9ec5f4','#6da7ec','#3987e5','#256abf','#184f95','#0d366b'};
m = ara(d);
end

function m = ramp_kirmizi()
% Tümü negatif: koyu kırmızı en büyük zarar, griye yakın sıfır
d = {'#7e1f1f','#a92f2f','#d03b3b','#e34948','#ec8a89','#f2b8b7','#f0efec'};
m = ara(d);
end

function m = ara(d)
k = cell2mat(cellfun(@hex, d(:), 'UniformOutput', false));
m = interp1(linspace(0,1,size(k,1)), k, linspace(0,1,256));
end
