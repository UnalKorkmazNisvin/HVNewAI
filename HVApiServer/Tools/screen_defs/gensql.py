import json, sys
d=json.load(open(sys.argv[1],encoding='utf-8'))
def s(v): return "N'"+v.replace("'","''")+"'"
def a(v): return "'"+v.replace("'","''")+"'"
def b(v): return '1' if v else '0'
COMMON='''        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [Version]          rowversion     NOT NULL,
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (getdate()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,'''
def table(name, cols, pk, extra=''):
    return f'''IF OBJECT_ID(N'[system].[{name}]', N'U') IS NULL
    CREATE TABLE [system].[{name}]
    (
{cols}
{COMMON}
        CONSTRAINT [PK_system_{name}] PRIMARY KEY CLUSTERED ({pk}),{extra}
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [system].[{name}History]));
GO
'''
def c(n,t,dflt=None):
    n2=f'[{n}]'.ljust(19)
    tail='NOT NULL' + (f' DEFAULT ({dflt})' if dflt is not None else '')
    return f'        {n2}{t.ljust(15)}{tail},'
STR="''"; INT='(0)'
out=[]
out.append('''/* ============================================================================
   HappyVerse - Ekran tanımları (Ö3, 14.12.2026): liste ekranları, tür kuralları, arama bağlantıları, ekran listesi
   Masaüstü, web ve mobil istemcinin ekran tanımlarının tek kaynağıdır; GET v1/meta/screens ile okunur
   ([system].[GetScreenDefs]). İlk içerik HVDesktop kaynaklarından üretildi (uEntityDefs.pas, uEntityLookups.pas,
   uFormPages.C_PAGES; HVApiServer\\Tools\\gen_screen_defs.py). Bu script'ten sonra tanımlar veritabanında
   değiştirilir; masaüstündeki Delphi sabitleri 2. aşamada kaldırılana kadar TestScreenDefsContract ikisinin
   aynı kaldığını denetler.
     ScreenPages         : form numarası -> ekran (tablo adı + kayıt türü). C_PAGES'in karşılığı.
     ScreenDefs          : liste ekranı (TEntityDef). TypeValue = 0 tablonun temel tanımı (arama listeleri de bunu
                           kullanır); TypeValue > 0 satırı o alt tanımın tam tanımıdır (temel tanımın yerine geçer).
                           Side* = soldaki seçim listesi, Filter* = arama kutusunun yanındaki seçim kutusu.
     ScreenColumns       : liste sütunları (ScreenDefs satırına bağlı, ColumnOrder sırasıyla).
     ScreenFilterOptions : seçim kutusunun sabit seçenekleri (FilterLabelSet ve FilterEntity boşken).
     ScreenLookups       : giriş formundaki numara alanının seçileceği tablo / tür ya da seçim listeleri.
   Boş metin ve 0 "yok" demektir (Delphi kaydının varsayılanlarıyla aynı). Temporal tablo: değişiklik geçmişi
   *History tablolarındadır.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
''')
out.append(table('ScreenPages','\n'.join([c('FormID','int'),c('Entity','varchar(50)'),c('RecordType','int',INT)]),'[FormID]'))
defcols=[c('Entity','varchar(50)'),c('TypeValue','int',INT),c('Title','nvarchar(100)',STR),c('FormID','int',INT),
 c('KeyField','varchar(50)',STR),c('TypeFilter','varchar(50)',STR),c('HasLanguage','tinyint',INT),
 c('HasSubTypes','tinyint',INT),c('ServerOrder','tinyint',INT),
 c('SideEntity','varchar(50)',STR),c('SideCaptionID','int',INT),c('SideTitle','nvarchar(100)',STR),
 c('SideTypeField','varchar(50)',STR),c('SideTypeValue','int',INT),c('SideKeyField','varchar(50)',STR),
 c('SideFilterField','varchar(50)',STR),c('SideFlat','tinyint',INT),
 c('FilterField','varchar(50)',STR),c('FilterCaptionID','int',INT),c('FilterTitle','nvarchar(100)',STR),
 c('FilterLabelSet','varchar(50)',STR),c('FilterEntity','varchar(50)',STR),c('FilterEntityType','int',INT),
 c('FilterDefault','int',INT),c('FilterApplyToSide','tinyint',INT)]
out.append(table('ScreenDefs','\n'.join(defcols),'[Entity], [TypeValue]'))
fk=lambda n: f"\n        CONSTRAINT [FK_system_{n}_ScreenDefs] FOREIGN KEY ([Entity], [TypeValue])\n            REFERENCES [system].[ScreenDefs] ([Entity], [TypeValue]),"
out.append(table('ScreenColumns','\n'.join([c('Entity','varchar(50)'),c('TypeValue','int'),c('ColumnOrder','smallint'),
 c('FieldName','varchar(50)'),c('Title','nvarchar(100)',STR),c('Width','smallint',INT),c('CaptionID','int',INT)]),
 '[Entity], [TypeValue], [ColumnOrder]',fk('ScreenColumns')))
out.append(table('ScreenFilterOptions','\n'.join([c('Entity','varchar(50)'),c('TypeValue','int'),c('OptionOrder','smallint'),
 c('Value','int'),c('CaptionID','int',INT),c('Text','nvarchar(100)',STR)]),
 '[Entity], [TypeValue], [OptionOrder]',fk('ScreenFilterOptions')))
out.append(table('ScreenLookups','\n'.join([c('Entity','varchar(50)'),c('Field','varchar(50)'),c('RecordType','int',INT),
 c('TargetEntity','varchar(50)',STR),c('TargetType','int',INT),c('FilterField','varchar(50)',STR),c('FilterValue','int',INT),
 c('LabelSets','varchar(200)',STR)]),'[Entity], [Field], [RecordType]'))

def insert(table, cols, rows):
    if not rows: return ''
    res=[f'IF NOT EXISTS (SELECT 1 FROM [system].[{table}])\nBEGIN']
    for i in range(0,len(rows),100):
        chunk=rows[i:i+100]
        res.append(f'    INSERT INTO [system].[{table}] ({", ".join("["+x+"]" for x in cols)})\n    VALUES')
        res.append(',\n'.join('        ('+', '.join(r)+')' for r in chunk)+';')
    res.append('END\nGO\n')
    return '\n'.join(res)

pages=[[str(p['FormID']),a(p['Entity']),str(p['RecordType'])] for p in sorted(d['pages'],key=lambda p:p['FormID'])]
out.append('/* İlk içerik. Tablo doluysa (script daha önce uygulandıysa) yazılmaz. */')
out.append(insert('ScreenPages',['FormID','Entity','RecordType'],pages))
drows=[];crows=[];orows=[]
for r in d['rows']:
    sd=r['Side']; lf=r['ListFilter']
    drows.append([a(r['Name']),str(r['TypeValue']),s(r['Title']),str(r['FormID']),a(r['KeyField']),a(r['TypeFilter']),
        b(r['HasLanguage']),b(r['HasSubTypes']),b(r['ServerOrder']),a(sd['Entity']),str(sd['TitleCaption']),s(sd['Title']),
        a(sd['TypeField']),str(sd['TypeValue']),a(sd['KeyField']),a(sd['FilterField']),b(sd['Flat']),
        a(lf['Field']),str(lf['CaptionID']),s(lf['Title']),a(lf['LabelSet']),a(lf['Entity']),str(lf['EntityType']),
        str(lf['DefaultValue']),b(lf['ApplyToSide'])])
    for i,cl in enumerate(r['Columns'],1):
        crows.append([a(r['Name']),str(r['TypeValue']),str(i),a(cl['FieldName']),s(cl['Title']),str(cl['Width']),str(cl['CaptionID'])])
    assert len(lf['Values'])==len(lf['Captions'])==len(lf['Texts'])
    for i,(v,cp,t) in enumerate(zip(lf['Values'],lf['Captions'],lf['Texts']),1):
        orows.append([a(r['Name']),str(r['TypeValue']),str(i),str(v),str(cp),s(t)])
out.append(insert('ScreenDefs',['Entity','TypeValue','Title','FormID','KeyField','TypeFilter','HasLanguage','HasSubTypes',
 'ServerOrder','SideEntity','SideCaptionID','SideTitle','SideTypeField','SideTypeValue','SideKeyField','SideFilterField',
 'SideFlat','FilterField','FilterCaptionID','FilterTitle','FilterLabelSet','FilterEntity','FilterEntityType',
 'FilterDefault','FilterApplyToSide'],drows))
out.append(insert('ScreenColumns',['Entity','TypeValue','ColumnOrder','FieldName','Title','Width','CaptionID'],crows))
out.append(insert('ScreenFilterOptions',['Entity','TypeValue','OptionOrder','Value','CaptionID','Text'],orows))
lrows=[[a(l['Entity']),a(l['Field']),str(l['RecordType']),a(l['TargetEntity']),str(l['TargetType']),a(l['FilterField']),
        str(l['FilterValue']),a(l['LabelSets'])] for l in d['lookups']]
keys=[(l['Entity'],l['Field'],l['RecordType']) for l in d['lookups']]; assert len(keys)==len(set(keys)),'dup lookup'
out.append(insert('ScreenLookups',['Entity','Field','RecordType','TargetEntity','TargetType','FilterField','FilterValue','LabelSets'],lrows))
out.append(open(sys.argv[3],encoding='utf-8').read())
txt='\n'.join(out)
open(sys.argv[2],'wb').write(b'\xef\xbb\xbf'+txt.replace('\r\n','\n').replace('\n','\r\n').encode('utf-8'))
print(len(pages),len(drows),len(crows),len(orows),len(lrows))
