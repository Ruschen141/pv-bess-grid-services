function T = ptf_oku(dosya)
%PTF_OKU EPİAŞ saatlik piyasa takas fiyatı dosyasını okur.
%   T: zaman (TSİ), ptf_tl [TL/MWh], ptf_usd [$/MWh], ptf_eur [EUR/MWh]
opt = detectImportOptions(dosya, 'Delimiter', ',');
opt = setvartype(opt, 'zaman_tsi', 'char');
H = readtable(dosya, opt);
zaman = datetime(H.zaman_tsi, 'InputFormat', 'yyyy-MM-dd HH:mm');
T = table(zaman, H.ptf_tl, H.ptf_usd, H.ptf_eur, ...
          'VariableNames', {'zaman','ptf_tl','ptf_usd','ptf_eur'});
T = sortrows(T, 'zaman');
end
