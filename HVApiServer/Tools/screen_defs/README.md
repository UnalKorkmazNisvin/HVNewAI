# Ekran tanımları: tek seferlik aktarım (Ö3, 14.12.2026)

`Sql\072_system_screen_defs.sql` bu araçlarla HVDesktop kaynaklarından üretildi. 072 uygulandıktan sonra ekran
tanımlarının kaynağı veritabanıdır (`[system].[Screen*]`); bu araçlar yalnızca aktarımı yeniden üretmek gerekirse
kullanılır (072 henüz hiçbir veritabanına uygulanmadıysa). Masaüstündeki Delphi sabitleri Ö3 2. aşamada kaldırıldı;
üreteç yalnızca `3be91e0` sürümündeki kaynaklarla çalışır.

```
python3 parse.py ..\..\..\HVDesktop\Source\Core out.json     # uEntityDefs, uEntityLookups, uFormPages -> JSON
python3 rules.py out.json                                    # TEntityDefs.ApplyTypeRules'ın alt tanım satırları
python3 gensql.py out.json ..\..\Sql\072_system_screen_defs.sql proc.sql
```

`rules.py`, eski `TEntityDefs.ApplyTypeRules`'ın elle yazılmış Python karşılığıdır. Aktarımın doğruluğu `3be91e0`
sürümündeki `TestScreenDefsContract` ile (Delphi sabitleri = veritabanı) doğrulandı (14.12.2026).
