# -*- coding: utf-8 -*-
import re, sys, json
SRC = sys.argv[1]  # HVDesktop/Source/Core

def read(fn):
    return open(f'{SRC}/{fn}', encoding='utf-8-sig').read()

def strip_comments(s):
    out=[]; i=0; n=len(s)
    while i<n:
        c=s[i]
        if c=="'":
            j=i+1
            while True:
                if s[j]=="'" and (j+1<n and s[j+1]=="'"): j+=2; continue
                if s[j]=="'": break
                j+=1
            out.append(s[i:j+1]); i=j+1
        elif s.startswith('//',i):
            while i<n and s[i]!='\n': i+=1
        elif c=='{':
            while s[i]!='}': i+=1
            i+=1
        else: out.append(c); i+=1
    return ''.join(out)

TOK=re.compile(r"\s*(?:('(?:[^']|'')*')|(-?\d+)|([A-Za-z_][A-Za-z_0-9.]*)|(:=|[()\[\],;+=:]))")
def tokenize(s):
    pos=0; toks=[]
    s=s.rstrip()
    while pos<len(s):
        m=TOK.match(s,pos)
        if not m: raise ValueError('tok at '+s[pos:pos+40])
        pos=m.end()
        if m.group(1) is not None: toks.append(('s',m.group(1)[1:-1].replace("''","'")))
        elif m.group(2) is not None: toks.append(('i',int(m.group(2))))
        elif m.group(3) is not None: toks.append(('n',m.group(3)))
        else: toks.append(('p',m.group(4)))
        while pos<len(s) and s[pos].isspace(): pos+=1
    return toks

class P:
    def __init__(s,toks,env,funcs): s.t=toks; s.i=0; s.env=env; s.funcs=funcs
    def peek(s): return s.t[s.i] if s.i<len(s.t) else (None,None)
    def take(s,v=None):
        t=s.t[s.i]; s.i+=1
        if v is not None and t[1]!=v: raise ValueError(f'expected {v} got {t}')
        return t
    def expr(s):
        v=s.atom()
        while s.peek()==('p','+'):
            s.take(); v=v+s.atom()
        return v
    def atom(s):
        k,v=s.take()
        if k in ('s','i'): return v
        if k=='p' and v=='[':
            items=[]
            if s.peek()!=('p',']'):
                items.append(s.expr())
                while s.peek()==('p',','): s.take(); items.append(s.expr())
            s.take(']'); return items
        if k=='n':
            if s.peek()==('p','('):
                s.take(); args=[]
                if s.peek()!=('p',')'):
                    args.append(s.expr())
                    while s.peek()==('p',','): s.take(); args.append(s.expr())
                s.take(')')
                return s.funcs[v](*args)
            if v=='True': return True
            if v=='False': return False
            return s.env[v]
        raise ValueError(f'atom {k} {v}')

def consts(block):
    env={}
    for m in re.finditer(r"\b(C_\w+)\s*=\s*('(?:[^']|'')*'|-?\d+)\s*;", block):
        v=m.group(2); env[m.group(1)]=int(v) if v[0]!="'" else v[1:-1].replace("''","'")
    return env

def column(f,t,w,c=0): return {'FieldName':f,'Title':t,'Width':w,'CaptionID':c}
def caption(c,t,*a): return {'cap':c,'text':t}

def new_def():
    return {'Name':'','Title':'','FormID':0,'KeyField':'','TypeFilter':'','TypeValue':0,'HasLanguage':False,
            'HasSubTypes':False,'ServerOrder':False,'Columns':[],
            'Side':{'Entity':'','Title':'','TitleCaption':0,'TypeField':'','TypeValue':0,'KeyField':'','FilterField':'','Flat':False},
            'ListFilter':{'Field':'','CaptionID':0,'Title':'','LabelSet':'','Values':[],'Captions':[],'Texts':[],
                          'Entity':'','EntityType':0,'DefaultValue':0,'ApplyToSide':False}}

def split_stmts(body):
    st=[]; depth=0; cur=''; i=0; q=False
    for ch in body:
        if ch=="'": q=not q
        if not q:
            if ch in '([': depth+=1
            elif ch in ')]': depth-=1
            elif ch==';' and depth==0: st.append(cur.strip()); cur=''; continue
        cur+=ch
    if cur.strip(): st.append(cur.strip())
    return st

def run_body(body, env, funcs, d):
    for stmt in split_stmts(body):
        if not stmt: continue
        m=re.match(r'Result(\.[\w.]+)?\s*:=\s*(.*)$',stmt,re.S)
        if not m: raise ValueError('stmt '+stmt[:60])
        path=m.group(1); rhs=m.group(2)
        if rhs.startswith('Default('): continue
        val=P(tokenize(rhs),env,funcs).expr()
        if path is None:
            d.clear(); d.update(val); continue
        keys=path[1:].split('.')
        tgt=d
        for k in keys[:-1]: tgt=tgt[k]
        if keys[-1]=='Title' and isinstance(val,dict):
            tgt['Title']=val['text']; tgt['TitleCaption']=val['cap']
        else:
            tgt[keys[-1]]=val

defs_src=strip_comments(read('uEntityDefs.pas'))
impl=defs_src[defs_src.index('\nimplementation'):]
genv=consts(defs_src[:defs_src.index('\nimplementation')])
genv.update(consts(impl[:impl.index('function Column(')]))
funcs={'Column':column,'TLocalizer.Caption':caption}

def func_body(header_regex):
    m=re.search(header_regex,impl)
    rest=impl[m.end():]
    cm=re.match(r'\s*(const\s+(.*?))?\s*begin\b',rest,re.S)
    local=consts(cm.group(2) or '') if cm.group(1) else {}
    b=rest[cm.end():]
    e=re.search(r'\nend;',b)
    return local,b[:e.start()]

rl,rb=func_body(r'function RouteDef\(const AName, ATitle, AKeyField: string; const AColumns: TArray<TEntityColumn>\): TEntityDef;')
def routedef(n,t,k,cols):
    env=dict(genv); env.update(rl); env.update({'AName':n,'ATitle':t,'AKeyField':k,'AColumns':cols})
    d=new_def(); run_body(rb,env,funcs,d); return d
funcs['RouteDef']=routedef

DEFS={}
for m in re.finditer(r'class function TEntityDefs\.(\w+Def): TEntityDef;',impl):
    name=m.group(1)
    local,body=func_body(r'class function TEntityDefs\.'+name+r': TEntityDef;')
    env=dict(genv); env.update(local)
    d=new_def(); run_body(body,env,funcs,d)
    DEFS[d['Name']]=d

pages_src=strip_comments(read('uFormPages.pas'))
PAGES=[{'FormID':int(a),'Entity':b,'RecordType':int(c)} for a,b,c in
       re.findall(r"\(FormID:\s*(\d+);\s*Entity:\s*'(\w+)';\s*RecordType:\s*(-?\d+)\)",pages_src)]

lk_src=strip_comments(read('uEntityLookups.pas'))
limpl=lk_src[lk_src.index('\nimplementation'):]
lenv=consts(limpl)
reg=limpl[limpl.index('class procedure TEntityLookups.Register;'):]
reg=reg[reg.index('begin')+5:reg.index('\nend;')]
LOOKUPS=[]
for st in split_stmts(reg):
    if not st: continue
    toks=tokenize(st)
    fn=toks[0][1]; p=P(toks[2:-1],lenv,{})
    args=[p.expr()]
    while p.peek()==('p',','): p.take(); args.append(p.expr())
    if fn=='Add':
        a=args+['',0][len(args)-5:] if len(args)<7 else args
        LOOKUPS.append({'Entity':a[0],'Field':a[1],'RecordType':a[2],'TargetEntity':a[3],'TargetType':a[4],
                        'FilterField':a[5] if len(a)>5 else '','FilterValue':a[6] if len(a)>6 else 0,'LabelSets':''})
    elif fn=='AddLabelSet':
        LOOKUPS.append({'Entity':args[0],'Field':args[1],'RecordType':args[2],'TargetEntity':'','TargetType':0,
                        'FilterField':'','FilterValue':0,'LabelSets':args[3]})
    else: raise ValueError(fn)
json.dump({'defs':DEFS,'pages':PAGES,'lookups':LOOKUPS},open(sys.argv[2],'w',encoding='utf-8'),ensure_ascii=False,indent=1)
print(len(DEFS),'defs',len(PAGES),'pages',len(LOOKUPS),'lookups')
