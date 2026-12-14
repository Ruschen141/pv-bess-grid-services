function T = pvgis_oku(dosya, utc)
%PVGIS_OKU PVGIS seriescalc CSV dosyasını saatlik TSİ tablosuna çevirir.
%   T: zaman (TSİ, saat başı), G [W/m2], Ta [°C], WS [m/s], P_pvgis [W/kWp]
%   PVGIS zaman damgası UTC ve "saat:dakika" biçimindedir. Damga saat başına
%   indirilir, sonra TSİ'ye kaydırılır. Böylece EPİAŞ'ın saat başı PTF
%   damgalarıyla aynı eksene oturur.

satirlar = readlines(dosya);
bas = find(startsWith(satirlar, "time,"), 1);
veri = satirlar(bas+1:end);
veri = veri(strlength(veri) > 0 & ~cellfun(@isempty, regexp(veri, '^\d{8}:\d{4},', 'once')));

parca = split(veri, ",");
zaman = datetime(extractBefore(parca(:,1), 12), 'InputFormat', 'yyyyMMdd:HH', ...
                 'TimeZone', 'UTC');
zaman = zaman + hours(utc);
zaman.TimeZone = '';

T = table(zaman, str2double(parca(:,3)), str2double(parca(:,5)), ...
          str2double(parca(:,6)), str2double(parca(:,2)), ...
          'VariableNames', {'zaman','G','Ta','WS','P_pvgis'});
end
