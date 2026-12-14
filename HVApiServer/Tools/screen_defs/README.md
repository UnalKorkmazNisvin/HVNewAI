# Ekran tanımları: tek seferlik aktarım (Ö3, 14.12.2026)

`Sql\072_system_screen_defs.sql` bu araçlarla HVDesktop kaynaklarından üretildi. 072 uygulandıktan sonra ekran
tanımlarının kaynağı veritabanıdır (`[system].[Screen*]`); bu araçlar yalnızca aktarımı yeniden üretmek gerekirse
kullanılır (072 henüz hiçbir veritabanına uygulanmadıysa).

```
python3 parse.py ..\..\..\HVDesktop\Source\Core out.json     # uEntityDefs, uEntityLookups, uFormPages -> JSON
python3 rules.py out.json                                    # TEntityDefs.ApplyTypeRules'ın alt tanım satırları
python3 gensql.py out.json ..\..\Sql\072_system_screen_defs.sql proc.sql
```

`rules.py`, `TEntityDefs.ApplyTypeRules`'ın elle yazılmış Python karşılığıdır. Doğruluğu
`HVTests\Source\Contracts\TestScreenDefsContract.pas` denetler: masaüstü tanımları ile veritabanı ayrışırsa test düşer.
