import re,glob
import os
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\','/')+'/'
def lits(t,i):  # string literal starting at quote i -> (key,end)
    out='';i+=1
    while t[i]!='"':
        if t[i]=='\\' and t[i+1]=='(':
            d=1;i+=2;e=''
            while d:
                if t[i]=='"':
                    _,j=lits(t,i);e+=t[i:j];i=j;continue
                d+={'(':1,')':-1}.get(t[i],0);e+=t[i];i+=1
            out+='\0'+e[:-1]+'\0'
        elif t[i]=='\\':out+={'n':'\n','"':'"'}.get(t[i+1],t[i+1]);i+=2
        else:out+=t[i];i+=1
    return out,i+1
INT=re.compile(r'^(n|all|days|Int\(T\.hold\)|s\.itemsEaten|\$0\.days|shell\.days|shell\.days - total|next\.days - progress\.totalDays|s\.progress\.currentDays)$')
def keys():
    K={}
    pat=re.compile(r'(?<![\w.])(?:tr|Text|Button|Toggle|DatePicker|TextField|Link)\(\s*(?=")|\.(?:accessibilityLabel|accessibilityHint|confirmationDialog|alert|configurationDisplayName|description)\(\s*(?=")|LocalizedStringResource = (?=")')
    for f in sorted(glob.glob(R+'NewShell/*.swift')+glob.glob(R+'NewShellWidget/*.swift')):
        t=re.sub(r'(?m)(?<!:)//.*$','',open(f,encoding='utf-8').read())
        for m in pat.finditer(t):
            k,_=lits(t,m.end());k=re.sub('\0(.*?)\0',lambda x:'%lld' if INT.match(x[1]) else '%@',k,flags=re.S)
            K.setdefault(k,set()).add(f.split('\\')[-1].split('/')[-1])
    return K
if __name__=='__main__':
    K=keys();print(len(K))
    for k in K:print(repr(k))
