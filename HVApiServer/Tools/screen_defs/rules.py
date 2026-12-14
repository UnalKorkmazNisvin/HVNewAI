import json, copy, sys
d=json.load(open(sys.argv[1],encoding='utf-8'))
D=d['defs']
def col(f,t,w,c=0): return {'FieldName':f,'Title':t,'Width':w,'CaptionID':c}
def apply(df):
    t=df['TypeValue']; n=df['Name']
    if n=='operations':
        parent={1612:1611,1632:1631,1633:1632}.get(t,0)
        pax=t in (1632,1633)
        cols=[]
        for c in df['Columns']:
            f=c['FieldName']
            if (f=='ReferenceName' and parent==0) or (f=='UsageText' and t!=1633): continue
            if f=='ReferenceName' and t==1633: c=col('ReferenceName','Model',160,12358)
            elif pax and f=='Lines': c=col('Lines','Min pax',70,12056)
            elif pax and f=='Order': c=col('Order','Max pax',70)
            cols.append(c)
        df['Columns']=cols
        if parent>0:
            s=df['Side']; s['Entity']='operations'
            if parent==1632: s['Title'],s['TitleCaption']='Model',12358
            else: s['Title'],s['TitleCaption']='Brand',12245
            s.update({'TypeField':'Types','TypeValue':parent,'KeyField':'OperationID','FilterField':'ReferenceID','Flat':True})
    if n=='persons' and t==1:
        df['ListFilter'].update({'Field':'TypeID','CaptionID':10783,'Title':'Type','Values':[10345,10346],
            'Captions':[10345,10346],'Texts':['Tour Guide','Hotel Guide']})
    if n=='system' and t in (1012,1013,1014):
        df['ListFilter'].update({'Field':'Product','CaptionID':11020,'Title':'Product','Entity':'system',
            'EntityType':1011,'DefaultValue':10118,'ApplyToSide':True})
    if n=='system' and t in (1013,1014):
        s=df['Side']; s.update({'Entity':'system','Title':'Modules','TitleCaption':10571,'TypeField':'Type',
            'TypeValue':1012,'KeyField':'SystemID','FilterField':'Module'})
    return df
rows=[]
for n,df in sorted(D.items()):
    b=copy.deepcopy(df); b['TypeValue']=0; rows.append(b)
types=sorted({(p['Entity'],p['RecordType']) for p in d['pages'] if p['Entity'] in D and p['RecordType']>0})
for n,t in types:
    x=copy.deepcopy(D[n]); x['TypeValue']=t; x=apply(x)
    base=copy.deepcopy(D[n]); base['TypeValue']=t
    if x!=base: rows.append(x); print('type row',n,t)
d['rows']=rows
json.dump(d,open(sys.argv[1],'w',encoding='utf-8'),ensure_ascii=False,indent=1)
